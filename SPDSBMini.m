#import "SPDSBMini.h"
#import "SPDLyrics.h"
#import "SPDPrefs.h"
#import "SPDTheme.h"
#import <dlfcn.h>
#import <objc/message.h>

#pragma clang diagnostic ignored "-Warc-performSelector-leaks"

static NSString *const kSpotify = @"com.spotify.client";

typedef void (*MRGetInfoFn)(dispatch_queue_t, void (^)(CFDictionaryRef));
typedef void (*MRRegFn)(dispatch_queue_t);
static MRGetInfoFn sGetInfo;

// Cua so trong suot, chi nhan cham trong vien thuoc (cac cham khac xuyen xuong ung dung ben duoi)
@interface SPDPassWindow : UIWindow
@property (nonatomic, weak) UIView *host, *pill;
@end
@implementation SPDPassWindow
- (BOOL)pointInside:(CGPoint)p withEvent:(UIEvent *)e {
    UIView *pl = self.pill, *h = self.host;
    if (!pl || !h || pl.hidden || self.hidden) return NO;
    return CGRectContainsPoint(pl.frame, [h convertPoint:p fromView:self]);
}
@end

static SPDPassWindow *sWin;
static UIView *sHost, *sPill;
static UILabel *sLbl;
static NSArray *sLines;
static BOOL sSynced, sMoved, sPlaying;
static NSInteger sIdx = -1;
static NSString *sKey, *sTitle, *sArtist, *sAlbum;
static NSTimeInterval sDur, sBase, sStamp;
static float sRate = 1;
static NSTimer *sPoll, *sTick;
static UIInterfaceOrientation sLastO = UIInterfaceOrientationPortrait;

static NSString *BID(id app) {
    return [app respondsToSelector:@selector(bundleIdentifier)] ? [app performSelector:@selector(bundleIdentifier)] : nil;
}

static NSString *NowPlayingBID(void) {
    Class c = NSClassFromString(@"SBMediaController");
    if (![c respondsToSelector:@selector(sharedInstance)]) return nil;
    id mc = [c performSelector:@selector(sharedInstance)];
    SEL s = NSSelectorFromString(@"nowPlayingApplication");
    return [mc respondsToSelector:s] ? BID([mc performSelector:s]) : nil;
}

static NSString *FrontBID(void) {
    id app = [UIApplication sharedApplication];
    SEL s = NSSelectorFromString(@"_accessibilityFrontMostApplication");
    return [app respondsToSelector:s] ? BID([app performSelector:s]) : nil;
}

static NSInteger MiniIndex(NSArray *l, NSTimeInterval t) {
    NSInteger lo = 0, hi = (NSInteger)l.count - 1, r = -1;
    while (lo <= hi) {
        NSInteger mid = (lo + hi) / 2;
        if (((SPDLine *)l[mid]).time <= t) { r = mid; lo = mid + 1; } else hi = mid - 1;
    }
    return r;
}

static NSTimeInterval Elapsed(void) {
    NSTimeInterval t = sBase + (sPlaying ? (CFAbsoluteTimeGetCurrent() - sStamp) * sRate : 0);
    if (sDur > 0) t = MIN(t, sDur);
    return MAX(t, 0);
}

@implementation SPDSBMini

+ (void)bootstrap {
    void *h = dlopen("/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote", RTLD_LAZY);
    if (h) {
        sGetInfo = (MRGetInfoFn)dlsym(h, "MRMediaRemoteGetNowPlayingInfo");
        MRRegFn reg = (MRRegFn)dlsym(h, "MRMediaRemoteRegisterForNowPlayingNotifications");
        if (reg) reg(dispatch_get_main_queue());
    }
    // SpringBoard chua san sang ngay luc nap dylib -> doi vai giay
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [SPDPrefs startSBSync:^{ [self poll]; }];
        NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
        [nc addObserver:self selector:@selector(poll) name:@"kMRMediaRemoteNowPlayingInfoDidChangeNotification" object:nil];
        [nc addObserver:self selector:@selector(poll) name:@"kMRMediaRemoteNowPlayingApplicationIsPlayingDidChangeNotification" object:nil];
        sPoll = [NSTimer scheduledTimerWithTimeInterval:2.5 target:self selector:@selector(poll) userInfo:nil repeats:YES];
        sPoll.tolerance = 1;
        [self poll];
    });
}

+ (void)poll {
    if ([SPDPrefs intForKey:SPD_K_MINI] == 0 || !sGetInfo) { [self hide]; return; }
    sGetInfo(dispatch_get_main_queue(), ^(CFDictionaryRef info) {
        NSDictionary *d = info ? (__bridge NSDictionary *)info : nil;
        NSString *bid = NowPlayingBID();
        BOOL spotify = !bid || [bid isEqualToString:kSpotify];
        NSString *t = d[@"kMRMediaRemoteNowPlayingInfoTitle"];
        if (!spotify || ![t isKindOfClass:[NSString class]] || !t.length) {
            sTitle = nil; sLines = nil; sKey = nil;
            [self hide];
            return;
        }
        NSString *a = d[@"kMRMediaRemoteNowPlayingInfoArtist"];
        NSString *al = d[@"kMRMediaRemoteNowPlayingInfoAlbum"];
        sTitle = t; sArtist = [a isKindOfClass:[NSString class]] ? a : @""; sAlbum = [al isKindOfClass:[NSString class]] ? al : @"";
        sDur = [d[@"kMRMediaRemoteNowPlayingInfoDuration"] doubleValue];
        NSNumber *rn = d[@"kMRMediaRemoteNowPlayingInfoPlaybackRate"];
        sRate = rn ? rn.floatValue : 1;
        sPlaying = sRate > 0.01f;
        sBase = [d[@"kMRMediaRemoteNowPlayingInfoElapsedTime"] doubleValue];
        NSDate *ts = d[@"kMRMediaRemoteNowPlayingInfoTimestamp"];
        sStamp = [ts isKindOfClass:[NSDate class]] ? ts.timeIntervalSinceReferenceDate : CFAbsoluteTimeGetCurrent();
        NSString *key = [NSString stringWithFormat:@"%@|%@", sArtist, sTitle];
        if (![key isEqualToString:sKey]) {
            sKey = key; sLines = nil; sIdx = -1; sLbl.text = nil;
            [[SPDLyrics shared] fetchTitle:sTitle artist:sArtist album:sAlbum duration:sDur
                                completion:^(NSArray *l, BOOL sy) {
                if (![sKey isEqualToString:key]) return;
                sLines = l; sSynced = sy; sIdx = -1;
                [self refresh];
            }];
        }
        [self refresh];
    });
}

+ (void)hide {
    sWin.hidden = YES;
    if (sTick) { [sTick invalidate]; sTick = nil; }
}

+ (void)ensureWindow {
    if (sWin) return;
    CGRect sb = [UIScreen mainScreen].bounds;
    CGFloat pw = MIN(sb.size.width, sb.size.height), ph = MAX(sb.size.width, sb.size.height);
    sWin = [[SPDPassWindow alloc] initWithFrame:CGRectMake(0, 0, pw, ph)];
    sWin.windowLevel = 1500;
    sWin.backgroundColor = [UIColor clearColor];
    sHost = [UIView new];
    sHost.backgroundColor = [UIColor clearColor];
    [sWin addSubview:sHost];
    sPill = [UIView new];
    sPill.layer.cornerRadius = 20;
    sLbl = [UILabel new];
    sLbl.textColor = [UIColor whiteColor];
    sLbl.font = [UIFont boldSystemFontOfSize:16];
    sLbl.textAlignment = NSTextAlignmentCenter;
    sLbl.numberOfLines = 2;
    sLbl.backgroundColor = [UIColor clearColor];
    [sPill addSubview:sLbl];
    [sHost addSubview:sPill];
    [sPill addGestureRecognizer:[[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(pan:)]];
    ((SPDPassWindow *)sWin).host = sHost;
    ((SPDPassWindow *)sWin).pill = sPill;
}

+ (UIInterfaceOrientation)orientation {
    UIApplication *app = [UIApplication sharedApplication];
    SEL s = NSSelectorFromString(@"activeInterfaceOrientation");
    if ([app respondsToSelector:s]) return (UIInterfaceOrientation)((NSInteger (*)(id, SEL))objc_msgSend)(app, s);
    return app.statusBarOrientation;
}

// SpringBoard luon o toa do doc: tu xoay host theo huong giao dien hien tai
+ (void)layoutHost:(BOOL)force {
    UIInterfaceOrientation o = [self orientation];
    if (!force && o == sLastO && sHost.bounds.size.width > 0) return;
    sLastO = o;
    sMoved = NO;
    CGRect sb = [UIScreen mainScreen].bounds;
    CGFloat pw = MIN(sb.size.width, sb.size.height), ph = MAX(sb.size.width, sb.size.height);
    BOOL land = UIInterfaceOrientationIsLandscape(o);
    CGFloat ang = o == UIInterfaceOrientationLandscapeLeft ? -M_PI_2 :
                  o == UIInterfaceOrientationLandscapeRight ? M_PI_2 :
                  o == UIInterfaceOrientationPortraitUpsideDown ? M_PI : 0;
    sWin.frame = CGRectMake(0, 0, pw, ph);
    sHost.transform = CGAffineTransformIdentity;
    CGFloat hw = land ? ph : pw, hh = land ? pw : ph;
    sHost.bounds = CGRectMake(0, 0, hw, hh);
    sHost.center = CGPointMake(pw / 2, ph / 2);
    sHost.transform = CGAffineTransformMakeRotation(ang);
    CGFloat bw = MIN(hw - 40, 640);
    sPill.frame = CGRectMake((hw - bw) / 2, hh - 130, bw, 52);
    sLbl.frame = CGRectInset(sPill.bounds, 16, 4);
}

+ (void)refresh {
    int mode = (int)[SPDPrefs intForKey:SPD_K_MINI];
    BOOL want = mode > 0 && sLines.count && sSynced && sTitle.length;
    if (!want) { [self hide]; return; }
    [self ensureWindow];
    [self layoutHost:NO];
    SPDScheme *sc = [SPDTheme schemeForIndex:[SPDPrefs intForKey:SPD_K_SCHEME]];
    sPill.backgroundColor = sc ? [sc.bottom colorWithAlphaComponent:.85] : [UIColor colorWithWhite:0 alpha:.62];
    sWin.hidden = (mode == 2 && [FrontBID() isEqualToString:kSpotify]);
    if (sPlaying && !sTick) {
        sTick = [NSTimer scheduledTimerWithTimeInterval:0.4 target:self selector:@selector(tick) userInfo:nil repeats:YES];
        sTick.tolerance = 0.15;
    } else if (!sPlaying && sTick) { [sTick invalidate]; sTick = nil; }
    [self tick];
}

+ (void)tick {
    if (!sLines.count || !sWin) return;
    int mode = (int)[SPDPrefs intForKey:SPD_K_MINI];
    sWin.hidden = (mode == 0 || (mode == 2 && [FrontBID() isEqualToString:kSpotify]));
    if (sWin.hidden) return;
    [self layoutHost:NO];
    NSInteger i = MiniIndex(sLines, Elapsed() + 0.2 + [SPDPrefs offsetMs] / 1000.0);
    if (i == sIdx && sLbl.text) return;
    sIdx = i;
    NSString *s = i >= 0 ? ((SPDLine *)sLines[i]).text : @"\u266A";
    [UIView transitionWithView:sLbl duration:.25 options:UIViewAnimationOptionTransitionCrossDissolve
                    animations:^{ sLbl.text = s; } completion:nil];
}

+ (void)pan:(UIPanGestureRecognizer *)g {
    UIView *v = g.view;
    CGPoint t = [g translationInView:sHost];
    CGRect b = sHost.bounds;
    CGPoint c = CGPointMake(v.center.x + t.x, v.center.y + t.y);
    c.x = MIN(MAX(c.x, 40), b.size.width - 40);
    c.y = MIN(MAX(c.y, 40), b.size.height - 40);
    v.center = c;
    sMoved = YES;
    [g setTranslation:CGPointZero inView:sHost];
}
@end

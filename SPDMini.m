#import "SPDMini.h"
#import "SPDMedia.h"
#import "SPDLyrics.h"
#import "SPDPrefs.h"
#import "SPDOverlay.h"

static UIView *sBox;
static UILabel *sLbl;
static NSArray *sLines;
static BOOL sSynced, sMoved;
static NSInteger sIdx = -1;
static NSTimer *sTimer;
static NSString *sKey;

static NSInteger MiniIndex(NSArray *l, NSTimeInterval t) {
    NSInteger lo = 0, hi = (NSInteger)l.count - 1, r = -1;
    while (lo <= hi) {
        NSInteger mid = (lo + hi) / 2;
        if (((SPDLine *)l[mid]).time <= t) { r = mid; lo = mid + 1; } else hi = mid - 1;
    }
    return r;
}

@implementation SPDMini

+ (void)bootstrap {
    NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
    [nc addObserver:self selector:@selector(reloadLyrics) name:SPDTrackChangedNotification object:nil];
    [nc addObserver:self selector:@selector(refresh) name:SPDStateChangedNotification object:nil];
    [nc addObserver:self selector:@selector(refresh) name:SPDPrefsChangedNotification object:nil];
    NSTimer *t = [NSTimer scheduledTimerWithTimeInterval:1.5 target:self selector:@selector(refresh) userInfo:nil repeats:YES];
    t.tolerance = 0.5;
}

+ (void)reloadLyrics {
    sLines = nil; sIdx = -1; sKey = nil;
    [self refresh];
}

+ (void)loadIfNeeded {
    SPDMedia *m = [SPDMedia shared];
    if (!m.title.length) return;
    NSString *key = [NSString stringWithFormat:@"%@|%@", m.artist, m.title];
    if ([key isEqualToString:sKey]) return;
    sKey = key;
    [[SPDLyrics shared] fetchTitle:m.title artist:m.artist album:m.album duration:m.duration
                        completion:^(NSArray *l, BOOL sy) {
        if (![sKey isEqualToString:key]) return;
        sLines = l; sSynced = sy; sIdx = -1;
        [self refresh];
    }];
}

+ (void)refresh {
    BOOL enabled = [SPDPrefs boolForKey:SPD_K_MINI];
    if (enabled) [self loadIfNeeded];
    BOOL want = enabled && ![SPDOverlay panelVisible] && sLines.count && sSynced;
    if (!want) {
        sBox.hidden = YES;
        if (sTimer) { [sTimer invalidate]; sTimer = nil; }
        return;
    }
    UIWindow *w = [SPDOverlay hostWindow];
    if (!w) return;
    CGFloat W = w.bounds.size.width, H = w.bounds.size.height;
    if (!sBox) {
        sBox = [UIView new];
        sBox.backgroundColor = [UIColor colorWithWhite:0 alpha:.62];
        sBox.layer.cornerRadius = 18;
        sLbl = [UILabel new];
        sLbl.textColor = [UIColor whiteColor];
        sLbl.font = [UIFont boldSystemFontOfSize:15];
        sLbl.textAlignment = NSTextAlignmentCenter;
        sLbl.numberOfLines = 2;
        sLbl.backgroundColor = [UIColor clearColor];
        [sBox addSubview:sLbl];
        UIPanGestureRecognizer *g = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(pan:)];
        [sBox addGestureRecognizer:g];
    }
    CGFloat bw = MIN(W - 40, 560);
    if (!sMoved) sBox.frame = CGRectMake((W - bw) / 2, H - 150, bw, 48);
    else { CGRect f = sBox.frame; f.size = CGSizeMake(bw, 48); sBox.frame = f; }
    sLbl.frame = CGRectInset(sBox.bounds, 14, 4);
    if (sBox.superview != w) [w addSubview:sBox];
    else if (w.subviews.lastObject != sBox) [w bringSubviewToFront:sBox];
    sBox.hidden = NO;
    if ([SPDMedia shared].playing && !sTimer) {
        sTimer = [NSTimer scheduledTimerWithTimeInterval:0.4 target:self selector:@selector(tick) userInfo:nil repeats:YES];
        sTimer.tolerance = 0.15;
    } else if (![SPDMedia shared].playing && sTimer) { [sTimer invalidate]; sTimer = nil; }
    [self tick];
}

+ (void)tick {
    if (!sLines.count) return;
    NSTimeInterval t = [[SPDMedia shared] elapsed] + 0.2 + [SPDPrefs offsetMs] / 1000.0;
    NSInteger i = MiniIndex(sLines, t);
    if (i == sIdx && sLbl.text) return;
    sIdx = i;
    NSString *s = i >= 0 ? ((SPDLine *)sLines[i]).text : @"\u266A";
    [UIView transitionWithView:sLbl duration:.25 options:UIViewAnimationOptionTransitionCrossDissolve
                    animations:^{ sLbl.text = s; } completion:nil];
}

+ (void)pan:(UIPanGestureRecognizer *)g {
    UIView *v = g.view;
    CGPoint t = [g translationInView:v.superview];
    CGRect b = v.superview.bounds;
    CGPoint c = CGPointMake(v.center.x + t.x, v.center.y + t.y);
    c.x = MIN(MAX(c.x, 40), b.size.width - 40);
    c.y = MIN(MAX(c.y, 40), b.size.height - 40);
    v.center = c;
    sMoved = YES;
    [g setTranslation:CGPointZero inView:v.superview];
}
@end

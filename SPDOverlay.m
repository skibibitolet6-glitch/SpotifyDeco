#import "SPDOverlay.h"
#import "SPDBranding.h"
#import "SPDPanel.h"
#import "SPDMedia.h"
#import "SPDPrefs.h"
#import "SPDDump.h"
#import "SPDSettings.h"
#import "SPDBackground.h"
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>

static NSString *const kContainerClass = @"SPTNowPlayingContainerViewController";
static NSString *const kCarouselClass  = @"SPTNowPlayingCarouselAreaViewController";
static NSString *const kNavBarClass    = @"SPTNowPlayingNavigationBarViewController";
static NSString *const kSettingsRoot   = @"RootSettingsViewController";
static const NSInteger kRowTag = 0x5DEC;
static const CGFloat kDockW = 300;
static const CGFloat kSideW = 230;

@interface SPDMedia (SPDUI)
- (void)spd_setArtworkFromUI:(UIImage *)img;
@end
@implementation SPDMedia (SPDUI)
- (void)spd_setArtworkFromUI:(UIImage *)img {
    if (!img || img == self.artwork) return;
    self.artwork = img;
    [[NSNotificationCenter defaultCenter] postNotificationName:SPDStateChangedNotification object:self];
}
@end

#pragma mark - Helpers

static void SPDLogClass(NSString *n) {
    static NSMutableSet *seen;
    if (!seen) seen = [NSMutableSet set];
    if ([seen containsObject:n] || seen.count > 150) return;
    [seen addObject:n];
    NSString *dir = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
    NSString *p = [dir stringByAppendingPathComponent:[SPD_NAME stringByAppendingString:@"-classes.txt"]];
    NSString *old = [NSString stringWithContentsOfFile:p encoding:NSUTF8StringEncoding error:nil] ?: @"";
    [[old stringByAppendingFormat:@"%@\n", n] writeToFile:p atomically:YES encoding:NSUTF8StringEncoding error:nil];
}

// Nhat ky khung Desktop (tab Spotify tim thay gi): Documents/Spitide-shell-log.txt
static void SPDShellLog(NSString *s) {
    NSString *dir = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
    NSString *p = [dir stringByAppendingPathComponent:[SPD_NAME stringByAppendingString:@"-shell-log.txt"]];
    NSString *old = [NSString stringWithContentsOfFile:p encoding:NSUTF8StringEncoding error:nil] ?: @"";
    if (old.length > 8000) old = [old substringFromIndex:old.length - 4000];
    [[old stringByAppendingFormat:@"[%@] %@\n", [NSDate date], s] writeToFile:p atomically:YES encoding:NSUTF8StringEncoding error:nil];
}

static void SPDCollect(UIView *v, UIView *root, NSMutableArray *out) {
    for (UIView *s in v.subviews) {
        CGSize z = s.bounds.size;
        if (z.width >= 100 && fabs(z.width - z.height) < z.width * 0.2) {
            UIImage *img = nil;
            if ([s isKindOfClass:[UIImageView class]]) img = ((UIImageView *)s).image;
            else {
                id c = s.layer.contents;
                if (c && CFGetTypeID((__bridge CFTypeRef)c) == CGImageGetTypeID())
                    img = [UIImage imageWithCGImage:(__bridge CGImageRef)c];
            }
            if (img) {
                CGRect r = [s convertRect:s.bounds toView:root];
                [out addObject:@{ @"i": img, @"r": [NSValue valueWithCGRect:r] }];
            }
        }
        SPDCollect(s, root, out);
    }
}

static UIViewController *SPDFindChild(UIViewController *vc, NSString *cls) {
    if (!vc) return nil;
    if ([NSStringFromClass([vc class]) isEqualToString:cls]) return vc;
    for (UIViewController *c in vc.childViewControllers) {
        UIViewController *r = SPDFindChild(c, cls);
        if (r) return r;
    }
    return nil;
}

static void SPDButtons(UIView *v, NSMutableArray *o) {
    for (UIView *s in v.subviews) {
        if ([s isKindOfClass:[UIButton class]] && !s.hidden && s.userInteractionEnabled) [o addObject:s];
        SPDButtons(s, o);
    }
}

static UITableView *SPDFindTable(UIView *v) {
    if ([v isKindOfClass:[UITableView class]]) return (UITableView *)v;
    for (UIView *s in v.subviews) {
        UITableView *t = SPDFindTable(s);
        if (t) return t;
    }
    return nil;
}

static UILabel *SPDFirstLabel(UIView *v) {
    if ([v isKindOfClass:[UILabel class]] && ((UILabel *)v).text.length) return (UILabel *)v;
    for (UIView *s in v.subviews) {
        UILabel *l = SPDFirstLabel(s);
        if (l) return l;
    }
    return nil;
}

// ---- Nen tuy chinh duoi toan bo app: lam cac view nen toi cua Spotify trong suot ----
static BOOL SPDDarkSolid(UIColor *c) {
    if (!c) return NO;
    CGColorRef cg = c.CGColor;
    CGColorSpaceRef sp = CGColorGetColorSpace(cg);
    if (!sp || CGColorSpaceGetModel(sp) == kCGColorSpaceModelPattern) return NO;
    if (CGColorGetAlpha(cg) < 0.5) return NO;
    size_t n = CGColorGetNumberOfComponents(cg);
    const CGFloat *p = CGColorGetComponents(cg);
    CGFloat lum = n >= 3 ? 0.299 * p[0] + 0.587 * p[1] + 0.114 * p[2] : p[0];
    return lum < 0.3;
}

static void SPDClear(UIView *v, int depth) {
    if (depth > 60 || v.tag == kRowTag) return;
    if ([NSStringFromClass([v class]) hasPrefix:@"SPD"]) return;                         // panel/dock/sidebar cua tweak
    if ([NSStringFromClass([v.nextResponder class]) hasPrefix:@"SPD"]) return;           // trang cai dat cua tweak
    if ([v isKindOfClass:[UINavigationBar class]]) {
        [(UINavigationBar *)v setBackgroundImage:[UIImage new] forBarMetrics:UIBarMetricsDefault];
        ((UINavigationBar *)v).shadowImage = [UIImage new];
    } else if ([v isKindOfClass:[UITabBar class]]) {
        ((UITabBar *)v).backgroundImage = [UIImage new];
        ((UITabBar *)v).shadowImage = [UIImage new];
    } else if ([v isKindOfClass:[UIToolbar class]]) {
        [(UIToolbar *)v setBackgroundImage:[UIImage new] forToolbarPosition:UIBarPositionAny barMetrics:UIBarMetricsDefault];
    }
    BOOL skip = [v isKindOfClass:[UIImageView class]] || [v isKindOfClass:[UILabel class]] || [v isKindOfClass:[UIControl class]];
    if (!skip && SPDDarkSolid(v.backgroundColor)) v.backgroundColor = [UIColor clearColor];
    for (UIView *s in v.subviews) SPDClear(s, depth + 1);
}

// Desktop: anh bia vuong (playlist/album) bo goc nhu Spotify desktop
static void SPDRoundArt(UIView *v, int depth) {
    if (depth > 30) return;
    for (UIView *s in v.subviews) {
        if ([NSStringFromClass([s class]) hasPrefix:@"SPD"]) continue;
        if ([s isKindOfClass:[UIImageView class]]) {
            CGSize z = s.bounds.size;
            if (z.width >= 90 && z.width <= 420 && fabs(z.width - z.height) < z.width * 0.15 && s.layer.cornerRadius < 1) {
                s.layer.cornerRadius = 8;
                s.layer.masksToBounds = YES;
            }
        }
        SPDRoundArt(s, depth + 1);
    }
}

#pragma mark - Tab bar cua Spotify (de thanh ben trai dieu khien)

static void SPDGatherControls(UIView *v, int d, NSMutableArray *out) {
    for (UIView *s in v.subviews) {
        if ([s isKindOfClass:[UIControl class]] && s.bounds.size.width < 400 && s.bounds.size.height < 120) [out addObject:s];
        if (d < 6) SPDGatherControls(s, d + 1, out);
    }
}

static void SPDFindTabBars(UIView *v, int d, NSMutableArray *out) {
    for (UIView *s in v.subviews) {
        NSString *cn = NSStringFromClass([s class]).lowercaseString;
        if ([cn rangeOfString:@"tabbar"].location != NSNotFound && ![cn hasSuffix:@"controller"]) { [out addObject:s]; continue; }
        if (d < 8) SPDFindTabBars(s, d + 1, out);
    }
}

static CGFloat SPDWinX(UIView *v) { return [v convertRect:v.bounds toView:nil].origin.x; }
static CGFloat SPDWinY(UIView *v) { return [v convertRect:v.bounds toView:nil].origin.y; }

static NSArray *SPDTabControls(UIWindow *w) {
    UIView *rv = w.rootViewController.view;
    if (!rv) return @[];
    NSMutableArray *bars = [NSMutableArray array];
    SPDFindTabBars(rv, 0, bars);
    for (UIView *b in bars) {
        NSMutableArray *c = [NSMutableArray array];
        SPDGatherControls(b, 0, c);
        if (c.count >= 3) {
            [c sortUsingComparator:^NSComparisonResult(UIView *a, UIView *bb) { return SPDWinX(a) < SPDWinX(bb) ? NSOrderedAscending : NSOrderedDescending; }];
            return c;
        }
    }
    // Du phong: nhom control nam thap nhat man hinh (thanh tab o day)
    NSMutableArray *all = [NSMutableArray array];
    SPDGatherControls(rv, 0, all);
    CGFloat maxY = -1;
    for (UIView *c in all) if (!c.hidden) maxY = MAX(maxY, SPDWinY(c));
    NSMutableArray *low = [NSMutableArray array];
    for (UIView *c in all) if (!c.hidden && SPDWinY(c) >= maxY - 8) [low addObject:c];
    if (low.count >= 3 && low.count <= 6) {
        [low sortUsingComparator:^NSComparisonResult(UIView *a, UIView *bb) { return SPDWinX(a) < SPDWinX(bb) ? NSOrderedAscending : NSOrderedDescending; }];
        return low;
    }
    return @[];
}

static NSString *SPDTabTitle(UIControl *c, NSInteger i) {
    NSString *t = c.accessibilityLabel;
    if (t.length) return t;
    if ([c isKindOfClass:[UIButton class]]) { t = [(UIButton *)c titleForState:UIControlStateNormal]; if (t.length) return t; }
    UILabel *l = SPDFirstLabel(c);
    if (l.text.length) return l.text;
    NSArray *d = @[ @"Duyệt tìm", @"Tìm kiếm", @"Radio", @"Nhạc của bạn" ];
    return d[i % d.count];
}

#pragma mark - Dock (cot Now Playing ben phai, kieu Spotify desktop)

static NSString *SPDDockFmt(NSTimeInterval t) {
    int s = (int)MAX(t, 0);
    return [NSString stringWithFormat:@"%d:%02d", s / 60, s % 60];
}

static UIImage *SPDDockImg(UIImage *img, CGFloat side, CGFloat r, UIColor *ring) {
    if (side < 2) return nil;
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(side, side), NO, 0);
    CGContextRef cg = UIGraphicsGetCurrentContext();
    CGContextSaveGState(cg);
    [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(0, 0, side, side) cornerRadius:r] addClip];
    if (img) {
        CGSize z = img.size;
        CGFloat sc = MAX(side / z.width, side / z.height);
        CGFloat w = z.width * sc, h = z.height * sc;
        [img drawInRect:CGRectMake((side - w) / 2, (side - h) / 2, w, h)];
    } else {
        [[UIColor colorWithWhite:.2 alpha:1] setFill];
        UIRectFill(CGRectMake(0, 0, side, side));
    }
    CGContextRestoreGState(cg);
    if (ring) {
        UIBezierPath *p = [UIBezierPath bezierPathWithRoundedRect:CGRectInset(CGRectMake(0, 0, side, side), 2, 2) cornerRadius:MAX(0, r - 2)];
        p.lineWidth = 4;
        [ring setStroke];
        [p stroke];
    }
    UIImage *o = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return o;
}

// 0 play, 1 pause, 2 prev, 3 next
static UIImage *SPDDockIcon(int kind, CGFloat s) {
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(s, s), NO, 0);
    UIBezierPath *p = [UIBezierPath bezierPath];
    void (^tri)(CGFloat, CGFloat, CGFloat, CGFloat, CGFloat, CGFloat) = ^(CGFloat ax, CGFloat ay, CGFloat bx, CGFloat by, CGFloat cx, CGFloat cy) {
        [p moveToPoint:CGPointMake(s * ax, s * ay)];
        [p addLineToPoint:CGPointMake(s * bx, s * by)];
        [p addLineToPoint:CGPointMake(s * cx, s * cy)];
        [p closePath];
    };
    if (kind == 0) tri(.30, .16, .30, .84, .84, .5);
    else if (kind == 1) {
        [p appendPath:[UIBezierPath bezierPathWithRect:CGRectMake(s * .24, s * .16, s * .17, s * .68)]];
        [p appendPath:[UIBezierPath bezierPathWithRect:CGRectMake(s * .59, s * .16, s * .17, s * .68)]];
    } else if (kind == 2) {
        [p appendPath:[UIBezierPath bezierPathWithRect:CGRectMake(s * .15, s * .18, s * .1, s * .64)]];
        tri(.85, .18, .85, .82, .3, .5);
    } else {
        [p appendPath:[UIBezierPath bezierPathWithRect:CGRectMake(s * .75, s * .18, s * .1, s * .64)]];
        tri(.15, .18, .15, .82, .7, .5);
    }
    [[UIColor whiteColor] setFill];
    [p fill];
    UIImage *i = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return [i imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
}

static UIImage *SPDDockThumb(CGFloat d, UIColor *c) {
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(d, d), NO, 0);
    [c setFill];
    [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(0, 0, d, d)] fill];
    UIImage *i = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return i;
}

@interface SPDDockView : UIView
- (void)refresh;
@end

@implementation SPDDockView {
    UIImageView *_ring, *_edge;
    UIButton *_cover, *_prev, *_play, *_next;
    UILabel *_title, *_artist, *_cur, *_tot, *_hint;
    UISlider *_slider;
    NSTimer *_timer;
    UIImage *_shown;
    CGFloat _ringSide, _coverSide;
    BOOL _drag;
}

- (UILabel *)lab:(NSTextAlignment)al {
    UILabel *l = [UILabel new];
    l.textAlignment = al;
    l.backgroundColor = [UIColor clearColor];
    [self addSubview:l];
    return l;
}

- (instancetype)initWithFrame:(CGRect)f {
    if (!(self = [super initWithFrame:f])) return nil;
    self.backgroundColor = [UIColor colorWithWhite:0 alpha:.38];
    self.autoresizingMask = UIViewAutoresizingNone;
    _edge = [UIImageView new];
    _edge.backgroundColor = [UIColor colorWithWhite:1 alpha:.12];
    [self addSubview:_edge];
    _ring = [UIImageView new];
    [self addSubview:_ring];
    _title = [self lab:NSTextAlignmentCenter];
    _title.adjustsFontSizeToFitWidth = YES; _title.minimumScaleFactor = .6;
    _artist = [self lab:NSTextAlignmentCenter];
    _cur = [self lab:NSTextAlignmentLeft];
    _tot = [self lab:NSTextAlignmentRight];
    _hint = [self lab:NSTextAlignmentCenter];
    _hint.text = @"Chạm ảnh để xem lời bài hát";
    _slider = [UISlider new];
    [_slider addTarget:self action:@selector(sDown) forControlEvents:UIControlEventTouchDown];
    [_slider addTarget:self action:@selector(sChg) forControlEvents:UIControlEventValueChanged];
    [_slider addTarget:self action:@selector(sUp) forControlEvents:UIControlEventTouchUpInside | UIControlEventTouchUpOutside | UIControlEventTouchCancel];
    [self addSubview:_slider];
    _prev = [UIButton buttonWithType:UIButtonTypeCustom];
    [_prev setImage:SPDDockIcon(2, 28) forState:UIControlStateNormal];
    [_prev addTarget:self action:@selector(onPrev) forControlEvents:UIControlEventTouchUpInside];
    _play = [UIButton buttonWithType:UIButtonTypeCustom];
    [_play addTarget:self action:@selector(onPlay) forControlEvents:UIControlEventTouchUpInside];
    _next = [UIButton buttonWithType:UIButtonTypeCustom];
    [_next setImage:SPDDockIcon(3, 28) forState:UIControlStateNormal];
    [_next addTarget:self action:@selector(onNext) forControlEvents:UIControlEventTouchUpInside];
    _cover = [UIButton buttonWithType:UIButtonTypeCustom];
    [_cover addTarget:[SPDOverlay class] action:@selector(userToggle) forControlEvents:UIControlEventTouchUpInside];
    for (UIView *v in @[ _prev, _play, _next, _cover ]) [self addSubview:v];

    NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
    [nc addObserver:self selector:@selector(refresh) name:SPDStateChangedNotification object:nil];
    [nc addObserver:self selector:@selector(refresh) name:SPDTrackChangedNotification object:nil];
    [nc addObserver:self selector:@selector(refresh) name:SPDPrefsChangedNotification object:nil];
    return self;
}

- (void)dealloc { [[NSNotificationCenter defaultCenter] removeObserver:self]; [_timer invalidate]; }

- (void)didMoveToWindow {
    [super didMoveToWindow];
    [_timer invalidate]; _timer = nil;
    if (self.window) {
        _timer = [NSTimer scheduledTimerWithTimeInterval:0.5 target:self selector:@selector(tick) userInfo:nil repeats:YES];
        _timer.tolerance = 0.2;
        [self refresh];
    }
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat W = self.bounds.size.width, H = self.bounds.size.height, m = 24, y = 40;
    _edge.frame = CGRectMake(0, 0, 1, H);
    CGFloat rs = MIN(170, W - 2 * m);
    _ring.frame = CGRectMake((W - rs) / 2, y, rs, rs); y += rs + 14;
    _title.frame = CGRectMake(m, y, W - 2 * m, 28); y += 28;
    _artist.frame = CGRectMake(m, y, W - 2 * m, 20); y += 28;
    _slider.frame = CGRectMake(m, y, W - 2 * m, 28); y += 28;
    _cur.frame = CGRectMake(m, y, (W - 2 * m) / 2, 16);
    _tot.frame = CGRectMake(W / 2, y, (W - 2 * m) / 2, 16); y += 22;
    CGFloat bw = (W - 2 * m) / 3;
    _prev.frame = CGRectMake(m, y, bw, 52);
    _play.frame = CGRectMake(m + bw, y - 4, bw, 60);
    _next.frame = CGRectMake(m + bw * 2, y, bw, 52); y += 66;
    CGFloat cs = MAX(60, MIN(W - 2 * m, H - y - 44));
    _cover.frame = CGRectMake((W - cs) / 2, y, cs, cs);
    _hint.frame = CGRectMake(m, y + cs + 6, W - 2 * m, 16);
    if (fabs(rs - _ringSide) > 1 || fabs(cs - _coverSide) > 1) { _ringSide = rs; _coverSide = cs; _shown = nil; [self refresh]; }
}

- (void)refresh {
    if (!self.window) return;
    SPDMedia *m = [SPDMedia shared];
    UIColor *w = [UIColor whiteColor];
    UIColor *cText = [SPDPrefs colorForKey:SPD_K_CTEXT fallback:w], *cBtn = [SPDPrefs colorForKey:SPD_K_CBTN fallback:w];
    UIColor *cSl = [SPDPrefs colorForKey:SPD_K_CSLIDER fallback:w], *cRing = [SPDPrefs colorForKey:SPD_K_CRING fallback:[UIColor colorWithWhite:1 alpha:.9]];
    UIColor *cArt = [SPDPrefs colorForKey:SPD_K_CARTIST fallback:nil], *cTime = [SPDPrefs colorForKey:SPD_K_CTIME fallback:nil];
    _title.font = [SPDPrefs fontForKey:SPD_K_FTITLE size:20 bold:YES];
    _artist.font = [SPDPrefs fontForKey:SPD_K_FARTIST size:14 bold:NO];
    _cur.font = _tot.font = [SPDPrefs fontForKey:SPD_K_FSMALL size:11 bold:NO];
    _hint.font = [SPDPrefs fontForKey:SPD_K_FSMALL size:11 bold:NO];
    _title.textColor = cText;
    _artist.textColor = cArt ?: [cText colorWithAlphaComponent:.7];
    _cur.textColor = _tot.textColor = cTime ?: [cText colorWithAlphaComponent:.6];
    _hint.textColor = [(cTime ?: cText) colorWithAlphaComponent:.4];
    _prev.tintColor = _next.tintColor = _play.tintColor = cBtn;
    _slider.minimumTrackTintColor = cSl;
    _slider.maximumTrackTintColor = [cSl colorWithAlphaComponent:.25];
    [_slider setThumbImage:SPDDockThumb(10, cSl) forState:UIControlStateNormal];
    _title.text = m.title.length ? m.title : @"Spotify";
    _artist.text = m.artist;
    _tot.text = SPDDockFmt(m.duration);
    _slider.maximumValue = MAX(m.duration, 1);
    [_play setImage:SPDDockIcon(m.playing ? 1 : 0, 36) forState:UIControlStateNormal];
    UIImage *a = m.artwork;
    if ((a != _shown || !_ring.image) && _ringSide > 1) {
        _shown = a;
        _ring.image = SPDDockImg(a, _ringSide, _ringSide / 2, cRing);
        [_cover setImage:SPDDockImg(a, _coverSide, 14, nil) forState:UIControlStateNormal];
    }
    [self tick];
}

- (void)tick {
    SPDMedia *m = [SPDMedia shared];
    if (!_drag) _slider.value = [m elapsed];
    _cur.text = SPDDockFmt(_drag ? _slider.value : [m elapsed]);
}

- (void)onPrev { [[SPDMedia shared] previous]; }
- (void)onPlay { [[SPDMedia shared] togglePlayPause]; }
- (void)onNext { [[SPDMedia shared] next]; }
- (void)sDown { _drag = YES; }
- (void)sChg { _cur.text = SPDDockFmt(_slider.value); }
- (void)sUp { _drag = NO; [[SPDMedia shared] seekTo:_slider.value]; }
@end

#pragma mark - Sidebar (thanh dieu huong ben trai, kieu Spotify desktop)

@interface SPDSideView : UIView
- (void)refresh;
@end

@implementation SPDSideView {
    UILabel *_logo;
    UIImageView *_edge;
    NSMutableArray *_rows;
    UIButton *_lyr, *_set;
    NSTimer *_timer;
    NSArray *_titles;
    NSInteger _sel;
}

- (UIButton *)mkBtn:(SEL)s {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
    b.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeft;
    b.contentEdgeInsets = UIEdgeInsetsMake(0, 16, 0, 8);
    b.layer.cornerRadius = 8;
    [b addTarget:self action:s forControlEvents:UIControlEventTouchUpInside];
    [self addSubview:b];
    return b;
}

- (instancetype)initWithFrame:(CGRect)f {
    if (!(self = [super initWithFrame:f])) return nil;
    self.backgroundColor = [UIColor colorWithWhite:0 alpha:.38];
    _rows = [NSMutableArray array];
    _logo = [UILabel new];
    _logo.text = SPD_NAME;
    _logo.backgroundColor = [UIColor clearColor];
    [self addSubview:_logo];
    _edge = [UIImageView new];
    _edge.backgroundColor = [UIColor colorWithWhite:1 alpha:.12];
    [self addSubview:_edge];
    _lyr = [self mkBtn:@selector(onLyr)];
    [_lyr setTitle:@"\u266A  Lời bài hát" forState:UIControlStateNormal];
    _set = [self mkBtn:@selector(onSet)];
    [_set setTitle:@"\u2699  Cài đặt Spitide" forState:UIControlStateNormal];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(refresh) name:SPDPrefsChangedNotification object:nil];
    return self;
}

- (void)dealloc { [[NSNotificationCenter defaultCenter] removeObserver:self]; [_timer invalidate]; }

- (void)didMoveToWindow {
    [super didMoveToWindow];
    [_timer invalidate]; _timer = nil;
    if (self.window) {
        _timer = [NSTimer scheduledTimerWithTimeInterval:0.8 target:self selector:@selector(refresh) userInfo:nil repeats:YES];
        _timer.tolerance = 0.3;
        [self refresh];
    }
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat W = self.bounds.size.width, H = self.bounds.size.height;
    _edge.frame = CGRectMake(W - 1, 0, 1, H);
    _logo.frame = CGRectMake(20, 34, W - 40, 36);
    CGFloat y = 92;
    for (UIButton *b in _rows) { b.frame = CGRectMake(10, y, W - 20, 44); y += 48; }
    _lyr.frame = CGRectMake(10, H - 108, W - 20, 44);
    _set.frame = CGRectMake(10, H - 58, W - 20, 44);
}

- (void)styleBtn:(UIButton *)b selected:(BOOL)s {
    UIColor *cText = [SPDPrefs colorForKey:SPD_K_CTEXT fallback:[UIColor whiteColor]];
    b.titleLabel.font = [SPDPrefs fontForKey:SPD_K_FSMALL size:16 bold:YES];
    [b setTitleColor:s ? cText : [cText colorWithAlphaComponent:.65] forState:UIControlStateNormal];
    b.backgroundColor = s ? [UIColor colorWithWhite:1 alpha:.14] : [UIColor clearColor];
}

- (void)refresh {
    if (!self.window) return;
    NSArray *c = SPDTabControls(self.window);
    NSMutableArray *t = [NSMutableArray array];
    for (NSUInteger i = 0; i < c.count; i++) [t addObject:SPDTabTitle(c[i], (NSInteger)i)];
    if (![t isEqualToArray:_titles]) {
        _titles = t;
        for (UIButton *b in _rows) [b removeFromSuperview];
        [_rows removeAllObjects];
        for (NSUInteger i = 0; i < t.count; i++) {
            UIButton *b = [self mkBtn:@selector(onItem:)];
            b.tag = (NSInteger)i;
            [b setTitle:t[i] forState:UIControlStateNormal];
            [_rows addObject:b];
        }
        SPDShellLog([NSString stringWithFormat:@"tab controls=%lu titles=%@ classes=%@", (unsigned long)c.count, t,
                     [[c valueForKeyPath:@"class"] description]]);
        [self setNeedsLayout];
    }
    for (NSUInteger i = 0; i < c.count; i++) if (((UIControl *)c[i]).selected) _sel = (NSInteger)i;
    UIColor *acc = [SPDPrefs colorForKey:SPD_K_CHI fallback:[UIColor colorWithRed:0.12 green:0.73 blue:0.33 alpha:1]];
    _logo.font = [SPDPrefs fontForKey:SPD_K_FTITLE size:24 bold:YES];
    _logo.textColor = acc;
    for (UIButton *b in _rows) [self styleBtn:b selected:b.tag == _sel];
    [self styleBtn:_lyr selected:NO];
    [self styleBtn:_set selected:NO];
}

- (void)onItem:(UIButton *)b {
    NSArray *c = SPDTabControls(self.window);
    if (b.tag < (NSInteger)c.count) {
        [(UIControl *)c[b.tag] sendActionsForControlEvents:UIControlEventTouchUpInside];
        _sel = b.tag;
        [self refresh];
    } else SPDShellLog(@"onItem: khong tim thay control tab");
}
- (void)onLyr { [SPDOverlay userToggle]; }
- (void)onSet { [SPDOverlay openSettings:nil]; }
@end

#pragma mark - Manager

static SPDPanel *sPanel;
static UIButton *sHandle;
static NSHashTable *sPlayers;                 // container VC dang hien
static __weak UIViewController *sCarousel;    // carousel anh bia cua Spotify
static BOOL sAuto, sDumped, sRootHid, sShellRoot;
static CGFloat sBarsBase = -1;                // chieu cao thanh tab Spotify (do luc bat khung Desktop)
static NSMapTable *sSeen;                     // anh -> cac bai da thay (phat hien placeholder)
static NSHashTable *sBlack;                   // anh placeholder
static SPDBackground *sGBG;                   // nen tuy chinh nam duoi toan bo window
static NSString *sGSig;
static __weak UIWindow *sGHost;               // window dang giu nen
static SPDDockView *sDock;
static SPDSideView *sSide;

@implementation SPDOverlay

+ (void)bootstrap {
    NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
    NSOperationQueue *mq = [NSOperationQueue mainQueue];
    void (^ens)(NSNotification *) = ^(NSNotification *n) { [self ensure]; };
    [nc addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:mq usingBlock:ens];
    [nc addObserverForName:UIWindowDidBecomeKeyNotification object:nil queue:mq usingBlock:ens];
    [nc addObserverForName:UIWindowDidBecomeVisibleNotification object:nil queue:mq usingBlock:ens];
    [nc addObserverForName:SPDPrefsChangedNotification object:nil queue:mq usingBlock:ens];
    [nc addObserverForName:UIApplicationDidChangeStatusBarOrientationNotification object:nil queue:mq usingBlock:^(NSNotification *n) {
        dispatch_async(dispatch_get_main_queue(), ^{ [self relayout]; });
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [self relayout]; });
    }];
    [nc addObserverForName:SPDTrackChangedNotification object:nil queue:mq usingBlock:^(NSNotification *n) { [self scheduleHarvests]; [self ensure]; }];
    NSTimer *t = [NSTimer scheduledTimerWithTimeInterval:1.5 target:self selector:@selector(ensure) userInfo:nil repeats:YES];
    t.tolerance = 0.5;
}

+ (UIWindow *)hostWindow {
    UIApplication *a = [UIApplication sharedApplication];
    UIWindow *w = a.keyWindow;
    if (w && w.windowLevel == UIWindowLevelNormal && !w.hidden) return w;
    for (UIWindow *x in a.windows) if (x.windowLevel == UIWindowLevelNormal && !x.hidden) return x;
    return w;
}

+ (UIViewController *)currentPlayer { return sPlayers.allObjects.firstObject; }
+ (BOOL)panelVisible { return sPanel.superview != nil; }
+ (BOOL)bgEnabled { return sGBG.enabled; }

#pragma mark Background under the whole app

+ (void)syncBackground:(UIWindow *)w {
    BOOL want = [SPDPrefs boolForKey:SPD_K_BG] && [SPDBackground path] != nil;
    if (!sGBG) {
        if (!want) return;
        sGBG = [[SPDBackground alloc] initWithHost:w.layer above:nil];
        sGHost = w;
        sGSig = nil;
    } else if (sGHost != w) {      // window thay doi (vd sau man hinh khoi dong): chuyen nen sang window moi
        sGHost = w;
        [sGBG setFrame:w.bounds];
        [sGBG rehost:w.layer];
        [[NSNotificationCenter defaultCenter] postNotificationName:@"SPDBackgroundChanged" object:nil];
    }
    NSString *sig = [NSString stringWithFormat:@"%d|%ld|%ld", want, (long)[SPDPrefs intForKey:SPD_K_BGVER], (long)[SPDPrefs intForKey:SPD_K_BGDIM]];
    [sGBG setFrame:w.bounds];
    if (![sig isEqualToString:sGSig]) {
        sGSig = sig;
        [sGBG reload];
        [[NSNotificationCenter defaultCenter] postNotificationName:@"SPDBackgroundChanged" object:nil];
    }
    [sGBG setActive:sGBG.enabled];

    if (sGBG.enabled && [SPDPrefs boolForKey:SPD_K_BGALL]) {
        static CFTimeInterval last;
        CFTimeInterval now = CACurrentMediaTime();
        if (now - last > 0.6) {
            last = now;
            for (UIView *s in w.subviews) SPDClear(s, 0);
        }
    }
}

// Khung Desktop (iPad ngang): thanh trai (tab Spotify) + giao dien Spotify o giua + cot Now Playing phai.
// Thanh tab/mini-player goc cua Spotify bi day ra ngoai man hinh (keo dai root view xuong duoi).
+ (void)syncShell:(UIWindow *)w {
    UIView *rv = w.rootViewController.view;
    CGFloat W = w.bounds.size.width, H = w.bounds.size.height;
    BOOL desk = rv && [SPDPrefs uiStyle] == 1 && W >= 900 && !sPanel.superview && !w.rootViewController.presentedViewController;
    BOOL wantDock = desk && [SPDMedia shared].title.length > 0;
    CGFloat L = desk ? kSideW : 0, R = wantDock ? kDockW : 0;

    if (desk) {
        if (!sSide) sSide = [[SPDSideView alloc] initWithFrame:CGRectZero];
        CGRect sf = CGRectMake(0, 0, kSideW, H);
        if (!CGRectEqualToRect(sSide.frame, sf)) sSide.frame = sf;
        if (sSide.superview != w) [w addSubview:sSide];
    } else if (sSide.superview) [sSide removeFromSuperview];

    if (wantDock) {
        if (!sDock) sDock = [[SPDDockView alloc] initWithFrame:CGRectZero];
        CGRect df = CGRectMake(W - kDockW, 0, kDockW, H);
        if (!CGRectEqualToRect(sDock.frame, df)) sDock.frame = df;
        if (sDock.superview != w) [w addSubview:sDock];
    } else if (sDock.superview) [sDock removeFromSuperview];

    if (desk) {
        UIViewController *root = w.rootViewController;
        UIViewController *attach = SPDFindChild(root, @"SPTBarAttachmentContainerViewController");
        CGFloat attachH = attach.isViewLoaded ? attach.view.frame.size.height : 0;
        if (sBarsBase < 0) {        // do 1 lan khi root view con nguyen ven
            UIViewController *nav = SPDFindChild(root, @"SPNavigationController");
            CGFloat b = 65;
            if (nav.isViewLoaded && rv.frame.size.height <= H + 1) {
                CGFloat m = rv.frame.size.height - nav.view.frame.size.height - attachH;
                if (m >= 20 && m <= 200) b = m;
            }
            sBarsBase = b;
            SPDShellLog([NSString stringWithFormat:@"shell on: bars=%.0f attach=%.0f", b, attachH]);
        }
        CGRect rf = CGRectMake(L, 0, W - L - R, H + sBarsBase + attachH);
        if (!CGRectEqualToRect(rv.frame, rf)) rv.frame = rf;
        sShellRoot = YES;
        static CFTimeInterval last;
        CFTimeInterval now = CACurrentMediaTime();
        if (now - last > 1.0) { last = now; SPDRoundArt(rv, 0); }
    } else if (sShellRoot) {
        sShellRoot = NO;
        sBarsBase = -1;
        rv.frame = w.bounds;
    }
}

// Khi panel hien tren nen tuy chinh: an root view cua Spotify de khong lo giao dien Spotify (da trong suot) xuyen qua
+ (void)setRootHidden:(BOOL)h {
    UIView *rv = [self hostWindow].rootViewController.view;
    if (!rv) return;
    if (h && [self bgEnabled]) { rv.hidden = YES; sRootHid = YES; }
    else if (sRootHid) { rv.hidden = NO; sRootHid = NO; }
}

+ (void)ensure {
    UIWindow *w = [self hostWindow];
    if (!w) return;
    [self syncBackground:w];
    [self syncShell:w];
    if (sRootHid && !sPanel.superview) [self setRootHidden:NO];
    BOOL moved = NO;
    if ([SPDPrefs boolForKey:SPD_K_HANDLE]) {
        if (!sHandle) {
            sHandle = [UIButton buttonWithType:UIButtonTypeCustom];
            sHandle.frame = CGRectMake(w.bounds.size.width - 52, 90, 40, 40);
            sHandle.backgroundColor = [UIColor colorWithRed:0.12 green:0.73 blue:0.33 alpha:.92];
            sHandle.layer.cornerRadius = 20;
            sHandle.titleLabel.font = [UIFont boldSystemFontOfSize:20];
            [sHandle setTitle:@"\u266A" forState:UIControlStateNormal];
            [sHandle addTarget:self action:@selector(userToggle) forControlEvents:UIControlEventTouchUpInside];
            [sHandle addGestureRecognizer:[[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(pan:)]];
        }
        if (sHandle.superview != w) { [w addSubview:sHandle]; moved = YES; }
    } else if (sHandle.superview) {
        [sHandle removeFromSuperview];
    }
    if (sPanel.superview && sPanel.superview != w) { [w addSubview:sPanel]; moved = YES; }

    NSMutableArray *tail = [NSMutableArray array];
    if (sPanel.superview == w) [tail addObject:sPanel];
    if (sHandle.superview == w) [tail addObject:sHandle];
    NSArray *s = w.subviews;
    NSUInteger n = tail.count;
    BOOL ok = s.count >= n;
    for (NSUInteger i = 0; ok && i < n; i++) if (s[s.count - n + i] != tail[i]) ok = NO;
    if (!ok) for (UIView *v in tail) [w bringSubviewToFront:v];
    if (moved) [self relayout];
}

+ (void)pan:(UIPanGestureRecognizer *)g {
    UIView *v = g.view;
    CGPoint t = [g translationInView:v.superview];
    CGRect b = v.superview.bounds;
    CGPoint c = CGPointMake(v.center.x + t.x, v.center.y + t.y);
    c.x = MIN(MAX(c.x, 20), b.size.width - 20);
    c.y = MIN(MAX(c.y, 20), b.size.height - 20);
    v.center = c;
    [g setTranslation:CGPointZero inView:v.superview];
}

#pragma mark Panel show/hide

+ (void)setPlayersAlpha:(CGFloat)a {
    for (UIViewController *vc in sPlayers.allObjects) if (vc.isViewLoaded) vc.view.alpha = a;
}

+ (void)showAnimated:(BOOL)anim {
    UIWindow *w = [self hostWindow];
    if (!w) return;
    if (!sPanel) sPanel = [[SPDPanel alloc] initWithFrame:w.bounds];
    [self setPlayersAlpha:0];
    [self syncBackground:w];
    [self setRootHidden:YES];
    if (sPanel.superview) {
        [sPanel.layer removeAllAnimations];
        sPanel.alpha = 1;
        return;
    }
    sPanel.alpha = anim ? 0 : 1;
    [w addSubview:sPanel];
    [self ensure];
    [self relayout];
    [sPanel setActive:YES];
    [self harvestArtwork];
    if (anim) [UIView animateWithDuration:.25 animations:^{ sPanel.alpha = 1; }];
}

+ (void)hideAnimated:(BOOL)anim restore:(BOOL)restore {
    if (restore) [self setPlayersAlpha:1];
    [self setRootHidden:NO];
    if (!sPanel.superview) return;
    void (^done)(void) = ^{ [sPanel removeFromSuperview]; [sPanel setActive:NO]; [self ensure]; };
    if (anim) {
        [UIView animateWithDuration:.2 animations:^{ sPanel.alpha = 0; } completion:^(BOOL f) {
            if (sPanel.alpha < 0.01) done();
        }];
    } else done();
}

+ (void)userToggle {
    sAuto = NO;
    if (sPanel.superview) [self hideAnimated:YES restore:YES];
    else [self showAnimated:YES];
}

+ (void)relayout {
    UIView *w = sPanel.superview;
    if (w) sPanel.frame = w.bounds;
    UIWindow *hw = [self hostWindow];
    if (hw) [self syncShell:hw];
    UIView *h = sHandle.superview;
    if (h) {
        CGRect b = h.bounds; CGPoint c = sHandle.center;
        c.x = MIN(MAX(c.x, 20), b.size.width - 20);
        c.y = MIN(MAX(c.y, 20), b.size.height - 20);
        sHandle.center = c;
    }
}

#pragma mark Leave Now Playing

+ (BOOL)triggerBack:(UIViewController *)vc {
    UIViewController *nb = SPDFindChild(vc, kNavBarClass);
    if (!nb || !nb.isViewLoaded) return NO;
    NSMutableArray *bs = [NSMutableArray array];
    SPDButtons(nb.view, bs);
    if (!bs.count) return NO;
    UIButton *pick = nil;
    NSArray *hints = @[ @"close", @"dismiss", @"back", @"collapse", @"down", @"hide", @"minimi" ];
    for (UIButton *b in bs) {
        for (id t in b.allTargets) {
            if ([t isKindOfClass:[NSNull class]]) continue;
            for (NSString *a in [b actionsForTarget:t forControlEvent:UIControlEventTouchUpInside]) {
                NSString *l = a.lowercaseString;
                for (NSString *h in hints) if ([l rangeOfString:h].location != NSNotFound) { pick = b; break; }
                if (pick) break;
            }
            if (pick) break;
        }
        if (pick) break;
    }
    if (!pick) {
        CGFloat bx = CGFLOAT_MAX;
        for (UIButton *b in bs) {
            CGFloat x = [b convertRect:b.bounds toView:nil].origin.x;
            if (x < bx) { bx = x; pick = b; }
        }
    }
    [pick sendActionsForControlEvents:UIControlEventTouchUpInside];
    return YES;
}

+ (BOOL)dismissFallback:(UIViewController *)vc {
    for (UIViewController *p = vc; p; p = p.parentViewController) {
        if (p.presentingViewController) { [p dismissViewControllerAnimated:YES completion:nil]; return YES; }
        UINavigationController *nc = p.navigationController;
        if (nc && nc.viewControllers.count > 1) { [nc popViewControllerAnimated:YES]; return YES; }
    }
    return NO;
}

+ (void)closeAndLeave {
    UIViewController *vc = sPlayers.allObjects.firstObject;
    if (!vc) { sAuto = NO; [self hideAnimated:YES restore:YES]; return; }
    sAuto = YES;
    [self setRootHidden:NO];
    if (![self triggerBack:vc]) [self dismissFallback:vc];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.9 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if ([sPlayers containsObject:vc] && vc.isViewLoaded && vc.view.window) {
            sAuto = NO;
            [self hideAnimated:YES restore:YES];
        }
    });
}

#pragma mark Artwork from Spotify UI

+ (void)scheduleHarvests {
    for (NSNumber *d in @[ @0.3, @1.0, @2.2, @4.5 ])
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(d.doubleValue * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [self harvestArtwork]; });
}

+ (void)harvestArtwork {
    UIViewController *c = sCarousel;
    if (!c || !c.isViewLoaded) return;
    UIView *root = c.view;
    NSMutableArray *all = [NSMutableArray array];
    SPDCollect(root, root, all);
    if (!all.count) return;
    CGPoint ctr = CGPointMake(CGRectGetMidX(root.bounds), CGRectGetMidY(root.bounds));
    NSMutableArray *cand = [NSMutableArray array];
    CGFloat d0 = CGFLOAT_MAX;
    for (NSDictionary *d in all) {
        CGRect r = [d[@"r"] CGRectValue];
        CGFloat dx = CGRectGetMidX(r) - ctr.x, dy = CGRectGetMidY(r) - ctr.y;
        d0 = MIN(d0, sqrt(dx * dx + dy * dy));
    }
    for (NSDictionary *d in all) {
        CGRect r = [d[@"r"] CGRectValue];
        CGFloat dx = CGRectGetMidX(r) - ctr.x, dy = CGRectGetMidY(r) - ctr.y;
        if (sqrt(dx * dx + dy * dy) <= d0 + 40) [cand addObject:d[@"i"]];
    }
    [cand sortUsingComparator:^NSComparisonResult(UIImage *a, UIImage *b) {
        CGFloat pa = a.size.width * a.scale * a.size.height * a.scale, pb = b.size.width * b.scale * b.size.height * b.scale;
        return pa > pb ? NSOrderedAscending : (pa < pb ? NSOrderedDescending : NSOrderedSame);
    }];
    if (!sSeen) { sSeen = [NSMapTable weakToStrongObjectsMapTable]; sBlack = [NSHashTable weakObjectsHashTable]; }
    SPDMedia *m = [SPDMedia shared];
    NSString *key = [NSString stringWithFormat:@"%@|%@", m.artist, m.title];
    UIImage *best = nil;
    for (UIImage *img in cand) {
        NSMutableSet *ks = [sSeen objectForKey:img];
        if (!ks) { ks = [NSMutableSet set]; [sSeen setObject:ks forKey:img]; }
        [ks addObject:key];
        if (ks.count >= 2) [sBlack addObject:img];
        if ([sBlack containsObject:img]) continue;
        if (MIN(img.size.width, img.size.height) * img.scale < 280) continue;
        best = img; break;
    }
    if (best) [[SPDMedia shared] spd_setArtworkFromUI:best];
}

#pragma mark Spotify settings integration

// Mo trang cai dat Spitide dang modal toan man hinh voi thanh dieu huong rieng (nut quay lai + Xong)
+ (void)openSettings:(UIButton *)b {
    UIViewController *top = [self hostWindow].rootViewController;
    while (top.presentedViewController) top = top.presentedViewController;
    [SPDSettingsViewController presentFromViewController:top];
}

// Them 1 dong ten tweak y het cac dong khac (Tai khoan, Phat lai, ...) cuoi man hinh Cai dat cua Spotify.
+ (void)injectSettings:(UIViewController *)vc attempt:(int)k {
    if (![NSStringFromClass([vc class]) isEqualToString:kSettingsRoot] || !vc.isViewLoaded) return;
    UITableView *tv = SPDFindTable(vc.view);
    if (!tv || [tv viewWithTag:kRowTag]) return;
    UITableViewCell *cell = nil;
    UILabel *ref = nil;
    for (UITableViewCell *c in tv.visibleCells) { ref = SPDFirstLabel(c); if (ref) { cell = c; break; } }
    if (!ref && k < 8) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [self injectSettings:vc attempt:k + 1]; });
        return;
    }
    CGFloat W = tv.bounds.size.width;
    CGFloat rowH = cell ? cell.frame.size.height : 56;
    CGFloat inset = ref ? [ref convertRect:ref.bounds toView:cell].origin.x : 20;
    UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
    b.tag = kRowTag;
    b.frame = CGRectMake(0, 0, W, rowH);
    b.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    b.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeft;
    b.contentEdgeInsets = UIEdgeInsetsMake(0, inset, 0, 0);
    b.titleLabel.font = ref ? ref.font : [UIFont systemFontOfSize:17];
    [b setTitle:SPD_NAME forState:UIControlStateNormal];
    [b setTitleColor:(ref && ref.textColor) ? ref.textColor : [UIColor whiteColor] forState:UIControlStateNormal];
    [b addTarget:self action:@selector(openSettings:) forControlEvents:UIControlEventTouchUpInside];
    UIView *f = tv.tableFooterView;
    if (f && f.frame.size.height > 1) {
        UIView *box = [[UIView alloc] initWithFrame:CGRectMake(0, 0, W, rowH + f.frame.size.height)];
        box.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        f.frame = CGRectMake(0, rowH, W, f.frame.size.height);
        [box addSubview:b];
        [box addSubview:f];
        tv.tableFooterView = box;
    } else tv.tableFooterView = b;
}

#pragma mark Controller events

+ (void)controller:(UIViewController *)vc event:(int)e {
    NSString *n = NSStringFromClass([vc class]);
    if (e == 2) {
        NSString *l = n.lowercaseString;
        if ([l rangeOfString:@"play"].location != NSNotFound || [l rangeOfString:@"setting"].location != NSNotFound) SPDLogClass(n);
    }
    if ((e == 1 || e == 2) && [n isEqualToString:kSettingsRoot]) {
        [self injectSettings:vc attempt:0];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.8 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [self injectSettings:vc attempt:5]; });
    }

    if ([n isEqualToString:kCarouselClass]) {
        if (e == 0 || e == 2) { sCarousel = vc; [self scheduleHarvests]; }
        return;
    }
    if (![n isEqualToString:kContainerClass]) return;

    if (!sPlayers) sPlayers = [NSHashTable weakObjectsHashTable];
    switch (e) {
        case 1:
        case 2:
            [sPlayers addObject:vc];
            if ([SPDPrefs boolForKey:SPD_K_AUTO]) { sAuto = YES; [self showAnimated:NO]; }
            if (e == 2) {
                [self scheduleHarvests];
                if ([SPDPrefs boolForKey:SPD_K_DUMP] && !sDumped) {
                    sDumped = YES;
                    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                        [SPDDump dumpWithContainer:[self currentPlayer]];
                    });
                }
            }
            break;
        case 3:
            if (sAuto && sPanel.superview) [self hideAnimated:YES restore:NO];
            break;
        case 4:
            [sPlayers removeObject:vc];
            if (vc.isViewLoaded) vc.view.alpha = 1;
            if (sAuto && sPanel.superview && sPlayers.count == 0) [self hideAnimated:NO restore:NO];
            break;
        default: break;
    }
}
@end

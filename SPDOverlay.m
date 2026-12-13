#import "SPDOverlay.h"
#import "SPDBranding.h"
#import "SPDMedia.h"
#import "SPDLyrics.h"
#import "SPDPrefs.h"
#import "SPDDump.h"
#import "SPDSettings.h"
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>

static NSString *const kContainerClass = @"SPTNowPlayingContainerViewController";
static NSString *const kCarouselClass  = @"SPTNowPlayingCarouselAreaViewController";
static NSString *const kNavBarClass    = @"SPTNowPlayingNavigationBarViewController";
static NSString *const kSettingsRoot   = @"RootSettingsViewController";
static const NSInteger kRowTag = 0x5DEC;

static UIFont *SPDRowFont(void) { return [UIFont systemFontOfSize:MAX(16, round([SPDPrefs fontSize] * 0.7))]; }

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

static NSString *SPDFmt(NSTimeInterval t) {
    int s = (int)MAX(t, 0);
    return [NSString stringWithFormat:@"%d:%02d", s / 60, s % 60];
}

// 0 play, 1 pause, 2 prev, 3 next, 4 chevron-down
static UIImage *SPDIcon(int kind, CGFloat s) {
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(s, s), NO, 0);
    UIBezierPath *p = [UIBezierPath bezierPath];
    void (^tri)(CGFloat, CGFloat, CGFloat, CGFloat, CGFloat, CGFloat) = ^(CGFloat ax, CGFloat ay, CGFloat bx, CGFloat by, CGFloat cx, CGFloat cy) {
        [p moveToPoint:CGPointMake(s * ax, s * ay)];
        [p addLineToPoint:CGPointMake(s * bx, s * by)];
        [p addLineToPoint:CGPointMake(s * cx, s * cy)];
        [p closePath];
    };
    switch (kind) {
        case 0: tri(.30, .16, .30, .84, .84, .5); break;
        case 1:
            [p appendPath:[UIBezierPath bezierPathWithRect:CGRectMake(s * .24, s * .16, s * .17, s * .68)]];
            [p appendPath:[UIBezierPath bezierPathWithRect:CGRectMake(s * .59, s * .16, s * .17, s * .68)]];
            break;
        case 2:
            [p appendPath:[UIBezierPath bezierPathWithRect:CGRectMake(s * .15, s * .18, s * .1, s * .64)]];
            tri(.85, .18, .85, .82, .3, .5); break;
        case 4:
            [p moveToPoint:CGPointMake(s * .2, s * .35)];
            [p addLineToPoint:CGPointMake(s * .5, s * .65)];
            [p addLineToPoint:CGPointMake(s * .8, s * .35)];
            p.lineWidth = s * .09; p.lineCapStyle = kCGLineCapRound; p.lineJoinStyle = kCGLineJoinRound;
            break;
        default:
            [p appendPath:[UIBezierPath bezierPathWithRect:CGRectMake(s * .75, s * .18, s * .1, s * .64)]];
            tri(.15, .18, .15, .82, .7, .5); break;
    }
    if (kind == 4) { [[UIColor whiteColor] setStroke]; [p stroke]; }
    else { [[UIColor whiteColor] setFill]; [p fill]; }
    UIImage *i = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return [i imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
}

static UIImage *SPDThumb(CGFloat d) {
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(d, d), NO, 0);
    [[UIColor whiteColor] setFill];
    [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(0, 0, d, d)] fill];
    UIImage *i = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return i;
}

static UIImage *SPDRound(UIImage *img, CGFloat side, CGFloat r) {
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(side, side), NO, 0);
    [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(0, 0, side, side) cornerRadius:r] addClip];
    if (img) {
        CGSize z = img.size;
        CGFloat sc = MAX(side / z.width, side / z.height);
        CGFloat w = z.width * sc, h = z.height * sc;
        [img drawInRect:CGRectMake((side - w) / 2, (side - h) / 2, w, h)];
    } else {
        [[UIColor colorWithWhite:0.2 alpha:1] setFill];
        UIRectFill(CGRectMake(0, 0, side, side));
    }
    UIImage *o = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return o;
}

static NSInteger SPDIndex(NSArray *l, NSTimeInterval t) {
    NSInteger lo = 0, hi = (NSInteger)l.count - 1, r = -1;
    while (lo <= hi) {
        NSInteger mid = (lo + hi) / 2;
        if (((SPDLine *)l[mid]).time <= t) { r = mid; lo = mid + 1; } else hi = mid - 1;
    }
    return r;
}

// ---- Ambient: bang mau 3 mau tu anh bia ----
static void SPDHSV(double r, double g, double b, double *h, double *s, double *v) {
    double mx = MAX(r, MAX(g, b)), mn = MIN(r, MIN(g, b)), d = mx - mn;
    *v = mx; *s = mx > 0 ? d / mx : 0;
    double hh = 0;
    if (d > 0) {
        if (mx == r) hh = fmod((g - b) / d, 6);
        else if (mx == g) hh = (b - r) / d + 2;
        else hh = (r - g) / d + 4;
        hh /= 6; if (hh < 0) hh += 1;
    }
    *h = hh;
}

static UIColor *SPDShift(UIColor *c, CGFloat dh) {
    CGFloat h, s, b, a;
    if (![c getHue:&h saturation:&s brightness:&b alpha:&a]) return c;
    h += dh; if (h < 0) h += 1; if (h > 1) h -= 1;
    return [UIColor colorWithHue:h saturation:s brightness:b alpha:1];
}

static UIColor *SPDTone(UIColor *c, CGFloat bright, CGFloat satMul) {
    CGFloat h, s, b, a;
    if (![c getHue:&h saturation:&s brightness:&b alpha:&a]) return c;
    return [UIColor colorWithHue:h saturation:MIN(1, s * satMul) brightness:bright alpha:1];
}

static UIColor *SPDBinColor(const double *sr, const double *sg, const double *sb, const double *sw, int k) {
    return [UIColor colorWithRed:sr[k] / sw[k] green:sg[k] / sw[k] blue:sb[k] / sw[k] alpha:1];
}

static NSArray *SPDPalette(UIImage *img) {
    if (!img.CGImage) return nil;
    enum { N = 12 };
    uint8_t px[N * N * 4];
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGContextRef c = CGBitmapContextCreate(px, N, N, 8, N * 4, cs, kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big);
    CGColorSpaceRelease(cs);
    if (!c) return nil;
    CGContextDrawImage(c, CGRectMake(0, 0, N, N), img.CGImage);
    CGContextRelease(c);
    double sr[12] = {0}, sg[12] = {0}, sb[12] = {0}, sw[12] = {0};
    for (int i = 0; i < N * N; i++) {
        double R = px[i * 4] / 255.0, G = px[i * 4 + 1] / 255.0, B = px[i * 4 + 2] / 255.0, h, s, v;
        SPDHSV(R, G, B, &h, &s, &v);
        double w = 0.02 + s * v * (v > 0.12 ? 1 : 0.15);
        int bin = MIN(11, (int)(h * 12));
        sr[bin] += R * w; sg[bin] += G * w; sb[bin] += B * w; sw[bin] += w;
    }
    int b1 = 0;
    for (int i = 1; i < 12; i++) if (sw[i] > sw[b1]) b1 = i;
    if (sw[b1] <= 0) return nil;
    #define SPD_DIST(a, b) MIN(abs((a) - (b)), 12 - abs((a) - (b)))
    int b2 = -1, b3 = -1;
    for (int i = 0; i < 12; i++)
        if (SPD_DIST(i, b1) >= 2 && sw[i] > sw[b1] * 0.12 && (b2 < 0 || sw[i] > sw[b2])) b2 = i;
    for (int i = 0; i < 12; i++)
        if (i != b2 && SPD_DIST(i, b1) >= 2 && (b2 < 0 || SPD_DIST(i, b2) >= 2) && sw[i] > sw[b1] * 0.12 && (b3 < 0 || sw[i] > sw[b3])) b3 = i;
    UIColor *c1 = SPDBinColor(sr, sg, sb, sw, b1);
    UIColor *c2 = b2 >= 0 ? SPDBinColor(sr, sg, sb, sw, b2) : SPDShift(c1, 0.07);
    UIColor *c3 = b3 >= 0 ? SPDBinColor(sr, sg, sb, sw, b3) : SPDShift(c1, -0.07);
    return @[ c1, c2, c3 ];
}

static void SPDSetColors(CAGradientLayer *l, NSArray *nw) {
    NSArray *old = l.colors;
    l.colors = nw;
    CABasicAnimation *an = [CABasicAnimation animationWithKeyPath:@"colors"];
    an.fromValue = old; an.toValue = nw; an.duration = 0.9;
    [l addAnimation:an forKey:@"c"];
}

static NSArray *SPDBlobColors(UIColor *c, CGFloat alpha) {
    return @[ (id)[c colorWithAlphaComponent:alpha].CGColor, (id)[c colorWithAlphaComponent:0].CGColor ];
}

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

#pragma mark - Lyric cell

@interface SPDLyricCell : UITableViewCell
@property (nonatomic, strong) UILabel *lbl;
@end
@implementation SPDLyricCell
- (instancetype)initWithStyle:(UITableViewCellStyle)s reuseIdentifier:(NSString *)r {
    if ((self = [super initWithStyle:s reuseIdentifier:r])) {
        self.backgroundColor = [UIColor clearColor];
        self.selectionStyle = UITableViewCellSelectionStyleNone;
        _lbl = [UILabel new];
        _lbl.numberOfLines = 0;
        _lbl.backgroundColor = [UIColor clearColor];
        [self.contentView addSubview:_lbl];
    }
    return self;
}
- (void)layoutSubviews {
    [super layoutSubviews];
    _lbl.frame = CGRectInset(self.contentView.bounds, 8, 0);
}
@end

#pragma mark - Panel

@interface SPDPanel : UIView <UITableViewDataSource, UITableViewDelegate>
- (void)setActive:(BOOL)a;
@end

@interface SPDOverlay ()
+ (void)closeAndLeave;
@end

@implementation SPDPanel {
    CAGradientLayer *_bg;
    NSArray *_blobs;
    UIImageView *_art;
    UILabel *_title, *_artist, *_cur, *_tot, *_status, *_big, *_nextL;
    UIView *_bigBox;
    UISlider *_slider;
    UIButton *_play, *_prev, *_next, *_back, *_fwd, *_close, *_mode;
    UITableView *_table;
    NSArray *_lines;
    BOOL _synced, _dragging, _active, _dirty;
    NSInteger _idx;
    int _lastSec;
    NSTimer *_timer;
    NSString *_loadKey;
    UIImage *_shownArt, *_ambientSrc, *_icoPlay, *_icoPause;
    CGFloat _artSide, _hW, _lastW, _lastH;
    NSTimeInterval _curT;
    NSMutableDictionary *_heights;
    NSDate *_userUntil;
}

- (UILabel *)lab:(CGFloat)sz bold:(BOOL)b alpha:(CGFloat)a {
    UILabel *l = [UILabel new];
    l.font = b ? [UIFont boldSystemFontOfSize:sz] : [UIFont systemFontOfSize:sz];
    l.textColor = [UIColor colorWithWhite:1 alpha:a];
    l.backgroundColor = [UIColor clearColor];
    [self addSubview:l];
    return l;
}

- (UIButton *)btn:(UIImage *)img title:(NSString *)t sel:(SEL)s {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
    if (img) { [b setImage:img forState:UIControlStateNormal]; b.tintColor = [UIColor whiteColor]; }
    else {
        [b setTitle:t forState:UIControlStateNormal];
        b.titleLabel.font = [UIFont boldSystemFontOfSize:14];
        [b setTitleColor:[UIColor colorWithWhite:1 alpha:.8] forState:UIControlStateNormal];
    }
    [b addTarget:self action:s forControlEvents:UIControlEventTouchUpInside];
    [self addSubview:b];
    return b;
}

- (instancetype)initWithFrame:(CGRect)f {
    if (!(self = [super initWithFrame:f])) return nil;
    self.backgroundColor = [UIColor blackColor];
    self.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;

    _bg = [CAGradientLayer layer];
    _bg.colors = @[ (id)[UIColor colorWithRed:.14 green:.14 blue:.18 alpha:1].CGColor,
                    (id)[UIColor colorWithRed:.03 green:.03 blue:.04 alpha:1].CGColor ];
    [self.layer insertSublayer:_bg atIndex:0];
    NSMutableArray *bl = [NSMutableArray array];
    CALayer *prev = _bg;
    for (int i = 0; i < 3; i++) {
        CAGradientLayer *b = [CAGradientLayer layer];
        b.type = @"radial";
        b.startPoint = CGPointMake(.5, .5);
        b.endPoint = CGPointMake(1, 1);
        b.colors = SPDBlobColors([UIColor colorWithRed:.25 green:.3 blue:.55 alpha:1], .14);
        b.shouldRasterize = YES;
        b.rasterizationScale = [UIScreen mainScreen].scale;
        [self.layer insertSublayer:b above:prev];
        prev = b;
        [bl addObject:b];
    }
    _blobs = bl;

    _heights = [NSMutableDictionary new];
    _idx = -1; _lastSec = -1; _dirty = YES;
    _icoPlay = SPDIcon(0, 34); _icoPause = SPDIcon(1, 34);

    _art = [UIImageView new];
    _art.layer.shadowColor = [UIColor blackColor].CGColor;
    _art.layer.shadowOpacity = .45;
    _art.layer.shadowRadius = 22;
    _art.layer.shadowOffset = CGSizeMake(0, 12);
    [self addSubview:_art];
    _title = [self lab:24 bold:YES alpha:1];
    _artist = [self lab:17 bold:NO alpha:.7];
    _cur = [self lab:12 bold:NO alpha:.6];
    _tot = [self lab:12 bold:NO alpha:.6];
    _cur.font = [UIFont monospacedDigitSystemFontOfSize:12 weight:UIFontWeightRegular];
    _tot.font = _cur.font;
    _tot.textAlignment = NSTextAlignmentRight;
    _cur.text = @"0:00"; _tot.text = @"0:00";

    _slider = [UISlider new];
    _slider.minimumTrackTintColor = [UIColor colorWithWhite:1 alpha:.92];
    _slider.maximumTrackTintColor = [UIColor colorWithWhite:1 alpha:.25];
    [_slider setThumbImage:SPDThumb(12) forState:UIControlStateNormal];
    [_slider setThumbImage:SPDThumb(20) forState:UIControlStateHighlighted];
    [_slider addTarget:self action:@selector(sDown) forControlEvents:UIControlEventTouchDown];
    [_slider addTarget:self action:@selector(sChg) forControlEvents:UIControlEventValueChanged];
    [_slider addTarget:self action:@selector(sUp) forControlEvents:UIControlEventTouchUpInside | UIControlEventTouchUpOutside | UIControlEventTouchCancel];
    [self addSubview:_slider];

    _back = [self btn:nil title:@"-15s" sel:@selector(onBack)];
    _prev = [self btn:SPDIcon(2, 28) title:nil sel:@selector(onPrev)];
    _play = [self btn:_icoPlay title:nil sel:@selector(onPlay)];
    _play.tintColor = [UIColor blackColor];
    _play.backgroundColor = [UIColor whiteColor];
    _play.layer.cornerRadius = 32;
    _next = [self btn:SPDIcon(3, 28) title:nil sel:@selector(onNext)];
    _fwd  = [self btn:nil title:@"+15s" sel:@selector(onFwd)];
    _close = [self btn:SPDIcon(4, 30) title:nil sel:@selector(onClose)];
    _mode = [self btn:nil title:@"" sel:@selector(onMode)];
    _mode.contentHorizontalAlignment = UIControlContentHorizontalAlignmentRight;

    _table = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    _table.backgroundColor = [UIColor clearColor];
    _table.separatorStyle = UITableViewCellSeparatorStyleNone;
    _table.showsVerticalScrollIndicator = NO;
    _table.dataSource = self; _table.delegate = self;
    [self addSubview:_table];

    _bigBox = [UIView new];
    _bigBox.backgroundColor = [UIColor clearColor];
    _bigBox.hidden = YES;
    [self addSubview:_bigBox];
    _big = [UILabel new];
    _big.numberOfLines = 0;
    _big.textAlignment = NSTextAlignmentCenter;
    _big.font = [UIFont boldSystemFontOfSize:[SPDPrefs fontSize]];
    _big.textColor = [UIColor whiteColor];
    _big.backgroundColor = [UIColor clearColor];
    [_bigBox addSubview:_big];
    _nextL = [UILabel new];
    _nextL.numberOfLines = 0;
    _nextL.textAlignment = NSTextAlignmentCenter;
    _nextL.font = [UIFont systemFontOfSize:round([SPDPrefs fontSize] * 0.6)];
    _nextL.textColor = [UIColor colorWithWhite:1 alpha:.35];
    _nextL.backgroundColor = [UIColor clearColor];
    [_bigBox addSubview:_nextL];

    _status = [UILabel new];
    _status.textAlignment = NSTextAlignmentCenter;
    _status.numberOfLines = 0;
    _status.font = [UIFont systemFontOfSize:16];
    _status.textColor = [UIColor colorWithWhite:1 alpha:.5];
    _status.backgroundColor = [UIColor clearColor];
    _status.userInteractionEnabled = NO;
    [self addSubview:_status];

    NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
    [nc addObserver:self selector:@selector(onTrack) name:SPDTrackChangedNotification object:nil];
    [nc addObserver:self selector:@selector(onState) name:SPDStateChangedNotification object:nil];
    [nc addObserver:self selector:@selector(onPrefs) name:SPDPrefsChangedNotification object:nil];
    [nc addObserver:self selector:@selector(syncTimer) name:UIApplicationDidEnterBackgroundNotification object:nil];
    [nc addObserver:self selector:@selector(syncTimer) name:UIApplicationDidBecomeActiveNotification object:nil];
    return self;
}

// Bo cuc thich ung: man hinh rong (iPad) chia doi trai/phai; man hinh hep (iPhone) xep doc.
- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat W = self.bounds.size.width, H = self.bounds.size.height;
    BOOL compact = W < 600;
    CGFloat m = compact ? 20 : 24, top = compact ? 48 : 60;

    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    _bg.frame = self.bounds;
    CGFloat S = MAX(W, H) * 1.15;
    CGPoint ps[3] = { CGPointMake(W * .12, H * .12), CGPointMake(W * .92, H * .38), CGPointMake(W * .5, H * 1.0) };
    for (int i = 0; i < 3; i++) {
        CALayer *b = _blobs[i];
        b.bounds = CGRectMake(0, 0, S, S);
        b.position = ps[i];
    }
    [CATransaction commit];
    if (fabs(W - _lastW) > 1 || fabs(H - _lastH) > 1) { _lastW = W; _lastH = H; [self updateMotion]; }

    NSTextAlignment al = compact ? NSTextAlignmentCenter : NSTextAlignmentLeft;
    _title.textAlignment = al; _artist.textAlignment = al;

    CGFloat inner, side, y;
    CGRect tf = CGRectZero;
    if (!compact) {
        CGFloat leftW = MIN(380, floor(W * 0.42));
        inner = leftW - m * 2;
        CGFloat fixedH = 202, avail = H - top - m;
        side = MAX(60, MIN(inner, avail - fixedH));
        y = top + MAX(0, (avail - (side + fixedH)) / 2);
        tf = CGRectMake(leftW + 8, 0, W - leftW - 8 - m, H);
    } else {
        inner = W - 2 * m;
        side = MAX(60, MIN(MIN(inner, 300), (H - top) * 0.32));
        y = top;
    }
    _close.frame = CGRectMake(compact ? 4 : 10, compact ? 6 : 14, 44, 44);
    _art.frame = CGRectMake(m + (inner - side) / 2, y, side, side);
    _art.layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:_art.bounds cornerRadius:12].CGPath;
    y += side + (compact ? 12 : 14);
    CGFloat th = compact ? 28 : 30, ah = compact ? 20 : 22;
    _title.frame = CGRectMake(m, y, inner, th); y += th;
    _artist.frame = CGRectMake(m, y, inner, ah); y += ah + (compact ? 10 : 14);
    _slider.frame = CGRectMake(m, y, inner, 28); y += 28;
    _cur.frame = CGRectMake(m, y, inner / 2, 16);
    _tot.frame = CGRectMake(m + inner / 2, y, inner / 2, 16); y += 16 + (compact ? 2 : 6);
    CGFloat bw = inner / 5;
    _back.frame = CGRectMake(m, y + 12, bw, 48);
    _prev.frame = CGRectMake(m + bw, y + 12, bw, 48);
    _play.frame = CGRectMake(m + bw * 2 + (bw - 64) / 2, y + 4, 64, 64);
    _next.frame = CGRectMake(m + bw * 3, y + 12, bw, 48);
    _fwd.frame = CGRectMake(m + bw * 4, y + 12, bw, 48);
    if (compact) {
        CGFloat y0 = y + 72 + 4;
        tf = CGRectMake(m, y0, W - 2 * m, MAX(40, H - y0));
    }

    _table.frame = tf;
    _bigBox.frame = CGRectInset(tf, compact ? 8 : 24, compact ? 10 : 70);
    [self layoutBig];
    _status.frame = CGRectInset(tf, 20, 0);
    _mode.frame = compact ? CGRectMake(W - m - 120, H - 40, 120, 32) : CGRectMake(W - m - 120, H - 56, 120, 36);
    CGFloat ins = MAX(0, tf.size.height / 2 - 20);
    if (_table.contentInset.top != ins) _table.contentInset = UIEdgeInsetsMake(ins, 0, ins, 0);

    CGFloat tw = tf.size.width - 16;
    if (fabs(tw - _hW) > 1) { _hW = tw; [_heights removeAllObjects]; [_table reloadData]; }
    if (_active && fabs(side - _artSide) > 2) {
        _artSide = side; _shownArt = nil; _art.image = nil; [self refreshArt];
    }
}

#pragma mark State

- (void)setActive:(BOOL)a {
    _active = a;
    if (a) {
        [self layoutIfNeeded];
        if (_dirty) [self reload];
        [self applyMode];
        [self onState];
    }
    [self updateMotion];
    [self syncTimer];
}

// Nen chuyen dong nhe: 3 blob mau troi cham (chi chay khi panel dang hien)
- (void)updateMotion {
    BOOL on = _active && [SPDPrefs boolForKey:SPD_K_MOTION];
    CGFloat W = self.bounds.size.width, H = self.bounds.size.height;
    NSArray *dur = @[ @17, @23, @29 ];
    for (int i = 0; i < 3; i++) {
        CALayer *b = _blobs[i];
        [b removeAnimationForKey:@"mv"];
        if (!on) continue;
        CGPoint p = b.position;
        CGFloat dx = W * 0.10 * (i == 1 ? -1 : 1), dy = H * 0.08 * (i == 2 ? -1 : 1);
        CABasicAnimation *a = [CABasicAnimation animationWithKeyPath:@"position"];
        a.fromValue = [NSValue valueWithCGPoint:CGPointMake(p.x - dx, p.y - dy)];
        a.toValue = [NSValue valueWithCGPoint:CGPointMake(p.x + dx, p.y + dy)];
        a.duration = [dur[i] doubleValue];
        a.autoreverses = YES;
        a.repeatCount = HUGE_VALF;
        a.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut];
        [b addAnimation:a forKey:@"mv"];
    }
}

- (void)applyAmbient:(UIImage *)a force:(BOOL)force {
    if (!force && a == _ambientSrc) return;
    _ambientSrc = a;
    NSArray *pal = ([SPDPrefs boolForKey:SPD_K_AMBIENT] && a) ? SPDPalette(a) : nil;
    NSArray *topbot, *bc, *al;
    if (pal) {
        topbot = @[ (id)SPDTone(pal[0], .32, 1.0).CGColor, (id)SPDTone(pal[0], .06, .9).CGColor ];
        bc = @[ SPDTone(pal[0], .85, 1.1), SPDTone(pal[1], .80, 1.1), SPDTone(pal[2], .75, 1.1) ];
        al = @[ @.55, @.50, @.45 ];
    } else {
        topbot = @[ (id)[UIColor colorWithRed:.14 green:.14 blue:.18 alpha:1].CGColor,
                    (id)[UIColor colorWithRed:.03 green:.03 blue:.04 alpha:1].CGColor ];
        UIColor *d = [UIColor colorWithRed:.25 green:.3 blue:.55 alpha:1];
        bc = @[ d, d, d ];
        al = @[ @.14, @.14, @.14 ];
    }
    SPDSetColors(_bg, topbot);
    for (int i = 0; i < 3; i++) SPDSetColors(_blobs[i], SPDBlobColors(bc[i], [al[i] doubleValue]));
}

- (void)refreshArt {
    UIImage *a = [SPDMedia shared].artwork;
    if (a == _shownArt && _art.image) return;
    CGFloat side = _art.bounds.size.width;
    if (side <= 0) return;
    _shownArt = a;
    _art.image = SPDRound(a, side, 12);
    [self applyAmbient:a force:NO];
}

- (void)refreshMeta {
    SPDMedia *m = [SPDMedia shared];
    _title.text = m.title.length ? m.title : @"Spotify";
    _artist.text = m.artist;
    _tot.text = SPDFmt(m.duration);
    _slider.maximumValue = MAX(m.duration, 1);
}

- (void)onTrack {
    _dirty = YES;
    if (_active) [self reload];
}

- (void)onState {
    if (!_active) return;
    SPDMedia *m = [SPDMedia shared];
    [self refreshMeta];
    [self refreshArt];
    [_play setImage:(m.playing ? _icoPause : _icoPlay) forState:UIControlStateNormal];
    [self syncTimer];
    [self tick];
}

- (void)onPrefs {
    _big.font = [UIFont boldSystemFontOfSize:[SPDPrefs fontSize]];
    _nextL.font = [UIFont systemFontOfSize:round([SPDPrefs fontSize] * 0.6)];
    [_heights removeAllObjects];
    [self applyAmbient:[SPDMedia shared].artwork force:YES];
    [self updateMotion];
    [self applyMode];
    [self syncTimer];
}

- (void)syncTimer {
    BOOL want = _active && [SPDMedia shared].playing &&
                [UIApplication sharedApplication].applicationState == UIApplicationStateActive;
    NSTimeInterval iv = ([SPDPrefs mode] == SPDLyricModeWord) ? 0.1 : 0.3;
    if (_timer && (!want || fabs(_timer.timeInterval - iv) > 0.01)) { [_timer invalidate]; _timer = nil; }
    if (want && !_timer) {
        _timer = [NSTimer scheduledTimerWithTimeInterval:iv target:self selector:@selector(tick) userInfo:nil repeats:YES];
        _timer.tolerance = iv / 3;
    }
}

#pragma mark Lyrics modes

- (SPDLyricMode)effMode { return _synced ? [SPDPrefs mode] : SPDLyricModeList; }

- (NSInteger)rowCount {
    if (!_lines.count) return 0;
    SPDLyricMode m = [self effMode];
    if (m == SPDLyricModeStream || m == SPDLyricModeWord) return MAX(0, _idx + 1);
    return _lines.count;
}

- (void)applyMode {
    BOOL has = _lines.count > 0;
    SPDLyricMode m = [self effMode];
    _table.hidden = !has || m == SPDLyricModeSingle;
    _bigBox.hidden = !(has && m == SPDLyricModeSingle);
    _mode.hidden = !(has && _synced);
    NSString *t = @[ @"Từng câu", @"Tích lũy", @"Danh sách", @"Từng chữ" ][[SPDPrefs mode]];
    [_mode setTitle:t forState:UIControlStateNormal];
    [_table reloadData];
    if (m == SPDLyricModeSingle) [self updateBig:NO];
    else if (has && _idx >= 0 && [self rowCount] > 0)
        [_table scrollToRowAtIndexPath:[NSIndexPath indexPathForRow:MIN(_idx, [self rowCount] - 1) inSection:0]
                      atScrollPosition:UITableViewScrollPositionMiddle animated:NO];
}

- (void)layoutBig {
    CGFloat w = _bigBox.bounds.size.width, H = _bigBox.bounds.size.height;
    if (w < 10) return;
    CGSize s1 = _big.text.length ? [_big sizeThatFits:CGSizeMake(w, CGFLOAT_MAX)] : CGSizeZero;
    CGSize s2 = _nextL.text.length ? [_nextL sizeThatFits:CGSizeMake(w, CGFLOAT_MAX)] : CGSizeZero;
    CGFloat total = s1.height + (s2.height > 0 ? 28 + s2.height : 0);
    CGFloat y = MAX(0, (H - total) / 2);
    _big.frame = CGRectMake(0, y, w, s1.height);
    _nextL.frame = CGRectMake(0, y + s1.height + 28, w, s2.height);
}

- (void)updateBig:(BOOL)anim {
    NSInteger ni = _idx + 1;
    NSString *t = (_idx >= 0 && _idx < (NSInteger)_lines.count) ? ((SPDLine *)_lines[_idx]).text : @"\u266A";
    NSString *nx = (ni >= 0 && ni < (NSInteger)_lines.count) ? ((SPDLine *)_lines[ni]).text : @"";
    if ([_big.text isEqualToString:t] && [_nextL.text isEqualToString:nx]) return;
    void (^set)(void) = ^{ self->_big.text = t; self->_nextL.text = nx; [self layoutBig]; };
    if (anim && !_bigBox.hidden)
        [UIView transitionWithView:_bigBox duration:.4 options:UIViewAnimationOptionTransitionCrossDissolve animations:set completion:nil];
    else set();
}

// Che do "Tung chu": chu hien dan theo nhip hat trong dong hien tai, dong da hat giu nguyen
- (NSAttributedString *)wordAttr:(NSInteger)row t:(NSTimeInterval)tt {
    NSString *s = ((SPDLine *)_lines[row]).text;
    NSTimeInterval st = ((SPDLine *)_lines[row]).time;
    NSTimeInterval en = (row + 1 < (NSInteger)_lines.count) ? ((SPDLine *)_lines[row + 1]).time : st + 4;
    NSTimeInterval span = MAX(0.4, en - st);
    CGFloat frac = MIN(1, MAX(0, (tt - st) / (span * 0.85)));
    NSMutableAttributedString *as = [[NSMutableAttributedString alloc] initWithString:s
        attributes:@{ NSFontAttributeName: SPDRowFont(), NSForegroundColorAttributeName: [UIColor clearColor] }];
    NSMutableArray *rs = [NSMutableArray array];
    [s enumerateSubstringsInRange:NSMakeRange(0, s.length)
                          options:NSStringEnumerationByWords | NSStringEnumerationSubstringNotRequired
                       usingBlock:^(NSString *w, NSRange r, NSRange er, BOOL *stop) { [rs addObject:[NSValue valueWithRange:r]]; }];
    if (!rs.count) [rs addObject:[NSValue valueWithRange:NSMakeRange(0, s.length)]];
    double total = 0;
    for (NSValue *v in rs) total += [v rangeValue].length + 1;
    double p = frac * total, cum = 0;
    NSUInteger pos = 0;
    for (NSValue *v in rs) {
        NSRange r = [v rangeValue];
        double w = r.length + 1;
        NSRange reg = NSMakeRange(pos, NSMaxRange(r) - pos);
        if (cum + w <= p) {
            [as addAttribute:NSForegroundColorAttributeName value:[UIColor whiteColor] range:reg];
            pos = NSMaxRange(r);
        } else {
            if (cum < p) [as addAttribute:NSForegroundColorAttributeName value:[UIColor colorWithWhite:1 alpha:(p - cum) / w] range:reg];
            break;
        }
        cum += w;
    }
    if (frac >= 1) [as addAttribute:NSForegroundColorAttributeName value:[UIColor whiteColor] range:NSMakeRange(0, s.length)];
    return as;
}

- (void)styleCell:(SPDLyricCell *)c row:(NSInteger)r {
    c.lbl.font = SPDRowFont();
    if (_synced && [self effMode] == SPDLyricModeWord && r == _idx) {
        c.lbl.attributedText = [self wordAttr:r t:_curT];
    } else {
        c.lbl.attributedText = nil;
        c.lbl.text = ((SPDLine *)_lines[r]).text;
        c.lbl.textColor = [self colorForRow:r];
    }
}

- (void)onMode { [SPDPrefs setInt:([SPDPrefs mode] + 1) % 4 forKey:SPD_K_MODE]; }
- (void)onClose { [SPDOverlay closeAndLeave]; }

- (void)reload {
    _dirty = NO;
    SPDMedia *m = [SPDMedia shared];
    _lines = nil; _synced = NO; _idx = -1; _lastSec = -1;
    _big.text = nil; _nextL.text = nil;
    [_heights removeAllObjects];
    [self applyMode];
    [self refreshMeta];
    _shownArt = nil; _art.image = nil; [self refreshArt];
    _status.hidden = NO;
    if (!m.title.length) { _status.text = @"Chưa có bài hát đang phát"; return; }
    _status.text = @"Đang tải lời bài hát…";
    NSString *key = [NSString stringWithFormat:@"%@|%@", m.artist, m.title];
    _loadKey = key;
    __weak SPDPanel *w = self;
    [[SPDLyrics shared] fetchTitle:m.title artist:m.artist album:m.album duration:m.duration
                        completion:^(NSArray *l, BOOL sy) {
        SPDPanel *s = w;
        if (!s || ![s->_loadKey isEqualToString:key]) return;
        s->_lines = l; s->_synced = sy; s->_idx = -1;
        [s->_heights removeAllObjects];
        s->_status.hidden = l.count > 0;
        if (!l.count) s->_status.text = @"Không tìm thấy lời bài hát";
        [s applyMode];
        [s->_table setContentOffset:CGPointMake(0, -s->_table.contentInset.top) animated:NO];
        [s tick];
    }];
}

- (UIColor *)colorForRow:(NSInteger)r {
    SPDLyricMode m = [self effMode];
    if (!_synced) return [UIColor colorWithWhite:1 alpha:.85];
    if (m == SPDLyricModeStream || m == SPDLyricModeWord) return r == _idx ? [UIColor whiteColor] : [UIColor colorWithWhite:1 alpha:.8];
    return r == _idx ? [UIColor whiteColor] : [UIColor colorWithWhite:1 alpha:.4];
}

- (void)tick {
    SPDMedia *m = [SPDMedia shared];
    NSTimeInterval t = _dragging ? _slider.value : [m elapsed];
    if (!_dragging) _slider.value = t;
    int s = (int)t;
    if (s != _lastSec) { _lastSec = s; _cur.text = SPDFmt(t); }
    if (_synced && _lines.count) {
        NSTimeInterval tt = t + 0.2 + [SPDPrefs offsetMs] / 1000.0;
        _curT = tt;
        NSInteger i = SPDIndex(_lines, tt);
        SPDLyricMode mode = [self effMode];
        if (i != _idx) {
            NSInteger old = _idx;
            _idx = i;
            if (mode == SPDLyricModeSingle) { if (!_bigBox.hidden) [self updateBig:YES]; }
            else if (!_table.hidden) {
                if (mode == SPDLyricModeStream || mode == SPDLyricModeWord) {
                    if (i == old + 1 && i >= 0 && [_table numberOfRowsInSection:0] == i)
                        [_table insertRowsAtIndexPaths:@[ [NSIndexPath indexPathForRow:i inSection:0] ] withRowAnimation:UITableViewRowAnimationFade];
                    else [_table reloadData];
                }
                for (NSIndexPath *ip in [_table indexPathsForVisibleRows])
                    [self styleCell:(SPDLyricCell *)[_table cellForRowAtIndexPath:ip] row:ip.row];
                NSInteger rc = [self rowCount];
                if (i >= 0 && rc > 0 && [_userUntil timeIntervalSinceNow] <= 0)
                    [_table scrollToRowAtIndexPath:[NSIndexPath indexPathForRow:MIN(i, rc - 1) inSection:0]
                                  atScrollPosition:UITableViewScrollPositionMiddle animated:YES];
            }
        }
        if (mode == SPDLyricModeWord && _idx >= 0 && !_table.hidden) {
            SPDLyricCell *c = (SPDLyricCell *)[_table cellForRowAtIndexPath:[NSIndexPath indexPathForRow:_idx inSection:0]];
            if (c) c.lbl.attributedText = [self wordAttr:_idx t:tt];
        }
    }
}

#pragma mark Actions

- (void)onPlay { [[SPDMedia shared] togglePlayPause]; }
- (void)onPrev { [[SPDMedia shared] previous]; }
- (void)onNext { [[SPDMedia shared] next]; }
- (void)onBack { SPDMedia *m = [SPDMedia shared]; [m seekTo:[m elapsed] - 15]; }
- (void)onFwd { SPDMedia *m = [SPDMedia shared]; [m seekTo:[m elapsed] + 15]; }
- (void)sDown { _dragging = YES; }
- (void)sChg { _lastSec = -1; _cur.text = SPDFmt(_slider.value); }
- (void)sUp { _dragging = NO; [[SPDMedia shared] seekTo:_slider.value]; }

#pragma mark Table

- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s { return [self rowCount]; }

- (CGFloat)tableView:(UITableView *)t heightForRowAtIndexPath:(NSIndexPath *)ip {
    NSNumber *n = _heights[@(ip.row)];
    if (!n) {
        NSString *txt = ((SPDLine *)_lines[ip.row]).text;
        CGRect r = [txt boundingRectWithSize:CGSizeMake(MAX(_hW, 50), CGFLOAT_MAX)
                                     options:NSStringDrawingUsesLineFragmentOrigin
                                  attributes:@{ NSFontAttributeName: SPDRowFont() } context:nil];
        n = @(ceil(r.size.height) + 16);
        _heights[@(ip.row)] = n;
    }
    return n.floatValue;
}

- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)ip {
    SPDLyricCell *c = [t dequeueReusableCellWithIdentifier:@"l"];
    if (!c) c = [[SPDLyricCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"l"];
    [self styleCell:c row:ip.row];
    return c;
}

- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)ip {
    if (_synced) [[SPDMedia shared] seekTo:((SPDLine *)_lines[ip.row]).time];
}

- (void)scrollViewWillBeginDragging:(UIScrollView *)s { _userUntil = [NSDate dateWithTimeIntervalSinceNow:1e6]; }
- (void)scrollViewDidEndDragging:(UIScrollView *)s willDecelerate:(BOOL)d {
    if (!d) _userUntil = [NSDate dateWithTimeIntervalSinceNow:3];
}
- (void)scrollViewDidEndDecelerating:(UIScrollView *)s { _userUntil = [NSDate dateWithTimeIntervalSinceNow:3]; }
@end

#pragma mark - Manager

static SPDPanel *sPanel;
static UIButton *sHandle;
static NSHashTable *sPlayers;                 // container VC dang hien
static __weak UIViewController *sCarousel;    // carousel anh bia cua Spotify
static BOOL sAuto, sDumped;
static NSMapTable *sSeen;                     // anh -> cac bai da thay (phat hien placeholder)
static NSHashTable *sBlack;                   // anh placeholder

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
    }];
    [nc addObserverForName:SPDTrackChangedNotification object:nil queue:mq usingBlock:^(NSNotification *n) { [self scheduleHarvests]; }];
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

+ (void)ensure {
    UIWindow *w = [self hostWindow];
    if (!w) return;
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
    if (!sPanel.superview) return;
    void (^done)(void) = ^{ [sPanel removeFromSuperview]; [sPanel setActive:NO]; };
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

// Them 1 dong ten tweak y het cac dong khac (Tai khoan, Phat lai, ...) cuoi man hinh Cai dat cua Spotify.
+ (void)openSettings:(UIButton *)b {
    UIResponder *r = b;
    while (r && ![r isKindOfClass:[UIViewController class]]) r = [r nextResponder];
    UIViewController *vc = (UIViewController *)r;
    SPDSettingsViewController *s = [SPDSettingsViewController new];
    if (vc.navigationController) [vc.navigationController pushViewController:s animated:YES];
    else if (vc) [vc presentViewController:s animated:YES completion:nil];
}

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
        if ([n isEqualToString:kSettingsRoot]) [self injectSettings:vc attempt:0];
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

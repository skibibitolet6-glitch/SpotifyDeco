#import "SPDPanel.h"
#import "SPDMedia.h"
#import "SPDLyrics.h"
#import "SPDPrefs.h"
#import "SPDTools.h"
#import "SPDTheme.h"
#import "SPDBackground.h"
#import "SPDOverlay.h"
#import <QuartzCore/QuartzCore.h>

#define SPD_GREEN [UIColor colorWithRed:0.12 green:0.73 blue:0.33 alpha:1]

// Khai bao them (cai dat trong SPDOverlay.m): nen tuy chinh nam duoi toan bo app
@interface SPDOverlay (SPDBG)
+ (BOOL)bgEnabled;
@end

// Desktop: chu dam, to; Classic: chu thuong nho hon. Phong theo cai dat (cache, lam moi khi doi cai dat)
static UIFont *sRowFont;
static void SPDRefreshRowFont(void) {
    CGFloat s = [SPDPrefs fontSize];
    if ([SPDPrefs uiStyle] == 1) sRowFont = [SPDPrefs fontForKey:SPD_K_FLYR size:MAX(18, round(s * 0.9)) bold:YES];
    else sRowFont = [SPDPrefs fontForKey:SPD_K_FLYR size:MAX(16, round(s * 0.7)) bold:NO];
}
static UIFont *SPDRowFont(void) {
    if (!sRowFont) SPDRefreshRowFont();
    return sRowFont;
}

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

static UIImage *SPDThumb(CGFloat d, UIColor *c) {
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(d, d), NO, 0);
    [c setFill];
    [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(0, 0, d, d)] fill];
    UIImage *i = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return i;
}

// Mau chu/icon tuong phan voi nen `c`
static UIColor *SPDContrast(UIColor *c) {
    CGFloat r = 1, g = 1, b = 1, a = 1;
    [c getRed:&r green:&g blue:&b alpha:&a];
    return (0.299 * r + 0.587 * g + 0.114 * b) > 0.6 ? [UIColor blackColor] : [UIColor whiteColor];
}

// Anh bia bo goc (hoac tron + vien mau tuy chon)
static UIImage *SPDRound(UIImage *img, CGFloat side, CGFloat r, BOOL ring, UIColor *ringColor) {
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
        [[UIColor colorWithWhite:0.2 alpha:1] setFill];
        UIRectFill(CGRectMake(0, 0, side, side));
    }
    CGContextRestoreGState(cg);
    if (ring) {
        UIBezierPath *p = [UIBezierPath bezierPathWithRoundedRect:CGRectInset(CGRectMake(0, 0, side, side), 2, 2) cornerRadius:MAX(0, r - 2)];
        p.lineWidth = 4;
        [(ringColor ?: [UIColor colorWithWhite:1 alpha:.9]) setStroke];
        [p stroke];
    }
    UIImage *o = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return o;
}

// Anh bia thu nho ve 48x48: phong to ra se mo nhu "Full App Display"
static UIImage *SPDBlurSmall(UIImage *a) {
    if (!a) return nil;
    CGFloat s = 48;
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(s, s), YES, 1);
    CGContextSetInterpolationQuality(UIGraphicsGetCurrentContext(), kCGInterpolationHigh);
    [a drawInRect:CGRectMake(0, 0, s, s)];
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

@implementation SPDPanel {
    CAGradientLayer *_bg;
    CALayer *_artBg, *_artDim;
    NSArray *_blobs;
    UIImageView *_art;
    UILabel *_title, *_artist, *_cur, *_tot, *_status, *_big, *_nextL, *_toast;
    UIView *_bigBox, *_mkA, *_mkB;
    UISlider *_slider;
    UIButton *_play, *_prev, *_next, *_back, *_fwd, *_close, *_mode, *_tTrash, *_tMark, *_tA, *_tB;
    UITableView *_table;
    NSArray *_lines;
    BOOL _synced, _dragging, _active, _dirty, _desktop, _dsk;
    NSInteger _idx;
    int _lastSec;
    NSTimer *_timer;
    NSString *_loadKey;
    UIImage *_shownArt, *_ambientSrc, *_blurSrc, *_icoPlay, *_icoPause;
    UIColor *_accent, *_cText, *_cBtn, *_cSlider, *_cHi, *_cLyr, *_cRing;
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

- (UIButton *)toolBtn:(NSString *)t sel:(SEL)s {
    UIButton *b = [self btn:nil title:t sel:s];
    b.titleLabel.font = [UIFont boldSystemFontOfSize:13];
    b.layer.cornerRadius = 8;
    b.layer.borderWidth = 1;
    b.layer.borderColor = [UIColor colorWithWhite:1 alpha:.3].CGColor;
    return b;
}

- (instancetype)initWithFrame:(CGRect)f {
    if (!(self = [super initWithFrame:f])) return nil;
    self.backgroundColor = [UIColor blackColor];
    self.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _accent = SPD_GREEN;

    _bg = [CAGradientLayer layer];
    _bg.colors = @[ (id)[UIColor colorWithRed:.14 green:.14 blue:.18 alpha:1].CGColor,
                    (id)[UIColor colorWithRed:.03 green:.03 blue:.04 alpha:1].CGColor ];
    [self.layer insertSublayer:_bg atIndex:0];
    // Desktop: nen mo theo anh bia (kieu Full App Display) + lop lam toi
    _artBg = [CALayer layer];
    _artBg.contentsGravity = kCAGravityResizeAspectFill;
    _artBg.masksToBounds = YES;
    _artBg.hidden = YES;
    [self.layer insertSublayer:_artBg above:_bg];
    _artDim = [CALayer layer];
    _artDim.backgroundColor = [UIColor colorWithWhite:0 alpha:.45].CGColor;
    _artDim.hidden = YES;
    [self.layer insertSublayer:_artDim above:_artBg];

    NSMutableArray *bl = [NSMutableArray array];
    CALayer *prev = _artDim;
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
    // Nen tuy chinh (anh/video) do SPDOverlay dat duoi toan bo window; khi bat, panel trong suot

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
    _title.adjustsFontSizeToFitWidth = YES;
    _title.minimumScaleFactor = 0.6;
    _artist = [self lab:17 bold:NO alpha:.7];
    _cur = [self lab:12 bold:NO alpha:.6];
    _tot = [self lab:12 bold:NO alpha:.6];
    _cur.font = [UIFont monospacedDigitSystemFontOfSize:12 weight:UIFontWeightRegular];
    _tot.font = _cur.font;
    _tot.textAlignment = NSTextAlignmentRight;
    _cur.text = @"0:00"; _tot.text = @"0:00";

    _slider = [UISlider new];
    [_slider addTarget:self action:@selector(sDown) forControlEvents:UIControlEventTouchDown];
    [_slider addTarget:self action:@selector(sChg) forControlEvents:UIControlEventValueChanged];
    [_slider addTarget:self action:@selector(sUp) forControlEvents:UIControlEventTouchUpInside | UIControlEventTouchUpOutside | UIControlEventTouchCancel];
    [self addSubview:_slider];
    _mkA = [UIView new]; _mkB = [UIView new];
    _mkA.hidden = _mkB.hidden = YES;
    _mkA.userInteractionEnabled = _mkB.userInteractionEnabled = NO;
    [self addSubview:_mkA]; [self addSubview:_mkB];

    _back = [self btn:nil title:@"-15s" sel:@selector(onBack)];
    _prev = [self btn:SPDIcon(2, 28) title:nil sel:@selector(onPrev)];
    _play = [self btn:_icoPlay title:nil sel:@selector(onPlay)];
    _next = [self btn:SPDIcon(3, 28) title:nil sel:@selector(onNext)];
    _fwd  = [self btn:nil title:@"+15s" sel:@selector(onFwd)];
    _close = [self btn:SPDIcon(4, 30) title:nil sel:@selector(onClose)];
    _mode = [self btn:nil title:@"" sel:@selector(onMode)];
    _mode.contentHorizontalAlignment = UIControlContentHorizontalAlignmentRight;

    // Cong cu: Rac (giu lau = chan nghe si) + Luu luon hien; Loop A-B chi hien khi bat trong Cai dat
    _tTrash = [self toolBtn:@"Rác" sel:@selector(onTrash)];
    [_tTrash addGestureRecognizer:[[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(onTrashArtist:)]];
    _tMark = [self toolBtn:@"Lưu" sel:@selector(onMark)];
    _tA = [self toolBtn:@"A" sel:@selector(onA)];
    _tB = [self toolBtn:@"B" sel:@selector(onB)];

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
    _big.font = [SPDPrefs fontForKey:SPD_K_FLYR size:[SPDPrefs fontSize] bold:YES];
    _big.backgroundColor = [UIColor clearColor];
    [_bigBox addSubview:_big];
    _nextL = [UILabel new];
    _nextL.numberOfLines = 0;
    _nextL.textAlignment = NSTextAlignmentCenter;
    _nextL.font = [SPDPrefs fontForKey:SPD_K_FLYR size:round([SPDPrefs fontSize] * 0.6) bold:NO];
    _nextL.backgroundColor = [UIColor clearColor];
    [_bigBox addSubview:_nextL];

    _status = [UILabel new];
    _status.textAlignment = NSTextAlignmentCenter;
    _status.numberOfLines = 0;
    _status.font = [UIFont systemFontOfSize:16];
    _status.backgroundColor = [UIColor clearColor];
    _status.userInteractionEnabled = NO;
    [self addSubview:_status];

    _toast = [UILabel new];
    _toast.font = [UIFont boldSystemFontOfSize:13];
    _toast.textColor = [UIColor whiteColor];
    _toast.textAlignment = NSTextAlignmentCenter;
    _toast.backgroundColor = [UIColor colorWithWhite:0 alpha:.72];
    _toast.layer.cornerRadius = 15;
    _toast.clipsToBounds = YES;
    _toast.alpha = 0;
    [self addSubview:_toast];

    _desktop = ([SPDPrefs uiStyle] == 1);
    [self applyStyle];

    NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
    [nc addObserver:self selector:@selector(onTrack) name:SPDTrackChangedNotification object:nil];
    [nc addObserver:self selector:@selector(onState) name:SPDStateChangedNotification object:nil];
    [nc addObserver:self selector:@selector(onPrefs) name:SPDPrefsChangedNotification object:nil];
    [nc addObserver:self selector:@selector(onBgChanged) name:@"SPDBackgroundChanged" object:nil];
    [nc addObserver:self selector:@selector(updateMarkers) name:SPDToolsChangedNotification object:nil];
    [nc addObserver:self selector:@selector(syncTimer) name:UIApplicationDidEnterBackgroundNotification object:nil];
    [nc addObserver:self selector:@selector(syncTimer) name:UIApplicationDidBecomeActiveNotification object:nil];
    return self;
}

#pragma mark Style & colours (dung chung cho Classic va Desktop)

// Phong chu + hinh dang nut theo giao dien (Desktop tren man hinh rong) va cai dat phong
- (void)applyStyle {
    BOOL d = _dsk;
    SPDRefreshRowFont();
    CGFloat ts = [SPDPrefs intForKey:SPD_K_TSIZE], as = [SPDPrefs intForKey:SPD_K_ASIZE];
    _title.font = [SPDPrefs fontForKey:SPD_K_FTITLE size:ts > 0 ? ts : (d ? 34 : 24) bold:YES];
    _artist.font = [SPDPrefs fontForKey:SPD_K_FARTIST size:as > 0 ? as : (d ? 24 : 17) bold:NO];
    BOOL customSmall = [SPDPrefs stringForKey:SPD_K_FSMALL].length > 0;
    _cur.font = customSmall ? [SPDPrefs fontForKey:SPD_K_FSMALL size:12 bold:NO] : [UIFont monospacedDigitSystemFontOfSize:12 weight:UIFontWeightRegular];
    _tot.font = _cur.font;
    _status.font = [SPDPrefs fontForKey:SPD_K_FSMALL size:16 bold:NO];
    for (UIButton *b in @[ _back, _fwd, _mode ]) b.titleLabel.font = [SPDPrefs fontForKey:SPD_K_FSMALL size:14 bold:YES];
    for (UIButton *b in @[ _tTrash, _tMark, _tA, _tB ]) b.titleLabel.font = [SPDPrefs fontForKey:SPD_K_FSMALL size:13 bold:YES];
    _back.hidden = _fwd.hidden = d;
    _play.layer.cornerRadius = d ? 0 : 32;
    [self applyColors];
}

- (void)applyColors {
    UIColor *w = [UIColor whiteColor];
    _cText = [SPDPrefs colorForKey:SPD_K_CTEXT fallback:w];
    _cBtn = [SPDPrefs colorForKey:SPD_K_CBTN fallback:w];
    _cSlider = [SPDPrefs colorForKey:SPD_K_CSLIDER fallback:w];
    _cHi = [SPDPrefs colorForKey:SPD_K_CHI fallback:w];
    _cLyr = [SPDPrefs colorForKey:SPD_K_CLYR fallback:_cText];
    _cRing = [SPDPrefs colorForKey:SPD_K_CRING fallback:[UIColor colorWithWhite:1 alpha:.9]];
    UIColor *cArtist = [SPDPrefs colorForKey:SPD_K_CARTIST fallback:nil];
    UIColor *cTime = [SPDPrefs colorForKey:SPD_K_CTIME fallback:nil];

    _title.textColor = _cText;
    _artist.textColor = cArtist ?: [_cText colorWithAlphaComponent:.7];
    _cur.textColor = _tot.textColor = cTime ?: [_cText colorWithAlphaComponent:.6];
    _status.textColor = [(cTime ?: _cText) colorWithAlphaComponent:.6];
    _nextL.textColor = [_cLyr colorWithAlphaComponent:.35];
    _big.textColor = _cHi;

    UIColor *bt = [_cBtn colorWithAlphaComponent:.85];
    for (UIButton *b in @[ _back, _fwd, _mode, _tTrash, _tMark ]) [b setTitleColor:bt forState:UIControlStateNormal];
    for (UIButton *b in @[ _tTrash, _tMark ]) b.layer.borderColor = [_cBtn colorWithAlphaComponent:.35].CGColor;
    _prev.tintColor = _next.tintColor = _close.tintColor = _cBtn;
    if (_dsk) { _play.tintColor = _cBtn; _play.backgroundColor = [UIColor clearColor]; }
    else { _play.tintColor = SPDContrast(_cBtn); _play.backgroundColor = _cBtn; }

    _slider.minimumTrackTintColor = _cSlider;
    _slider.maximumTrackTintColor = [_cSlider colorWithAlphaComponent:.25];
    [_slider setThumbImage:SPDThumb(12, _cSlider) forState:UIControlStateNormal];
    [_slider setThumbImage:SPDThumb(20, _cSlider) forState:UIControlStateHighlighted];
    [self updateMarkers];
}

// Nen: nen tuy chinh (duoi toan bo window) > nen mo theo anh bia (Desktop, khi bang mau = Tu dong) > mau/bang mau + dom sang
- (void)updateBackdrop {
    BOOL media = [SPDOverlay bgEnabled];
    BOOL scheme = [SPDTheme schemeForIndex:[SPDPrefs intForKey:SPD_K_SCHEME]] != nil;
    BOOL art = _desktop && [SPDPrefs boolForKey:SPD_K_ARTBG] && !media && !scheme && _artBg.contents != nil;
    _artBg.hidden = _artDim.hidden = !art;
    _bg.hidden = media;
    for (CALayer *b in _blobs) b.hidden = media || art;
    self.backgroundColor = media ? [UIColor clearColor] : [UIColor blackColor];
}

- (void)onBgChanged {
    [self updateBackdrop];
    [self updateMotion];
    [self setNeedsLayout];
}

- (void)updateSpin {
    BOOL want = _active && [SPDPrefs boolForKey:SPD_K_ROUND] && [SPDPrefs boolForKey:SPD_K_SPIN];
    CALayer *l = _art.layer;
    if (!want) {
        [l removeAnimationForKey:@"spin"];
        l.speed = 1; l.timeOffset = 0; l.beginTime = 0;
        return;
    }
    if (![l animationForKey:@"spin"]) {
        l.speed = 1; l.timeOffset = 0; l.beginTime = 0;
        CABasicAnimation *a = [CABasicAnimation animationWithKeyPath:@"transform.rotation.z"];
        a.fromValue = @0; a.toValue = @(M_PI * 2);
        a.duration = 16; a.repeatCount = HUGE_VALF;
        a.removedOnCompletion = NO;
        [l addAnimation:a forKey:@"spin"];
    }
    BOOL playing = [SPDMedia shared].playing;
    if (!playing && l.speed != 0) {
        CFTimeInterval t = [l convertTime:CACurrentMediaTime() fromLayer:nil];
        l.speed = 0; l.timeOffset = t;
    } else if (playing && l.speed == 0) {
        CFTimeInterval p = l.timeOffset;
        l.speed = 1; l.timeOffset = 0; l.beginTime = 0;
        CFTimeInterval since = [l convertTime:CACurrentMediaTime() fromLayer:nil] - p;
        l.beginTime = since;
    }
}

// Bo cuc thich ung: man hinh rong (iPad) chia doi trai/phai; man hinh hep (iPhone) xep doc.
- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat W = self.bounds.size.width, H = self.bounds.size.height;
    BOOL compact = W < 600;
    _desktop = ([SPDPrefs uiStyle] == 1);
    BOOL dsk = _desktop && !compact;
    if (dsk != _dsk) { _dsk = dsk; [self applyStyle]; }
    CGFloat m = compact ? 20 : 24, top = compact ? 48 : 60;

    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    _bg.frame = self.bounds;
    _artBg.frame = self.bounds;
    _artDim.frame = self.bounds;
    CGFloat S = MAX(W, H) * 1.15;
    CGPoint ps[3] = { CGPointMake(W * .12, H * .12), CGPointMake(W * .92, H * .38), CGPointMake(W * .5, H * 1.0) };
    for (int i = 0; i < 3; i++) {
        CALayer *b = _blobs[i];
        b.bounds = CGRectMake(0, 0, S, S);
        b.position = ps[i];
    }
    [CATransaction commit];
    if (fabs(W - _lastW) > 1 || fabs(H - _lastH) > 1) { _lastW = W; _lastH = H; [self updateMotion]; }

    NSTextAlignment al = compact ? NSTextAlignmentCenter : (dsk ? NSTextAlignmentCenter : NSTextAlignmentLeft);
    _title.textAlignment = al; _artist.textAlignment = al;

    CGFloat gap1 = dsk ? 20 : (compact ? 12 : 14), th = dsk ? 44 : (compact ? 28 : 30), ah = dsk ? 32 : (compact ? 20 : 22);
    CGFloat tsz = [SPDPrefs intForKey:SPD_K_TSIZE], asz = [SPDPrefs intForKey:SPD_K_ASIZE];
    if (tsz > 0) th = ceil(tsz * 1.3);
    if (asz > 0) ah = ceil(asz * 1.3);
    CGFloat gap2 = dsk ? 20 : (compact ? 10 : 14), tgp = compact ? 2 : 6, ctl = dsk ? 64 : 72;
    CGFloat fixedH = gap1 + th + ah + gap2 + 28 + 16 + tgp + ctl;

    CGFloat inner, side, y;
    CGRect tf = CGRectZero;
    if (!compact) {
        CGFloat leftW = dsk ? MIN(480, floor(W * 0.46)) : MIN(380, floor(W * 0.42));
        inner = leftW - m * 2;
        CGFloat avail = H - top - m;
        side = MAX(60, MIN(inner, avail - fixedH));
        y = top + MAX(0, (avail - (side + fixedH)) / 2);
        tf = CGRectMake(leftW + 8, 0, W - leftW - 8 - m, H);
    } else {
        inner = W - 2 * m;
        side = MAX(60, MIN(MIN(inner, 300), (H - top) * 0.32));
        y = top;
    }
    _close.frame = CGRectMake(compact ? 4 : 10, compact ? 6 : 14, 44, 44);

    BOOL loop = [SPDPrefs boolForKey:SPD_K_LOOP];
    _tA.hidden = _tB.hidden = !loop;
    NSMutableArray *tb = [NSMutableArray arrayWithObjects:_tTrash, _tMark, nil];
    if (loop) { [tb addObject:_tA]; [tb addObject:_tB]; }
    CGFloat tbw = 54, tg = 6, tn = (CGFloat)tb.count, tx = W - m - (tbw * tn + tg * (tn - 1));
    for (NSUInteger i = 0; i < tb.count; i++) ((UIButton *)tb[i]).frame = CGRectMake(tx + (tbw + tg) * i, compact ? 12 : 18, tbw, 32);

    BOOL rnd = [SPDPrefs boolForKey:SPD_K_ROUND];
    _art.frame = CGRectMake(m + (inner - side) / 2, y, side, side);
    _art.layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:_art.bounds cornerRadius:rnd ? side / 2 : 12].CGPath;
    y += side + gap1;
    _title.frame = CGRectMake(m, y, inner, th); y += th;
    _artist.frame = CGRectMake(m, y, inner, ah); y += ah + gap2;
    _slider.frame = CGRectMake(m, y, inner, 28); y += 28;
    _cur.frame = CGRectMake(m, y, inner / 2, 16);
    _tot.frame = CGRectMake(m + inner / 2, y, inner / 2, 16); y += 16 + tgp;
    if (dsk) {   // Desktop: chi 3 nut prev / play / next, khong vong tron
        CGFloat bw3 = inner / 3;
        _prev.frame = CGRectMake(m, y + 8, bw3, 48);
        _play.frame = CGRectMake(m + bw3, y, bw3, 64);
        _next.frame = CGRectMake(m + bw3 * 2, y + 8, bw3, 48);
    } else {
        CGFloat bw = inner / 5;
        _back.frame = CGRectMake(m, y + 12, bw, 48);
        _prev.frame = CGRectMake(m + bw, y + 12, bw, 48);
        _play.frame = CGRectMake(m + bw * 2 + (bw - 64) / 2, y + 4, 64, 64);
        _next.frame = CGRectMake(m + bw * 3, y + 12, bw, 48);
        _fwd.frame = CGRectMake(m + bw * 4, y + 12, bw, 48);
    }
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
    [self updateBackdrop];
    [self updateMarkers];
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
    [self updateBackdrop];
    [self updateMotion];
    [self updateSpin];
    [self syncTimer];
}

// Nen chuyen dong nhe: 3 blob mau troi cham (chi chay khi panel dang hien va dang hien dom sang)
- (void)updateMotion {
    BOOL on = _active && ![SPDOverlay bgEnabled] && !(_desktop && !_artBg.hidden) && [SPDPrefs boolForKey:SPD_K_MOTION];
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

// Mau nen: bang mau co dinh (theo cai dat) hoac 3 mau trich tu anh bia
- (void)applyAmbient:(UIImage *)a force:(BOOL)force {
    if (!force && a == _ambientSrc) return;
    _ambientSrc = a;
    SPDScheme *sc = [SPDTheme schemeForIndex:[SPDPrefs intForKey:SPD_K_SCHEME]];
    NSArray *pal = (!sc && [SPDPrefs boolForKey:SPD_K_AMBIENT] && a) ? SPDPalette(a) : nil;
    NSArray *topbot, *bc, *al;
    UIColor *acc = SPD_GREEN;
    if (sc) {
        topbot = @[ (id)sc.top.CGColor, (id)sc.bottom.CGColor ];
        bc = @[ sc.b1, sc.b2, sc.b3 ];
        al = @[ @.50, @.45, @.40 ];
        acc = sc.accent;
    } else if (pal) {
        topbot = @[ (id)SPDTone(pal[0], .32, 1.0).CGColor, (id)SPDTone(pal[0], .06, .9).CGColor ];
        bc = @[ SPDTone(pal[0], .85, 1.1), SPDTone(pal[1], .80, 1.1), SPDTone(pal[2], .75, 1.1) ];
        al = @[ @.55, @.50, @.45 ];
        acc = SPDTone(pal[0], .95, 1.2);
    } else {
        topbot = @[ (id)[UIColor colorWithRed:.14 green:.14 blue:.18 alpha:1].CGColor,
                    (id)[UIColor colorWithRed:.03 green:.03 blue:.04 alpha:1].CGColor ];
        UIColor *d = [UIColor colorWithRed:.25 green:.3 blue:.55 alpha:1];
        bc = @[ d, d, d ];
        al = @[ @.14, @.14, @.14 ];
    }
    _accent = acc;
    SPDSetColors(_bg, topbot);
    for (int i = 0; i < 3; i++) SPDSetColors(_blobs[i], SPDBlobColors(bc[i], [al[i] doubleValue]));
    [self updateMarkers];
}

- (void)refreshArt {
    UIImage *a = [SPDMedia shared].artwork;
    if (a == _shownArt && _art.image) return;
    CGFloat side = _art.bounds.size.width;
    if (side <= 0) return;
    _shownArt = a;
    BOOL rnd = [SPDPrefs boolForKey:SPD_K_ROUND];
    _art.image = SPDRound(a, side, rnd ? side / 2 : 12, rnd, _cRing);
    if (a != _blurSrc) {
        _blurSrc = a;
        UIImage *b = SPDBlurSmall(a);
        CATransition *t = [CATransition animation];
        t.duration = 0.8; t.type = kCATransitionFade;
        [_artBg addAnimation:t forKey:@"fade"];
        _artBg.contents = b ? (id)b.CGImage : nil;
    }
    [self updateBackdrop];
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
    [self updateSpin];
    [self updateMarkers];
    [self tick];
}

- (void)onPrefs {
    _desktop = ([SPDPrefs uiStyle] == 1);
    _big.font = [SPDPrefs fontForKey:SPD_K_FLYR size:[SPDPrefs fontSize] bold:YES];
    _nextL.font = [SPDPrefs fontForKey:SPD_K_FLYR size:round([SPDPrefs fontSize] * 0.6) bold:NO];
    [_heights removeAllObjects];
    if (![SPDPrefs boolForKey:SPD_K_LOOP] && ([SPDTools loopA] >= 0 || [SPDTools loopB] >= 0)) [SPDTools clearLoop];
    [self applyStyle];
    [self applyAmbient:[SPDMedia shared].artwork force:YES];
    _shownArt = nil; _art.image = nil;
    if (_active) [self refreshArt];
    [self updateBackdrop];
    [self updateMotion];
    [self updateSpin];
    [self applyMode];
    [self syncTimer];
    [self setNeedsLayout];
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

#pragma mark Tools (Trash / Bookmark / Loop)

- (void)toast:(NSString *)s {
    _toast.text = s;
    CGSize z = [_toast sizeThatFits:CGSizeMake(self.bounds.size.width - 40, 30)];
    CGFloat w = MIN(self.bounds.size.width - 40, z.width + 28);
    _toast.frame = CGRectMake((self.bounds.size.width - w) / 2, self.bounds.size.height - 90, w, 30);
    [_toast.layer removeAllAnimations];
    _toast.alpha = 1;
    [UIView animateWithDuration:.35 delay:1.5 options:UIViewAnimationOptionBeginFromCurrentState animations:^{ self->_toast.alpha = 0; } completion:nil];
}

- (void)placeMarker:(UIView *)v at:(NSTimeInterval)t x0:(CGFloat)x0 w:(CGFloat)w cy:(CGFloat)cy dur:(NSTimeInterval)d {
    if (t < 0 || d <= 0) { v.hidden = YES; return; }
    v.hidden = NO;
    v.frame = CGRectMake(x0 + w * MIN(1, t / d) - 1, cy - 9, 2, 18);
    v.backgroundColor = _accent;
}

- (void)updateMarkers {
    if (![SPDPrefs boolForKey:SPD_K_LOOP]) { _mkA.hidden = _mkB.hidden = YES; return; }
    NSTimeInterval a = [SPDTools loopA], b = [SPDTools loopB], d = [SPDMedia shared].duration;
    CGRect tr = [_slider trackRectForBounds:_slider.bounds];
    CGFloat x0 = _slider.frame.origin.x + tr.origin.x, w = tr.size.width, cy = CGRectGetMidY(_slider.frame);
    [self placeMarker:_mkA at:a x0:x0 w:w cy:cy dur:d];
    [self placeMarker:_mkB at:b x0:x0 w:w cy:cy dur:d];
    UIColor *off = [(_cBtn ?: [UIColor whiteColor]) colorWithAlphaComponent:.8];
    [_tA setTitleColor:a >= 0 ? _accent : off forState:UIControlStateNormal];
    [_tB setTitleColor:b >= 0 ? _accent : off forState:UIControlStateNormal];
    UIColor *line = [(_cBtn ?: [UIColor whiteColor]) colorWithAlphaComponent:.35];
    _tA.layer.borderColor = (a >= 0 ? _accent : line).CGColor;
    _tB.layer.borderColor = (b >= 0 ? _accent : line).CGColor;
}

- (void)onTrash { [SPDTools trashCurrentTrack]; [self toast:@"Đã ném bài vào thùng rác"]; }
- (void)onTrashArtist:(UILongPressGestureRecognizer *)g {
    if (g.state != UIGestureRecognizerStateBegan) return;
    [SPDTools trashCurrentArtist];
    [self toast:@"Đã chặn nghệ sĩ này"];
}
- (void)onMark { [SPDTools bookmarkCurrent]; [self toast:@"Đã lưu bookmark"]; }
- (void)onA { [SPDTools toggleLoopA]; }
- (void)onB { [SPDTools toggleLoopB]; }

#pragma mark Lyrics modes

- (SPDLyricMode)effMode { return _synced ? [SPDPrefs mode] : SPDLyricModeList; }

- (NSInteger)rowCount {
    if (!_lines.count) return 0;
    SPDLyricMode m = [self effMode];
    if (m == SPDLyricModeStream || m == SPDLyricModeWord) return MIN((NSInteger)_lines.count, MAX(0, _idx + 1));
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
    UIColor *hi = _cHi ?: [UIColor whiteColor];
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
            [as addAttribute:NSForegroundColorAttributeName value:hi range:reg];
            pos = NSMaxRange(r);
        } else {
            if (cum < p) [as addAttribute:NSForegroundColorAttributeName value:[hi colorWithAlphaComponent:(p - cum) / w] range:reg];
            break;
        }
        cum += w;
    }
    if (frac >= 1) [as addAttribute:NSForegroundColorAttributeName value:hi range:NSMakeRange(0, s.length)];
    return as;
}

- (void)styleCell:(SPDLyricCell *)c row:(NSInteger)r {
    if (!c || r < 0 || r >= (NSInteger)_lines.count) return;
    c.lbl.font = SPDRowFont();
    c.lbl.textAlignment = _desktop ? NSTextAlignmentCenter : NSTextAlignmentLeft;
    SPDLyricMode mode = [self effMode];
    if (_synced && mode == SPDLyricModeWord && r == _idx) {
        c.lbl.attributedText = [self wordAttr:r t:_curT];
    } else {
        c.lbl.attributedText = nil;
        c.lbl.text = ((SPDLine *)_lines[r]).text;
        c.lbl.textColor = [self colorForRow:r];
    }
    // Desktop + Danh sach: dong cang xa dong hien tai cang "mo" (render do phan giai thap roi phong to)
    if (_desktop && _synced && mode == SPDLyricModeList && r != _idx) {
        NSInteger d = labs((long)(r - _idx));
        CGFloat k = d == 1 ? .6 : (d == 2 ? .42 : .3);
        c.lbl.layer.shouldRasterize = YES;
        c.lbl.layer.rasterizationScale = k * [UIScreen mainScreen].scale;
    } else {
        c.lbl.layer.shouldRasterize = NO;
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
    UIColor *txt = _cLyr ?: (_cText ?: [UIColor whiteColor]), *hi = _cHi ?: [UIColor whiteColor];
    SPDLyricMode m = [self effMode];
    if (!_synced) return [txt colorWithAlphaComponent:.85];
    if (r == _idx) return hi;
    if (m == SPDLyricModeStream || m == SPDLyricModeWord) return [txt colorWithAlphaComponent:.8];
    if (_desktop) {
        NSInteger d = labs((long)(r - _idx));
        return [txt colorWithAlphaComponent:(d == 1 ? .55 : (d == 2 ? .4 : .28))];
    }
    return [txt colorWithAlphaComponent:.4];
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
        if (mode == SPDLyricModeWord && _idx >= 0 && !_table.hidden && _idx < [self rowCount]) {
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
    if (ip.row >= (NSInteger)_lines.count) return 44;
    NSNumber *n = _heights[@(ip.row)];
    if (!n) {
        NSString *txt = ((SPDLine *)_lines[ip.row]).text;
        CGRect r = [txt boundingRectWithSize:CGSizeMake(MAX(_hW, 50), CGFLOAT_MAX)
                                     options:NSStringDrawingUsesLineFragmentOrigin
                                  attributes:@{ NSFontAttributeName: SPDRowFont() } context:nil];
        n = @(ceil(r.size.height) + (_desktop ? 26 : 16));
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
    if (_synced && ip.row < (NSInteger)_lines.count) [[SPDMedia shared] seekTo:((SPDLine *)_lines[ip.row]).time];
}

- (void)scrollViewWillBeginDragging:(UIScrollView *)s { _userUntil = [NSDate dateWithTimeIntervalSinceNow:1e6]; }
- (void)scrollViewDidEndDragging:(UIScrollView *)s willDecelerate:(BOOL)d {
    if (!d) _userUntil = [NSDate dateWithTimeIntervalSinceNow:3];
}
- (void)scrollViewDidEndDecelerating:(UIScrollView *)s { _userUntil = [NSDate dateWithTimeIntervalSinceNow:3]; }
@end

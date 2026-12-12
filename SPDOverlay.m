#import "SPDOverlay.h"
#import "SPDMedia.h"
#import "SPDLyrics.h"
#import <QuartzCore/QuartzCore.h>

#define SPD_GREEN [UIColor colorWithRed:0.12 green:0.73 blue:0.33 alpha:1]
#define SPD_FONT  [UIFont systemFontOfSize:20]

// Ten class that Spotify 8.4.26 dung cho man hinh Now Playing
static NSString *const kContainerClass = @"SPTNowPlayingContainerViewController";
static NSString *const kCarouselClass  = @"SPTNowPlayingCarouselAreaViewController";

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

// kind: 0 play, 1 pause, 2 prev, 3 next, 4 chevron-down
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
        case 0: tri(.28, .15, .28, .85, .85, .5); break;
        case 1:
            [p appendPath:[UIBezierPath bezierPathWithRect:CGRectMake(s * .22, s * .15, s * .18, s * .7)]];
            [p appendPath:[UIBezierPath bezierPathWithRect:CGRectMake(s * .60, s * .15, s * .18, s * .7)]];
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

static UIColor *SPDDominant(UIImage *img) {
    if (!img.CGImage) return nil;
    enum { N = 8 };
    uint8_t px[N * N * 4];
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGContextRef c = CGBitmapContextCreate(px, N, N, 8, N * 4, cs, kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big);
    CGColorSpaceRelease(cs);
    if (!c) return nil;
    CGContextDrawImage(c, CGRectMake(0, 0, N, N), img.CGImage);
    CGContextRelease(c);
    double r = 0, g = 0, b = 0, ws = 0;
    for (int i = 0; i < N * N; i++) {
        double R = px[i * 4] / 255.0, G = px[i * 4 + 1] / 255.0, B = px[i * 4 + 2] / 255.0;
        double mx = MAX(R, MAX(G, B)), mn = MIN(R, MIN(G, B));
        double sat = mx > 0 ? (mx - mn) / mx : 0;
        double w = 0.05 + sat * mx;
        r += R * w; g += G * w; b += B * w; ws += w;
    }
    return [UIColor colorWithRed:r / ws green:g / ws blue:b / ws alpha:1];
}

static UIColor *SPDTone(UIColor *c, CGFloat bright, CGFloat satMul) {
    CGFloat h, s, b, a;
    if (![c getHue:&h saturation:&s brightness:&b alpha:&a]) return c;
    return [UIColor colorWithHue:h saturation:MIN(1, s * satMul) brightness:bright alpha:1];
}

static void SPDLogClass(NSString *n) {
    static NSMutableSet *seen;
    if (!seen) seen = [NSMutableSet set];
    if ([seen containsObject:n] || seen.count > 150) return;
    [seen addObject:n];
    NSString *dir = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
    NSString *p = [dir stringByAppendingPathComponent:@"SpotifyDeco-classes.txt"];
    NSString *old = [NSString stringWithContentsOfFile:p encoding:NSUTF8StringEncoding error:nil] ?: @"";
    [[old stringByAppendingFormat:@"%@\n", n] writeToFile:p atomically:YES encoding:NSUTF8StringEncoding error:nil];
}

// Thu thap cac view vuong, lon co anh (UIImageView hoac layer.contents) trong cay view cua Spotify.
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
        _lbl.font = SPD_FONT;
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

#pragma mark - Panel (toan man hinh)

@interface SPDPanel : UIView <UITableViewDataSource, UITableViewDelegate>
- (void)setActive:(BOOL)a;
@end

@interface SPDOverlay ()
+ (void)closeAndLeave;
@end

@implementation SPDPanel {
    CAGradientLayer *_bg;
    UIImageView *_art;
    UILabel *_title, *_artist, *_cur, *_tot, *_status, *_big;
    UISlider *_slider;
    UIButton *_play, *_prev, *_next, *_back, *_fwd, *_close, *_mode;
    UITableView *_table;
    NSArray *_lines;
    BOOL _synced, _dragging, _active, _dirty, _single;
    NSInteger _idx;
    int _lastSec;
    NSTimer *_timer;
    NSString *_loadKey;
    UIImage *_shownArt, *_ambientSrc, *_icoPlay, *_icoPause;
    CGFloat _artSide, _hW;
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

    _heights = [NSMutableDictionary new];
    _idx = -1; _lastSec = -1; _dirty = YES;
    _single = ![[NSUserDefaults standardUserDefaults] boolForKey:@"SPDList"];   // mac dinh: tung cau
    _icoPlay = SPDIcon(0, 34); _icoPause = SPDIcon(1, 34);

    _art = [UIImageView new];
    [self addSubview:_art];
    _title = [self lab:20 bold:YES alpha:1];
    _artist = [self lab:15 bold:NO alpha:.7];
    _cur = [self lab:11 bold:NO alpha:.6];
    _tot = [self lab:11 bold:NO alpha:.6];
    _tot.textAlignment = NSTextAlignmentRight;
    _cur.text = @"0:00"; _tot.text = @"0:00";

    _slider = [UISlider new];
    _slider.minimumTrackTintColor = SPD_GREEN;
    _slider.maximumTrackTintColor = [UIColor colorWithWhite:1 alpha:.25];
    [_slider addTarget:self action:@selector(sDown) forControlEvents:UIControlEventTouchDown];
    [_slider addTarget:self action:@selector(sChg) forControlEvents:UIControlEventValueChanged];
    [_slider addTarget:self action:@selector(sUp) forControlEvents:UIControlEventTouchUpInside | UIControlEventTouchUpOutside | UIControlEventTouchCancel];
    [self addSubview:_slider];

    _back = [self btn:nil title:@"-15s" sel:@selector(onBack)];
    _prev = [self btn:SPDIcon(2, 28) title:nil sel:@selector(onPrev)];
    _play = [self btn:_icoPlay title:nil sel:@selector(onPlay)];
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

    _big = [UILabel new];
    _big.numberOfLines = 0;
    _big.textAlignment = NSTextAlignmentCenter;
    _big.font = [UIFont boldSystemFontOfSize:32];
    _big.textColor = [UIColor whiteColor];
    _big.backgroundColor = [UIColor clearColor];
    _big.hidden = YES;
    [self addSubview:_big];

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
    [nc addObserver:self selector:@selector(syncTimer) name:UIApplicationDidEnterBackgroundNotification object:nil];
    [nc addObserver:self selector:@selector(syncTimer) name:UIApplicationDidBecomeActiveNotification object:nil];
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    _bg.frame = self.bounds;
    [CATransaction commit];

    CGFloat W = self.bounds.size.width, H = self.bounds.size.height, m = 24, top = 60;
    CGFloat leftW = MIN(380, floor(W * 0.42));
    CGFloat inner = leftW - m * 2;
    CGFloat fixedH = 164;
    CGFloat avail = H - top - m;
    CGFloat side = MAX(60, MIN(inner, avail - fixedH));
    CGFloat y = top + MAX(0, (avail - (side + fixedH)) / 2);
    _close.frame = CGRectMake(10, 14, 44, 44);
    _art.frame = CGRectMake(m + (inner - side) / 2, y, side, side); y += side + 12;
    _title.frame = CGRectMake(m, y, inner, 24); y += 24;
    _artist.frame = CGRectMake(m, y, inner, 18); y += 18 + 10;
    _slider.frame = CGRectMake(m, y, inner, 28); y += 28;
    _cur.frame = CGRectMake(m, y, inner / 2, 16);
    _tot.frame = CGRectMake(m + inner / 2, y, inner / 2, 16); y += 16 + 8;
    CGFloat bw = inner / 5;
    UIButton *bs[5] = { _back, _prev, _play, _next, _fwd };
    for (int i = 0; i < 5; i++) bs[i].frame = CGRectMake(m + bw * i, y, bw, 48);

    CGRect tf = CGRectMake(leftW + 8, 0, W - leftW - 8 - m, H);
    _table.frame = tf;
    _big.frame = CGRectInset(tf, 24, 70);
    _status.frame = CGRectInset(tf, 20, 0);
    _mode.frame = CGRectMake(W - m - 120, H - 56, 120, 36);
    CGFloat ins = MAX(0, H / 2 - 20);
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
        [self onState];
    }
    [self syncTimer];
}

- (void)applyAmbient:(UIImage *)a {
    if (a == _ambientSrc) return;
    _ambientSrc = a;
    UIColor *dom = a ? SPDDominant(a) : nil;
    UIColor *top, *bot, *acc;
    if (dom) {
        top = SPDTone(dom, .45, 1.1);
        bot = SPDTone(dom, .10, 1.0);
        CGFloat h, s, b, al;
        [dom getHue:&h saturation:&s brightness:&b alpha:&al];
        acc = s < .15 ? [UIColor colorWithWhite:.95 alpha:1] : SPDTone(dom, .95, 1.2);
    } else {
        top = [UIColor colorWithRed:.14 green:.14 blue:.18 alpha:1];
        bot = [UIColor colorWithRed:.03 green:.03 blue:.04 alpha:1];
        acc = SPD_GREEN;
    }
    NSArray *old = _bg.colors, *nw = @[ (id)top.CGColor, (id)bot.CGColor ];
    _bg.colors = nw;
    CABasicAnimation *an = [CABasicAnimation animationWithKeyPath:@"colors"];
    an.fromValue = old; an.toValue = nw; an.duration = 0.8;
    [_bg addAnimation:an forKey:@"ambient"];
    _slider.minimumTrackTintColor = acc;
}

- (void)refreshArt {
    UIImage *a = [SPDMedia shared].artwork;
    if (a == _shownArt && _art.image) return;
    CGFloat side = _art.bounds.size.width;
    if (side <= 0) return;
    _shownArt = a;
    _art.image = SPDRound(a, side, 12);
    [self applyAmbient:a];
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

- (void)syncTimer {
    BOOL want = _active && [SPDMedia shared].playing &&
                [UIApplication sharedApplication].applicationState == UIApplicationStateActive;
    if (want && !_timer) {
        _timer = [NSTimer scheduledTimerWithTimeInterval:0.3 target:self selector:@selector(tick) userInfo:nil repeats:YES];
        _timer.tolerance = 0.1;
    } else if (!want && _timer) {
        [_timer invalidate]; _timer = nil;
    }
}

// Che do hien thi loi: tung cau (stream) hoac danh sach cuon
- (void)applyMode {
    BOOL has = _synced && _lines.count;
    BOOL single = _single && has;
    _table.hidden = single;
    _big.hidden = !single;
    _mode.hidden = !has;
    [_mode setTitle:(_single ? @"Danh sách" : @"Từng câu") forState:UIControlStateNormal];
    if (single) [self updateBig:NO];
}

- (void)updateBig:(BOOL)anim {
    NSString *t = (_idx >= 0 && _idx < (NSInteger)_lines.count) ? ((SPDLine *)_lines[_idx]).text : @"\u266A";
    if ([_big.text isEqualToString:t]) return;
    if (anim && !_big.hidden) {
        [UIView transitionWithView:_big duration:.35 options:UIViewAnimationOptionTransitionCrossDissolve
                        animations:^{ self->_big.text = t; } completion:nil];
    } else _big.text = t;
}

- (void)onMode {
    _single = !_single;
    [[NSUserDefaults standardUserDefaults] setBool:!_single forKey:@"SPDList"];
    [self applyMode];
    if (!_single && _idx >= 0)
        [_table scrollToRowAtIndexPath:[NSIndexPath indexPathForRow:_idx inSection:0]
                      atScrollPosition:UITableViewScrollPositionMiddle animated:NO];
}

- (void)onClose { [SPDOverlay closeAndLeave]; }

- (void)reload {
    _dirty = NO;
    SPDMedia *m = [SPDMedia shared];
    _lines = nil; _synced = NO; _idx = -1; _lastSec = -1;
    _big.text = nil;
    [_heights removeAllObjects];
    [_table reloadData];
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
        [s->_table reloadData];
        [s->_table setContentOffset:CGPointMake(0, -s->_table.contentInset.top) animated:NO];
        s->_status.hidden = l.count > 0;
        if (!l.count) s->_status.text = @"Không tìm thấy lời bài hát";
        [s applyMode];
        [s tick];
    }];
}

- (UIColor *)colorForRow:(NSInteger)r {
    if (!_synced) return [UIColor colorWithWhite:1 alpha:.85];
    return r == _idx ? [UIColor whiteColor] : [UIColor colorWithWhite:1 alpha:.4];
}

- (void)tick {
    SPDMedia *m = [SPDMedia shared];
    NSTimeInterval t = _dragging ? _slider.value : [m elapsed];
    if (!_dragging) _slider.value = t;
    int s = (int)t;
    if (s != _lastSec) { _lastSec = s; _cur.text = SPDFmt(t); }
    if (_synced && _lines.count) {
        NSInteger i = SPDIndex(_lines, t + 0.2);
        if (i != _idx) {
            _idx = i;
            if (!_big.hidden) [self updateBig:YES];
            if (!_table.hidden) {
                for (NSIndexPath *ip in [_table indexPathsForVisibleRows]) {
                    SPDLyricCell *c = (SPDLyricCell *)[_table cellForRowAtIndexPath:ip];
                    c.lbl.textColor = [self colorForRow:ip.row];
                }
                if (i >= 0 && [_userUntil timeIntervalSinceNow] <= 0)
                    [_table scrollToRowAtIndexPath:[NSIndexPath indexPathForRow:i inSection:0]
                                  atScrollPosition:UITableViewScrollPositionMiddle animated:YES];
            }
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

- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s { return _lines.count; }

- (CGFloat)tableView:(UITableView *)t heightForRowAtIndexPath:(NSIndexPath *)ip {
    NSNumber *n = _heights[@(ip.row)];
    if (!n) {
        NSString *txt = ((SPDLine *)_lines[ip.row]).text;
        CGRect r = [txt boundingRectWithSize:CGSizeMake(MAX(_hW, 50), CGFLOAT_MAX)
                                     options:NSStringDrawingUsesLineFragmentOrigin
                                  attributes:@{ NSFontAttributeName: SPD_FONT } context:nil];
        n = @(ceil(r.size.height) + 16);
        _heights[@(ip.row)] = n;
    }
    return n.floatValue;
}

- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)ip {
    SPDLyricCell *c = [t dequeueReusableCellWithIdentifier:@"l"];
    if (!c) c = [[SPDLyricCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"l"];
    c.lbl.text = ((SPDLine *)_lines[ip.row]).text;
    c.lbl.textColor = [self colorForRow:ip.row];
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
static NSHashTable *sPlayers;           // SPTNowPlayingContainerViewController dang hien
static __weak UIViewController *sCarousel;   // SPTNowPlayingCarouselAreaViewController
static BOOL sAuto;

@implementation SPDOverlay

+ (void)bootstrap {
    NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
    NSOperationQueue *mq = [NSOperationQueue mainQueue];
    void (^ens)(NSNotification *) = ^(NSNotification *n) { [self ensure]; };
    [nc addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:mq usingBlock:ens];
    [nc addObserverForName:UIWindowDidBecomeKeyNotification object:nil queue:mq usingBlock:ens];
    [nc addObserverForName:UIWindowDidBecomeVisibleNotification object:nil queue:mq usingBlock:ens];
    [nc addObserverForName:UIApplicationDidChangeStatusBarOrientationNotification object:nil queue:mq usingBlock:^(NSNotification *n) {
        dispatch_async(dispatch_get_main_queue(), ^{ [self relayout]; });
    }];
    // Doi bai -> lay lai anh bia tu UI Spotify (thu vai lan vi Spotify tai anh tre)
    [nc addObserverForName:SPDTrackChangedNotification object:nil queue:mq usingBlock:^(NSNotification *n) {
        for (NSNumber *d in @[ @0.4, @1.2, @2.5 ])
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(d.doubleValue * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [self harvestArtwork]; });
    }];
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

+ (void)ensure {
    UIWindow *w = [self hostWindow];
    if (!w) return;
    BOOL moved = NO;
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
    if (sPanel.superview && sPanel.superview != w) { [w addSubview:sPanel]; moved = YES; }
    NSArray *s = w.subviews;
    if (sPanel.superview == w) {
        if (s.count < 2 || s[s.count - 2] != sPanel || s.lastObject != sHandle) {
            [w bringSubviewToFront:sPanel];
            [w bringSubviewToFront:sHandle];
        }
    } else if (s.lastObject != sHandle) {
        [w bringSubviewToFront:sHandle];
    }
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

+ (void)setPlayersHidden:(BOOL)h {
    for (UIViewController *vc in sPlayers.allObjects) if (vc.isViewLoaded) vc.view.hidden = h;
}

+ (void)userToggle { sAuto = NO; [self flip]; }

+ (void)flip {
    [self ensure];
    UIWindow *w = sHandle.superview ? (UIWindow *)sHandle.superview : [self hostWindow];
    if (!w) return;
    if (!sPanel) sPanel = [[SPDPanel alloc] initWithFrame:w.bounds];
    if (sPanel.superview) {
        [self setPlayersHidden:NO];
        [UIView animateWithDuration:.18 animations:^{ sPanel.alpha = 0; } completion:^(BOOL f) {
            if (sPanel.alpha < 0.01) { [sPanel removeFromSuperview]; [sPanel setActive:NO]; }
        }];
        return;
    }
    sPanel.alpha = 0;
    [w insertSubview:sPanel belowSubview:sHandle];
    [self relayout];
    [sPanel setActive:YES];
    [self harvestArtwork];
    [UIView animateWithDuration:.25 animations:^{ sPanel.alpha = 1; } completion:^(BOOL f) {
        [self setPlayersHidden:YES];   // an UI goc cua Spotify de khong ton GPU
    }];
}

// Nut ⌄: dong panel roi thoat man hinh Now Playing cua Spotify (dismiss/pop)
+ (void)closeAndLeave {
    UIViewController *vc = sPlayers.allObjects.firstObject;
    sAuto = NO;
    if (sPanel.superview) [self flip];
    if (!vc) return;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        for (UIViewController *p = vc; p; p = p.parentViewController) {
            if (p.presentingViewController) { [p dismissViewControllerAnimated:YES completion:nil]; return; }
            UINavigationController *nc = p.navigationController;
            if (nc && nc.viewControllers.count > 1) { [nc popViewControllerAnimated:YES]; return; }
        }
    });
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

// Lay anh bia hien tai tu carousel cua Spotify: anh vuong gan tam carousel nhat.
+ (void)harvestArtwork {
    UIViewController *c = sCarousel;
    if (!c || !c.isViewLoaded) return;
    UIView *root = c.view;
    NSMutableArray *a = [NSMutableArray array];
    SPDCollect(root, root, a);
    if (!a.count) return;
    CGPoint ctr = CGPointMake(CGRectGetMidX(root.bounds), CGRectGetMidY(root.bounds));
    UIImage *best = nil; CGFloat bd = CGFLOAT_MAX;
    for (NSDictionary *d in a) {
        CGRect r = [d[@"r"] CGRectValue];
        CGFloat dx = CGRectGetMidX(r) - ctr.x, dy = CGRectGetMidY(r) - ctr.y;
        CGFloat dist = dx * dx + dy * dy;
        if (dist < bd) { bd = dist; best = d[@"i"]; }
    }
    [[SPDMedia shared] spd_setArtworkFromUI:best];
}

+ (void)noteController:(UIViewController *)vc appeared:(BOOL)appeared {
    NSString *n = NSStringFromClass([vc class]);
    if ([n rangeOfString:@"play" options:NSCaseInsensitiveSearch].location != NSNotFound) SPDLogClass(n);

    if ([n isEqualToString:kCarouselClass]) {
        if (appeared) {
            sCarousel = vc;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [self harvestArtwork]; });
        }
        return;
    }
    if (![n isEqualToString:kContainerClass]) return;

    if (!sPlayers) sPlayers = [NSHashTable weakObjectsHashTable];
    if (appeared) [sPlayers addObject:vc];
    else { [sPlayers removeObject:vc]; if (vc.isViewLoaded) vc.view.hidden = NO; }
    dispatch_async(dispatch_get_main_queue(), ^{
        BOOL want = sPlayers.count > 0;
        if (want && !sPanel.superview) { sAuto = YES; [self flip]; }
        else if (!want && sPanel.superview && sAuto) { sAuto = NO; [self flip]; }
    });
}
@end

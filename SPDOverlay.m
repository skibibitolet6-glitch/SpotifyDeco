#import "SPDOverlay.h"
#import "SPDMedia.h"
#import "SPDLyrics.h"

#define SPD_GREEN [UIColor colorWithRed:0.12 green:0.73 blue:0.33 alpha:1]
#define SPD_FONT  [UIFont systemFontOfSize:18]

#pragma mark - Helpers

static NSString *SPDFmt(NSTimeInterval t) {
    int s = (int)MAX(t, 0);
    return [NSString stringWithFormat:@"%d:%02d", s / 60, s % 60];
}

// Ve icon 1 lan (tranh phu thuoc font/emoji tren iOS 9). kind: 0 play, 1 pause, 2 prev, 3 next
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
        default:
            [p appendPath:[UIBezierPath bezierPathWithRect:CGRectMake(s * .75, s * .18, s * .1, s * .64)]];
            tri(.15, .18, .15, .82, .7, .5); break;
    }
    [[UIColor whiteColor] setFill];
    [p fill];
    UIImage *i = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return [i imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
}

// Bo goc anh bia 1 lan (khong dung masksToBounds -> khong offscreen render moi frame)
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

// Dong cuoi cung co time <= t (binary search)
static NSInteger SPDIndex(NSArray *l, NSTimeInterval t) {
    NSInteger lo = 0, hi = (NSInteger)l.count - 1, r = -1;
    while (lo <= hi) {
        NSInteger mid = (lo + hi) / 2;
        if (((SPDLine *)l[mid]).time <= t) { r = mid; lo = mid + 1; } else hi = mid - 1;
    }
    return r;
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

#pragma mark - Panel

@interface SPDPanel : UIView <UITableViewDataSource, UITableViewDelegate>
- (void)setActive:(BOOL)a;
@end

@implementation SPDPanel {
    UIImageView *_art;
    UILabel *_title, *_artist, *_cur, *_tot, *_status;
    UISlider *_slider;
    UIButton *_play, *_prev, *_next, *_back, *_fwd;
    UITableView *_table;
    NSArray *_lines;
    BOOL _synced, _dragging, _active, _dirty;
    NSInteger _idx;
    int _lastSec;
    NSTimer *_timer;
    NSString *_loadKey;
    UIImage *_shownArt, *_icoPlay, *_icoPause;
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
    self.backgroundColor = [UIColor colorWithRed:.07 green:.07 blue:.09 alpha:.96];
    self.layer.cornerRadius = 16;   // khong masksToBounds: tranh offscreen pass
    _heights = [NSMutableDictionary new];
    _idx = -1; _lastSec = -1; _dirty = YES;
    _icoPlay = SPDIcon(0, 30); _icoPause = SPDIcon(1, 30);

    _art = [UIImageView new];
    [self addSubview:_art];
    _title = [self lab:17 bold:YES alpha:1];
    _artist = [self lab:14 bold:NO alpha:.65];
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
    _prev = [self btn:SPDIcon(2, 26) title:nil sel:@selector(onPrev)];
    _play = [self btn:_icoPlay title:nil sel:@selector(onPlay)];
    _next = [self btn:SPDIcon(3, 26) title:nil sel:@selector(onNext)];
    _fwd  = [self btn:nil title:@"+15s" sel:@selector(onFwd)];

    _table = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    _table.backgroundColor = [UIColor clearColor];
    _table.separatorStyle = UITableViewCellSeparatorStyleNone;
    _table.showsVerticalScrollIndicator = NO;
    _table.dataSource = self; _table.delegate = self;
    [self addSubview:_table];

    _status = [UILabel new];
    _status.textAlignment = NSTextAlignmentCenter;
    _status.numberOfLines = 0;
    _status.font = [UIFont systemFontOfSize:15];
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
    CGFloat W = self.bounds.size.width, H = self.bounds.size.height, pad = 16;
    CGFloat leftW = MIN(300, floor(W * 0.42));
    CGFloat inner = leftW - pad * 2;
    CGFloat side = MAX(60, MIN(inner, H - 196));
    _art.frame = CGRectMake(pad + (inner - side) / 2, pad, side, side);
    CGFloat y = pad + side + 12;
    _title.frame = CGRectMake(pad, y, inner, 22); y += 22;
    _artist.frame = CGRectMake(pad, y, inner, 18); y += 18 + 12;
    _slider.frame = CGRectMake(pad, y, inner, 28); y += 28;
    _cur.frame = CGRectMake(pad, y, inner / 2, 16);
    _tot.frame = CGRectMake(pad + inner / 2, y, inner / 2, 16); y += 16 + 8;
    CGFloat bw = inner / 5;
    UIButton *bs[5] = { _back, _prev, _play, _next, _fwd };
    for (int i = 0; i < 5; i++) bs[i].frame = CGRectMake(pad + bw * i, y, bw, 48);

    CGRect tf = CGRectMake(leftW + 8, 0, W - leftW - 8 - pad, H);
    _table.frame = tf;
    _status.frame = CGRectInset(tf, 20, 0);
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

- (void)refreshArt {
    UIImage *a = [SPDMedia shared].artwork;
    if (a == _shownArt && _art.image) return;
    CGFloat side = _art.bounds.size.width;
    if (side <= 0) return;
    _shownArt = a;
    _art.image = SPDRound(a, side, 10);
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

- (void)reload {
    _dirty = NO;
    SPDMedia *m = [SPDMedia shared];
    _lines = nil; _synced = NO; _idx = -1; _lastSec = -1;
    [_heights removeAllObjects];
    [_table reloadData];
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
        n = @(ceil(r.size.height) + 14);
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

// Dang tu cuon tay -> tam dung auto-scroll 3s
- (void)scrollViewWillBeginDragging:(UIScrollView *)s { _userUntil = [NSDate dateWithTimeIntervalSinceNow:1e6]; }
- (void)scrollViewDidEndDragging:(UIScrollView *)s willDecelerate:(BOOL)d {
    if (!d) _userUntil = [NSDate dateWithTimeIntervalSinceNow:3];
}
- (void)scrollViewDidEndDecelerating:(UIScrollView *)s { _userUntil = [NSDate dateWithTimeIntervalSinceNow:3]; }
@end

#pragma mark - Manager (nut ♪ + panel)

static SPDPanel *sPanel;
static UIButton *sHandle;

@implementation SPDOverlay

+ (void)bootstrap {
    NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
    NSOperationQueue *mq = [NSOperationQueue mainQueue];
    [nc addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:mq usingBlock:^(NSNotification *n) { [self install]; }];
    [nc addObserverForName:UIApplicationDidChangeStatusBarOrientationNotification object:nil queue:mq usingBlock:^(NSNotification *n) {
        dispatch_async(dispatch_get_main_queue(), ^{ [self relayout]; });
    }];
}

+ (UIWindow *)hostWindow {
    UIApplication *a = [UIApplication sharedApplication];
    UIWindow *w = a.keyWindow;
    if (w && w.windowLevel == UIWindowLevelNormal) return w;
    for (UIWindow *x in a.windows) if (x.windowLevel == UIWindowLevelNormal && !x.hidden) return x;
    return w;
}

+ (void)install {
    UIWindow *w = [self hostWindow];
    if (!w) return;
    if (!sHandle) {
        sHandle = [UIButton buttonWithType:UIButtonTypeCustom];
        sHandle.frame = CGRectMake(w.bounds.size.width - 52, 90, 40, 40);
        sHandle.backgroundColor = [UIColor colorWithRed:0.12 green:0.73 blue:0.33 alpha:.92];
        sHandle.layer.cornerRadius = 20;
        sHandle.titleLabel.font = [UIFont boldSystemFontOfSize:20];
        [sHandle setTitle:@"\u266A" forState:UIControlStateNormal];
        [sHandle addTarget:self action:@selector(toggle) forControlEvents:UIControlEventTouchUpInside];
        [sHandle addGestureRecognizer:[[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(pan:)]];
    }
    if (sHandle.superview != w) [w addSubview:sHandle]; else [w bringSubviewToFront:sHandle];
    if (sPanel.superview && sPanel.superview != w) { [w addSubview:sPanel]; }
    if (sPanel.superview == w) [w insertSubview:sPanel belowSubview:sHandle];
    [self relayout];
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

+ (void)toggle {
    UIWindow *w = [self hostWindow];
    if (!w) return;
    if (!sPanel) sPanel = [[SPDPanel alloc] initWithFrame:CGRectZero];
    if (sPanel.superview) {
        [UIView animateWithDuration:.18 animations:^{ sPanel.alpha = 0; } completion:^(BOOL f) {
            [sPanel removeFromSuperview];
            [sPanel setActive:NO];
        }];
        return;
    }
    sPanel.alpha = 0;
    [w insertSubview:sPanel belowSubview:sHandle];
    [self relayout];
    [sPanel setActive:YES];
    [UIView animateWithDuration:.18 animations:^{ sPanel.alpha = 1; }];
}

+ (void)relayout {
    UIView *w = sPanel.superview;
    if (w) {
        CGRect b = w.bounds;
        CGFloat pw = MIN(b.size.width - 24, 820), ph = MIN(b.size.height - 24, 440);
        sPanel.frame = CGRectMake(floor((b.size.width - pw) / 2), floor((b.size.height - ph) / 2), pw, ph);
    }
    UIView *h = sHandle.superview;
    if (h) {
        CGRect b = h.bounds; CGPoint c = sHandle.center;
        c.x = MIN(MAX(c.x, 20), b.size.width - 20);
        c.y = MIN(MAX(c.y, 20), b.size.height - 20);
        sHandle.center = c;
    }
}
@end

#import "SPDBackground.h"
#import "SPDPrefs.h"
#import "SPDBranding.h"
#import <AVFoundation/AVFoundation.h>
#import <CoreMedia/CoreMedia.h>
#import <QuartzCore/QuartzCore.h>

static NSString *Docs(void) { return NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject; }
static NSArray *Exts(void) { return @[ @"jpg", @"jpeg", @"png", @"mp4", @"mov", @"m4v" ]; }
static NSString *PathFor(NSString *ext) {
    return [Docs() stringByAppendingPathComponent:[NSString stringWithFormat:@"%@-bg.%@", SPD_NAME, ext]];
}

// Nhat ky de chan doan: Documents/Spitide-bg-log.txt
static void BGLog(NSString *fmt, ...) {
    va_list ap; va_start(ap, fmt);
    NSString *s = [[NSString alloc] initWithFormat:fmt arguments:ap];
    va_end(ap);
    NSString *p = [Docs() stringByAppendingPathComponent:[SPD_NAME stringByAppendingString:@"-bg-log.txt"]];
    NSString *old = [NSString stringWithContentsOfFile:p encoding:NSUTF8StringEncoding error:nil] ?: @"";
    if (old.length > 12000) old = [old substringFromIndex:old.length - 6000];
    [[old stringByAppendingFormat:@"[%@] %@\n", [NSDate date], s] writeToFile:p atomically:YES encoding:NSUTF8StringEncoding error:nil];
}

// Thu nho anh de tiet kiem RAM (may 512MB)
static UIImage *Down(UIImage *i, CGFloat maxSide) {
    CGFloat m = MAX(i.size.width, i.size.height);
    if (m <= maxSide) return i;
    CGFloat k = maxSide / m;
    CGSize z = CGSizeMake(floor(i.size.width * k), floor(i.size.height * k));
    UIGraphicsBeginImageContextWithOptions(z, YES, 1);
    [i drawInRect:CGRectMake(0, 0, z.width, z.height)];
    UIImage *o = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return o ?: i;
}

@implementation SPDBackground {
    CALayer *_host, *_below, *_media, *_dim;
    AVPlayer *_player;
    id _endObs;
    BOOL _active;
    CGRect _frame;
}

+ (NSString *)path {
    for (NSString *e in Exts()) {
        NSString *p = PathFor(e);
        if ([[NSFileManager defaultManager] fileExistsAtPath:p]) return p;
    }
    return nil;
}
+ (BOOL)isVideoPath:(NSString *)p { return [@[ @"mp4", @"mov", @"m4v" ] containsObject:p.pathExtension.lowercaseString]; }
+ (NSString *)kind {
    NSString *p = [self path];
    return !p ? nil : ([self isVideoPath:p] ? @"Video" : @"Ảnh");
}
+ (void)clearFiles { for (NSString *e in Exts()) [[NSFileManager defaultManager] removeItemAtPath:PathFor(e) error:nil]; }
+ (void)bump { [SPDPrefs setInt:[SPDPrefs intForKey:SPD_K_BGVER] + 1 forKey:SPD_K_BGVER]; }

+ (BOOL)importImage:(UIImage *)img {
    if (!img) { BGLog(@"importImage: nil"); return NO; }
    NSData *d = UIImageJPEGRepresentation(Down(img, 1600), .85);
    if (!d.length) { BGLog(@"importImage: jpeg rong"); return NO; }
    [self clearFiles];
    BOOL ok = [d writeToFile:PathFor(@"jpg") atomically:YES];
    BGLog(@"importImage: %lu bytes ok=%d", (unsigned long)d.length, ok);
    [self bump];
    return ok;
}

+ (BOOL)importMovieAtURL:(NSURL *)u {
    if (!u) { BGLog(@"importMovie: nil url"); return NO; }
    NSString *ext = u.pathExtension.lowercaseString;
    if (![@[ @"mp4", @"mov", @"m4v" ] containsObject:ext]) ext = @"mov";
    [self clearFiles];
    NSError *e = nil;
    BOOL ok = [[NSFileManager defaultManager] copyItemAtURL:u toURL:[NSURL fileURLWithPath:PathFor(ext)] error:&e];
    BGLog(@"importMovie: %@ ok=%d err=%@", u.lastPathComponent, ok, e);
    [self bump];
    return ok;
}

// below == nil: chen lop nen xuong DAY cua host (dung cho window, nam duoi toan bo app)
- (instancetype)initWithHost:(CALayer *)host above:(CALayer *)below {
    if ((self = [super init])) {
        _host = host; _below = below;
        _dim = [CALayer layer];
        _dim.backgroundColor = [UIColor blackColor].CGColor;
        NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
        [nc addObserver:self selector:@selector(onBG) name:UIApplicationDidEnterBackgroundNotification object:nil];
        [nc addObserver:self selector:@selector(onFG) name:UIApplicationDidBecomeActiveNotification object:nil];
    }
    return self;
}

- (void)rehost:(CALayer *)host {
    BGLog(@"rehost: window moi");
    [self teardown];
    _host = host;
    [self reload];
}

- (BOOL)enabled { return _media != nil; }
- (void)onBG { [_player pause]; }
- (void)onFG { if (_active) [_player play]; }

- (void)teardown {
    [_player pause];
    if (_endObs) { [[NSNotificationCenter defaultCenter] removeObserver:_endObs]; _endObs = nil; }
    _player = nil;
    [_media removeFromSuperlayer]; _media = nil;
    [_dim removeFromSuperlayer];
}

- (CALayer *)videoLayerForPath:(NSString *)p {
    AVURLAsset *asset = [AVURLAsset URLAssetWithURL:[NSURL fileURLWithPath:p] options:nil];
    NSArray *vt = [asset tracksWithMediaType:AVMediaTypeVideo];
    if (!vt.count) { BGLog(@"video: khong co track hinh (%@)", p.lastPathComponent); return nil; }
    // Composition chi chua track hinh -> khong con am thanh nao de phat
    AVMutableComposition *comp = [AVMutableComposition composition];
    AVMutableCompositionTrack *ct = [comp addMutableTrackWithMediaType:AVMediaTypeVideo preferredTrackID:kCMPersistentTrackID_Invalid];
    AVAssetTrack *src = vt.firstObject;
    NSError *err = nil;
    [ct insertTimeRange:CMTimeRangeMake(kCMTimeZero, asset.duration) ofTrack:src atTime:kCMTimeZero error:&err];
    if (err) { BGLog(@"video: insertTimeRange loi %@", err); return nil; }
    ct.preferredTransform = src.preferredTransform;
    AVPlayerItem *item = [AVPlayerItem playerItemWithAsset:comp];
    _player = [AVPlayer playerWithPlayerItem:item];
    _player.muted = YES;
    _player.volume = 0;
    _player.actionAtItemEnd = AVPlayerActionAtItemEndNone;
    __weak AVPlayer *wp = _player;
    _endObs = [[NSNotificationCenter defaultCenter] addObserverForName:AVPlayerItemDidPlayToEndTimeNotification object:item
                                                                queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) {
        [wp seekToTime:kCMTimeZero];
        [wp play];
    }];
    AVPlayerLayer *pl = [AVPlayerLayer playerLayerWithPlayer:_player];
    pl.videoGravity = AVLayerVideoGravityResizeAspectFill;
    __weak AVPlayerItem *wi = item;
    __weak AVPlayerLayer *wl = pl;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        BGLog(@"video sau 2.5s: status=%ld err=%@ ready=%d rate=%.1f size=%@", (long)wi.status, wi.error, wl.isReadyForDisplay, wp.rate, NSStringFromCGSize(src.naturalSize));
    });
    return pl;
}

- (void)reload {
    [self teardown];
    if (![SPDPrefs boolForKey:SPD_K_BG]) return;
    NSString *p = [SPDBackground path];
    if (!p) { BGLog(@"reload: bat nhung khong co tep"); return; }
    CALayer *layer = nil;
    if ([SPDBackground isVideoPath:p]) layer = [self videoLayerForPath:p];
    else {
        UIImage *img = [UIImage imageWithContentsOfFile:p];
        if (img) {
            img = Down(img, 1280);
            layer = [CALayer layer];
            layer.contents = (id)img.CGImage;
            layer.contentsGravity = kCAGravityResizeAspectFill;
            layer.masksToBounds = YES;
        } else BGLog(@"reload: khong doc duoc anh %@", p.lastPathComponent);
    }
    if (!layer) { BGLog(@"reload: khong tao duoc layer"); return; }
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    layer.frame = _frame;
    if (_below) [_host insertSublayer:layer above:_below];
    else [_host insertSublayer:layer atIndex:0];
    _media = layer;
    _dim.frame = _frame;
    _dim.opacity = MAX(0, MIN(80, [SPDPrefs intForKey:SPD_K_BGDIM])) / 100.0;
    [_host insertSublayer:_dim above:_media];
    [CATransaction commit];
    BGLog(@"reload OK: %@ frame=%@ host=%@ sublayers=%lu", p.lastPathComponent, NSStringFromCGRect(_frame), NSStringFromClass([_host class]), (unsigned long)_host.sublayers.count);
    if (_active) [_player play];
}

- (void)setFrame:(CGRect)f {
    if (CGRectEqualToRect(f, _frame)) return;
    _frame = f;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    _media.frame = f;
    _dim.frame = f;
    [CATransaction commit];
}

- (void)setActive:(BOOL)a {
    if (_active == a) return;
    _active = a;
    if (a) [_player play]; else [_player pause];
}
@end

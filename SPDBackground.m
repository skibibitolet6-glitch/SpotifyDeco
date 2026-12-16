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
    if (!img) return NO;
    NSData *d = UIImageJPEGRepresentation(Down(img, 1600), .85);
    if (!d.length) return NO;
    [self clearFiles];
    BOOL ok = [d writeToFile:PathFor(@"jpg") atomically:YES];
    [self bump];
    return ok;
}

+ (BOOL)importMovieAtURL:(NSURL *)u {
    if (!u) return NO;
    NSString *ext = u.pathExtension.lowercaseString;
    if (![@[ @"mp4", @"mov", @"m4v" ] containsObject:ext]) ext = @"mov";
    [self clearFiles];
    NSError *e = nil;
    BOOL ok = [[NSFileManager defaultManager] copyItemAtURL:u toURL:[NSURL fileURLWithPath:PathFor(ext)] error:&e];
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
    if (!vt.count) return nil;
    // Composition chi chua track hinh -> khong con am thanh nao de phat
    AVMutableComposition *comp = [AVMutableComposition composition];
    AVMutableCompositionTrack *ct = [comp addMutableTrackWithMediaType:AVMediaTypeVideo preferredTrackID:kCMPersistentTrackID_Invalid];
    AVAssetTrack *src = vt.firstObject;
    NSError *err = nil;
    [ct insertTimeRange:CMTimeRangeMake(kCMTimeZero, asset.duration) ofTrack:src atTime:kCMTimeZero error:&err];
    if (err) return nil;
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
    return pl;
}

- (void)reload {
    [self teardown];
    if (![SPDPrefs boolForKey:SPD_K_BG]) return;
    NSString *p = [SPDBackground path];
    if (!p) return;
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
        }
    }
    if (!layer) return;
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

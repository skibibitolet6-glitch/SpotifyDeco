#import "SPDMedia.h"
#import <MediaPlayer/MediaPlayer.h>
#import <QuartzCore/QuartzCore.h>
#import <dlfcn.h>

NSString *const SPDTrackChangedNotification = @"SPDTrackChanged";
NSString *const SPDStateChangedNotification = @"SPDStateChanged";

// MediaRemote (private): lenh dieu khien gui toi app dang phat (chinh Spotify).
typedef BOOL (*SPDSendCmd)(uint32_t cmd, id userInfo);
static SPDSendCmd sSend;
enum { kCmdToggle = 2, kCmdNext = 4, kCmdPrev = 5, kCmdSeek = 24 };

@implementation SPDMedia {
    NSTimeInterval _base, _stamp;
    float _rate;
    NSString *_key;
}

+ (instancetype)shared {
    static SPDMedia *i; static dispatch_once_t o;
    dispatch_once(&o, ^{ i = [SPDMedia new]; });
    return i;
}

- (instancetype)init {
    if ((self = [super init])) {
        _rate = 1;
        void *h = dlopen("/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote", RTLD_LAZY);
        if (h) sSend = (SPDSendCmd)dlsym(h, "MRMediaRemoteSendCommand");
    }
    return self;
}

- (void)updateWithInfo:(NSDictionary *)info {
    NSDictionary *copy = [info copy];
    dispatch_async(dispatch_get_main_queue(), ^{ [self apply:copy]; });
}

- (UIImage *)artFrom:(NSDictionary *)i {
    id a = i[MPMediaItemPropertyArtwork];
    if (![a isKindOfClass:[MPMediaItemArtwork class]]) return nil;
    return [(MPMediaItemArtwork *)a imageWithSize:CGSizeMake(300, 300)];
}

- (void)post:(NSString *)n {
    [[NSNotificationCenter defaultCenter] postNotificationName:n object:self];
}

- (void)apply:(NSDictionary *)i {
    if (![i isKindOfClass:[NSDictionary class]] || !i.count) {
        self.playing = NO;
        [self post:SPDStateChangedNotification];
        return;
    }
    NSString *t = [i[MPMediaItemPropertyTitle] description] ?: @"";
    NSString *a = [i[MPMediaItemPropertyArtist] description] ?: @"";
    NSString *al = [i[MPMediaItemPropertyAlbumTitle] description] ?: @"";
    NSNumber *d = i[MPMediaItemPropertyPlaybackDuration];
    NSNumber *e = i[MPNowPlayingInfoPropertyElapsedPlaybackTime];
    NSNumber *r = i[MPNowPlayingInfoPropertyPlaybackRate];

    NSString *key = [NSString stringWithFormat:@"%@|%@|%.0f", t, a, d.doubleValue];
    BOOL changed = ![key isEqualToString:_key];

    _base = e.doubleValue;
    _stamp = CACurrentMediaTime();
    if (r) _rate = r.floatValue; else if (changed) _rate = 1;
    self.playing = _rate > 0.01f;
    self.duration = d.doubleValue;

    if (changed) {
        _key = key;
        self.title = t; self.artist = a; self.album = al;
        self.artwork = [self artFrom:i];
        [self post:SPDTrackChangedNotification];
    } else if (!self.artwork) {
        self.artwork = [self artFrom:i];   // Spotify hay set artwork tre
    }
    [self post:SPDStateChangedNotification];
}

- (NSTimeInterval)elapsed {
    NSTimeInterval t = _base;
    if (self.playing) t += (CACurrentMediaTime() - _stamp) * _rate;
    if (self.duration > 0) t = MIN(t, self.duration);
    return MAX(t, 0);
}

- (void)send:(uint32_t)c info:(NSDictionary *)u { if (sSend) sSend(c, u); }

- (void)togglePlayPause {
    NSTimeInterval e = [self elapsed];
    BOOL p = !self.playing;
    [self send:kCmdToggle info:nil];
    _base = e; _stamp = CACurrentMediaTime(); _rate = p ? 1 : 0; self.playing = p;
    [self post:SPDStateChangedNotification];
}

- (void)next { [self send:kCmdNext info:nil]; }
- (void)previous { [self send:kCmdPrev info:nil]; }

- (void)seekTo:(NSTimeInterval)t {
    t = MAX(0, self.duration > 1 ? MIN(t, self.duration - 1) : t);
    [self send:kCmdSeek info:@{ @"kMRMediaRemoteOptionPlaybackPosition": @(t) }];
    _base = t; _stamp = CACurrentMediaTime();
    [self post:SPDStateChangedNotification];
}
@end

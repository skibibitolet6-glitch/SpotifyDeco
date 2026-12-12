#import "SPDMedia.h"
#import <MediaPlayer/MediaPlayer.h>
#import <QuartzCore/QuartzCore.h>
#import <dlfcn.h>

NSString *const SPDTrackChangedNotification = @"SPDTrackChanged";
NSString *const SPDStateChangedNotification = @"SPDStateChanged";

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
    MPMediaItemArtwork *m = a;
    UIImage *img = nil;
    CGSize bs = m.bounds.size;
    if (bs.width > 1 && bs.height > 1) img = [m imageWithSize:bs];
    if (!img) img = [m imageWithSize:CGSizeMake(300, 300)];
    return img;
}

// Neu Spotify khong cung cap artwork qua NowPlaying -> tim anh bia qua iTunes Search (chi 1 request / bai).
- (void)scheduleArtFallback:(NSString *)key {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (![self->_key isEqualToString:key] || self.artwork || !self.title.length) return;
        [self fetchArt:key];
    });
}

- (void)fetchArt:(NSString *)key {
    static NSURLSession *s; static dispatch_once_t o;
    dispatch_once(&o, ^{ s = [NSURLSession sessionWithConfiguration:[NSURLSessionConfiguration ephemeralSessionConfiguration]]; });
    NSURLComponents *c = [NSURLComponents componentsWithString:@"https://itunes.apple.com/search"];
    c.queryItems = @[ [NSURLQueryItem queryItemWithName:@"term" value:[NSString stringWithFormat:@"%@ %@", self.artist, self.title]],
                      [NSURLQueryItem queryItemWithName:@"media" value:@"music"],
                      [NSURLQueryItem queryItemWithName:@"entity" value:@"song"],
                      [NSURLQueryItem queryItemWithName:@"limit" value:@"1"] ];
    [[s dataTaskWithURL:c.URL completionHandler:^(NSData *d, NSURLResponse *r, NSError *e) {
        if (!d.length) return;
        id j = [NSJSONSerialization JSONObjectWithData:d options:0 error:nil];
        NSArray *res = [j isKindOfClass:[NSDictionary class]] ? j[@"results"] : nil;
        NSString *u = nil;
        if ([res isKindOfClass:[NSArray class]]) {
            for (id o in res) {
                if ([o isKindOfClass:[NSDictionary class]] && [o[@"artworkUrl100"] isKindOfClass:[NSString class]]) { u = o[@"artworkUrl100"]; break; }
            }
        }
        if (!u) return;
        u = [u stringByReplacingOccurrencesOfString:@"100x100" withString:@"600x600"];
        NSURL *url = [NSURL URLWithString:u];
        if (!url) return;
        [[s dataTaskWithURL:url completionHandler:^(NSData *d2, NSURLResponse *r2, NSError *e2) {
            UIImage *img = d2.length ? [UIImage imageWithData:d2] : nil;
            if (!img) return;
            dispatch_async(dispatch_get_main_queue(), ^{
                if ([self->_key isEqualToString:key] && !self.artwork) {
                    self.artwork = img;
                    [self post:SPDStateChangedNotification];
                }
            });
        }] resume];
    }] resume];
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
        if (!self.artwork) [self scheduleArtFallback:key];
        [self post:SPDTrackChangedNotification];
    } else if (!self.artwork) {
        self.artwork = [self artFrom:i];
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

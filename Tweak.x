// SpotifyDeco - entry point.
// Chi hook API public (MPNowPlayingInfoCenter) nen khong phu thuoc class private cua Spotify.
#import <MediaPlayer/MediaPlayer.h>
#import "SPDMedia.h"
#import "SPDOverlay.h"

%hook MPNowPlayingInfoCenter
- (void)setNowPlayingInfo:(NSDictionary *)info {
    %orig;
    [[SPDMedia shared] updateWithInfo:info];
}
%end

%ctor {
    @autoreleasepool {
        NSBundle *b = [NSBundle mainBundle];
        if (![[b bundleIdentifier] isEqualToString:@"com.spotify.client"]) return;
        NSString *v = [b objectForInfoDictionaryKey:@"CFBundleShortVersionString"];
        if (![v isEqualToString:@"8.4.26"]) NSLog(@"[SpotifyDeco] built for 8.4.26, running on %@", v);
        %init;
        [SPDOverlay bootstrap];
    }
}

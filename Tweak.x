// SpotifyDeco - entry point.
#import <MediaPlayer/MediaPlayer.h>
#import "SPDMedia.h"
#import "SPDOverlay.h"

%hook MPNowPlayingInfoCenter
- (void)setNowPlayingInfo:(NSDictionary *)info {
    %orig;
    [[SPDMedia shared] updateWithInfo:info];
}
%end

// Tu dong mo overlay khi man hinh Now Playing cua Spotify xuat hien (khop theo ten class).
%hook UIViewController
- (void)viewDidAppear:(BOOL)animated {
    %orig;
    [SPDOverlay noteController:self appeared:YES];
}
- (void)viewDidDisappear:(BOOL)animated {
    %orig;
    [SPDOverlay noteController:self appeared:NO];
}
%end

%ctor {
    @autoreleasepool {
        NSBundle *b = [NSBundle mainBundle];
        if (![[b bundleIdentifier] isEqualToString:@"com.spotify.client"]) return;
        %init;
        [SPDOverlay bootstrap];
    }
}

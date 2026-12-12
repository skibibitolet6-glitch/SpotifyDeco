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

// Theo doi cac VC cua man hinh Now Playing (SPTNowPlaying*) de tu mo overlay + lay anh bia co san.
%hook UIViewController
- (void)viewDidLoad {
    %orig;
    [SPDOverlay noteController:self appeared:YES];
}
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

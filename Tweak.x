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

// Su kien vong doi VC: 0 load, 1 willAppear, 2 didAppear, 3 willDisappear, 4 didDisappear
%hook UIViewController
- (void)viewDidLoad { %orig; [SPDOverlay controller:self event:0]; }
- (void)viewWillAppear:(BOOL)a { %orig; [SPDOverlay controller:self event:1]; }
- (void)viewDidAppear:(BOOL)a { %orig; [SPDOverlay controller:self event:2]; }
- (void)viewWillDisappear:(BOOL)a { %orig; [SPDOverlay controller:self event:3]; }
- (void)viewDidDisappear:(BOOL)a { %orig; [SPDOverlay controller:self event:4]; }
%end

%ctor {
    @autoreleasepool {
        NSBundle *b = [NSBundle mainBundle];
        if (![[b bundleIdentifier] isEqualToString:@"com.spotify.client"]) return;
        %init;
        [SPDOverlay bootstrap];
    }
}

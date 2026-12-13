// Spitide - entry point.
#import <MediaPlayer/MediaPlayer.h>
#import "SPDBranding.h"
#import "SPDMedia.h"
#import "SPDOverlay.h"
#import "SPDTools.h"
#import "SPDPrefs.h"
#import "SPDSBMini.h"

%group Spotify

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

%end

%ctor {
    @autoreleasepool {
        NSBundle *b = [NSBundle mainBundle];
        NSString *bid = [b bundleIdentifier];

        // SpringBoard: chi chay Mini lyrics noi tren man hinh (khong hook gi)
        if ([bid isEqualToString:@"com.apple.springboard"]) {
            [SPDSBMini bootstrap];
            return;
        }
        if (![bid isEqualToString:@"com.spotify.client"]) return;

        // Chi kich hoat tren dung Spotify 8.4.26 (tranh crash neu cai nham ban khac)
        NSString *v = [b objectForInfoDictionaryKey:@"CFBundleShortVersionString"];
        if (![v hasPrefix:SPD_TARGET_VERSION]) {
            NSLog(@"[%@] disabled: built for Spotify %@, found %@", SPD_NAME, SPD_TARGET_VERSION, v);
            return;
        }
        %init(Spotify);
        [SPDOverlay bootstrap];
        [SPDTools bootstrap];
        [SPDPrefs publish];   // bao cho SpringBoard cai dat hien tai (Mini lyrics)
    }
}

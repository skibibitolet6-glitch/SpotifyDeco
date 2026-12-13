#import <UIKit/UIKit.h>

// Do toan bo class/view/VC lien quan Now Playing + Settings cua Spotify va ghi ra
// <Documents cua Spotify>/SpotifyDeco-dump.txt. Tra ve duong dan file.
@interface SPDDump : NSObject
+ (NSString *)dumpWithContainer:(UIViewController *)container;
@end

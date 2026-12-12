#import <UIKit/UIKit.h>

@interface SPDOverlay : NSObject
+ (void)bootstrap;
+ (void)noteController:(UIViewController *)vc appeared:(BOOL)appeared;
+ (void)closePlayer;
@end

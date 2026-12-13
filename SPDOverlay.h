#import <UIKit/UIKit.h>

@interface SPDOverlay : NSObject
+ (void)bootstrap;
// event: 0 load, 1 willAppear, 2 didAppear, 3 willDisappear, 4 didDisappear
+ (void)controller:(UIViewController *)vc event:(int)event;
+ (void)showSettings;
+ (UIWindow *)hostWindow;
+ (UIViewController *)currentPlayer;
@end

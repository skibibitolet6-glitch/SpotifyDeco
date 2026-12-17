#import <UIKit/UIKit.h>

@interface SPDOverlay : NSObject
+ (void)bootstrap;
// event: 0 load, 1 willAppear, 2 didAppear, 3 willDisappear, 4 didDisappear
+ (void)controller:(UIViewController *)vc event:(int)event;
+ (UIWindow *)hostWindow;
+ (UIViewController *)currentPlayer;
+ (BOOL)panelVisible;
+ (void)closeAndLeave;
+ (void)userToggle;                       // mo/dong man hinh loi bai hat
+ (void)openSettings:(UIButton *)sender;  // mo trang cai dat Spitide
+ (BOOL)bgEnabled;                        // nen tuy chinh dang bat
+ (void)refreshShell;                     // cap nhat khung Desktop ngay
@end

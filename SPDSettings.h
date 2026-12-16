#import <UIKit/UIKit.h>

// Trang co khung chung. Chay trong UINavigationController rieng (hien dang modal toan man hinh),
// dung thanh dieu huong native voi nut quay lai.
@interface SPDPageViewController : UIViewController
@property (nonatomic, strong) UITableView *table;
- (NSString *)pageTitleText;
- (void)goBack;
@end

// Trang cai dat chinh (mo tu dong "Spitide" trong Settings cua Spotify)
@interface SPDSettingsViewController : SPDPageViewController
+ (void)presentFromViewController:(UIViewController *)top;
@end

// Chon mau
@interface SPDColorViewController : SPDPageViewController
@property (nonatomic, copy) NSString *key;
@property (nonatomic, copy) NSString *heading;
@end

// Danh sach bookmark
@interface SPDBookmarksViewController : SPDPageViewController
@end

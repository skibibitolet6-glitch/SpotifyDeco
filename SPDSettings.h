#import <UIKit/UIKit.h>

// Trang co khung chung (thanh tren + nut quay lai, an navigation bar cua Spotify)
@interface SPDPageViewController : UIViewController
@property (nonatomic, strong) UITableView *table;
- (NSString *)pageTitleText;
@end

// Trang cai dat native, duoc push vao navigation cua Spotify (RootSettingsViewController)
@interface SPDSettingsViewController : SPDPageViewController
@end

// Chon mau (chu / nut / thanh keo / loi dang hat)
@interface SPDColorViewController : SPDPageViewController
@property (nonatomic, copy) NSString *key;
@property (nonatomic, copy) NSString *heading;
@end

// Danh sach bookmark
@interface SPDBookmarksViewController : SPDPageViewController
@end

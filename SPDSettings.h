#import <UIKit/UIKit.h>

// Trang co khung chung (thanh tren + nut quay lai, an navigation bar cua Spotify)
@interface SPDPageViewController : UIViewController
@property (nonatomic, strong) UITableView *table;
- (NSString *)pageTitleText;
@end

// Trang cai dat native, duoc push vao navigation cua Spotify (RootSettingsViewController)
@interface SPDSettingsViewController : SPDPageViewController
@end

// Danh sach bookmark (kieu Bookmark cua Spicetify)
@interface SPDBookmarksViewController : SPDPageViewController
@end

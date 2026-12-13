#import "SPDSettings.h"
#import "SPDBranding.h"
#import "SPDPrefs.h"
#import "SPDDump.h"
#import "SPDOverlay.h"
#import "SPDTheme.h"
#import "SPDTools.h"
#import "SPDMedia.h"

#define SPD_GREEN [UIColor colorWithRed:0.12 green:0.73 blue:0.33 alpha:1]
#define SPD_BG    [UIColor colorWithWhite:.07 alpha:1]

static NSString *SPDTimeStr(NSTimeInterval t) {
    int s = (int)MAX(t, 0);
    return [NSString stringWithFormat:@"%d:%02d", s / 60, s % 60];
}

#pragma mark - Base page

@implementation SPDPageViewController {
    UIView *_bar;
    UILabel *_titleL;
    UIButton *_backB;
    BOOL _prevHidden;
}

- (NSString *)pageTitleText { return SPD_NAME; }

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = [self pageTitleText];
    self.view.backgroundColor = SPD_BG;

    _table = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStyleGrouped];
    _table.backgroundColor = SPD_BG;
    _table.separatorColor = [UIColor colorWithWhite:1 alpha:.08];
    _table.dataSource = (id)self; _table.delegate = (id)self;
    [self.view addSubview:_table];

    _bar = [UIView new];
    _bar.backgroundColor = SPD_BG;
    [self.view addSubview:_bar];
    _backB = [UIButton buttonWithType:UIButtonTypeCustom];
    [_backB setTitle:@"\u2039" forState:UIControlStateNormal];
    _backB.titleLabel.font = [UIFont systemFontOfSize:40];
    [_backB setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    [_backB addTarget:self action:@selector(goBack) forControlEvents:UIControlEventTouchUpInside];
    [_bar addSubview:_backB];
    _titleL = [UILabel new];
    _titleL.text = [self pageTitleText];
    _titleL.textAlignment = NSTextAlignmentCenter;
    _titleL.font = [UIFont boldSystemFontOfSize:17];
    _titleL.textColor = [UIColor whiteColor];
    [_bar addSubview:_titleL];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGFloat W = self.view.bounds.size.width, H = self.view.bounds.size.height;
    _bar.frame = CGRectMake(0, 0, W, 64);
    _backB.frame = CGRectMake(8, 18, 52, 46);
    _titleL.frame = CGRectMake(70, 20, W - 140, 44);
    _table.frame = CGRectMake(0, 64, W, H - 64);
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    _prevHidden = self.navigationController.navigationBarHidden;
    [self.navigationController setNavigationBarHidden:YES animated:NO];
    [_table reloadData];
}
- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    [self.navigationController setNavigationBarHidden:_prevHidden animated:NO];
}
- (UIStatusBarStyle)preferredStatusBarStyle { return UIStatusBarStyleLightContent; }

- (void)goBack {
    if (self.navigationController.viewControllers.count > 1) [self.navigationController popViewControllerAnimated:YES];
    else [self dismissViewControllerAnimated:YES completion:nil];
}

- (void)tableView:(UITableView *)t willDisplayCell:(UITableViewCell *)c forRowAtIndexPath:(NSIndexPath *)ip {
    c.backgroundColor = [UIColor colorWithWhite:.12 alpha:1];
    c.textLabel.textColor = [UIColor whiteColor];
    c.detailTextLabel.textColor = [UIColor colorWithWhite:.65 alpha:1];
}
- (void)tableView:(UITableView *)t willDisplayHeaderView:(UIView *)v forSection:(NSInteger)s {
    ((UITableViewHeaderFooterView *)v).textLabel.textColor = SPD_GREEN;
}
- (void)tableView:(UITableView *)t willDisplayFooterView:(UIView *)v forSection:(NSInteger)s {
    ((UITableViewHeaderFooterView *)v).textLabel.textColor = [UIColor colorWithWhite:.5 alpha:1];
}
@end

#pragma mark - Settings

enum { SecLyr, SecUI, SecTheme, SecTools, SecDiag, SecCount };

static NSString *KeyForTag(NSInteger tag) {
    switch (tag) {
        case SecUI * 100 + 0: return SPD_K_AUTO;
        case SecUI * 100 + 1: return SPD_K_AMBIENT;
        case SecUI * 100 + 2: return SPD_K_MOTION;
        case SecUI * 100 + 3: return SPD_K_HANDLE;
        case SecUI * 100 + 4: return SPD_K_MINI;
        case SecLyr * 100 + 3: return SPD_K_NETEASE;
        case SecTools * 100 + 0: return SPD_K_TRASH;
        case SecTools * 100 + 3: return SPD_K_KEYS;
    }
    return nil;
}

@interface SPDSettingsViewController () <UITableViewDataSource, UITableViewDelegate>
@end

@implementation SPDSettingsViewController {
    NSString *_msg;
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)t { return SecCount; }
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s {
    switch (s) {
        case SecLyr: return 4;
        case SecUI: return 5;
        case SecTheme: return [SPDTheme names].count;
        case SecTools: return 5;
        default: return 1;
    }
}
- (NSString *)tableView:(UITableView *)t titleForHeaderInSection:(NSInteger)s {
    return @[ @"LỜI BÀI HÁT", @"GIAO DIỆN", @"BẢNG MÀU", @"CÔNG CỤ (KIỂU SPICETIFY)", @"CHẨN ĐOÁN" ][s];
}
- (NSString *)tableView:(UITableView *)t titleForFooterInSection:(NSInteger)s {
    switch (s) {
        case SecLyr: return @"Từng câu: chỉ hiện câu hiện tại. Tích lũy: câu đã hát hiện dần và giữ sáng. Danh sách: toàn bộ lời. Từng chữ: như tích lũy nhưng chữ hiện dần theo nhịp hát. Nguồn lời: LRCLIB, dự phòng Netease.";
        case SecUI: return @"Màu nền theo ảnh bìa chỉ áp dụng khi Bảng màu = Tự động. Nền chuyển động dùng thêm GPU, tắt nếu máy bị giật. Mini lyrics: dòng lời nhỏ nổi trên mọi màn hình Spotify (kéo để di chuyển).";
        case SecTheme: return [NSString stringWithFormat:@"Tùy chỉnh: tạo Documents/%@-theme.ini (Filza → dữ liệu app Spotify) với các dòng top=, bottom=, blob1=, blob2=, blob3=, accent= (mã hex, ví dụ top=1a1a2e).", SPD_NAME];
        case SecTools: return @"Phím tắt (bàn phím ngoài, khi mở trình phát): Space phát/dừng · ←/→ lùi/tiến 5 giây · ⌘←/⌘→ bài trước/sau · L đổi chế độ lời · B bookmark · T thùng rác · [ ] điểm A/B của loop · Esc thoát. Nút Rác: giữ lâu = chặn cả nghệ sĩ.";
        default: return [NSString stringWithFormat:@"Ghi ra Documents/%@-dump.txt (Filza → dữ liệu app Spotify) để gửi cho dev. %@ là dự án độc lập, không liên kết với Spotify AB.", SPD_NAME, SPD_NAME];
    }
}

- (UISwitch *)sw:(NSString *)key tag:(NSInteger)tag {
    UISwitch *sw = [UISwitch new];
    sw.on = [SPDPrefs boolForKey:key];
    sw.tag = tag;
    sw.onTintColor = SPD_GREEN;
    [sw addTarget:self action:@selector(swChanged:) forControlEvents:UIControlEventValueChanged];
    return sw;
}

- (UIStepper *)stepper:(double)min max:(double)max step:(double)step value:(double)v sel:(SEL)sel {
    UIStepper *st = [UIStepper new];
    st.minimumValue = min; st.maximumValue = max; st.stepValue = step; st.value = v;
    st.tintColor = SPD_GREEN;
    [st addTarget:self action:sel forControlEvents:UIControlEventValueChanged];
    return st;
}

- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)ip {
    UITableViewCell *c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:nil];
    c.selectionStyle = UITableViewCellSelectionStyleNone;
    NSInteger tag = ip.section * 100 + ip.row;
    switch (ip.section) {
        case SecLyr:
            if (ip.row == 0) {
                c.textLabel.text = @"Chế độ";
                UISegmentedControl *sg = [[UISegmentedControl alloc] initWithItems:@[ @"Từng câu", @"Tích lũy", @"Danh sách", @"Từng chữ" ]];
                sg.frame = CGRectMake(0, 0, MIN(360, t.bounds.size.width - 140), 30);
                sg.selectedSegmentIndex = [SPDPrefs mode];
                sg.tintColor = SPD_GREEN;
                [sg addTarget:self action:@selector(segMode:) forControlEvents:UIControlEventValueChanged];
                c.accessoryView = sg;
            } else if (ip.row == 1) {
                c.textLabel.text = @"Cỡ chữ";
                c.detailTextLabel.text = [NSString stringWithFormat:@"%d pt", (int)[SPDPrefs fontSize]];
                c.accessoryView = [self stepper:20 max:52 step:2 value:[SPDPrefs fontSize] sel:@selector(stepFont:)];
            } else if (ip.row == 2) {
                c.textLabel.text = @"Lệch thời gian lời";
                c.detailTextLabel.text = [NSString stringWithFormat:@"%+d ms", (int)[SPDPrefs offsetMs]];
                c.accessoryView = [self stepper:-3000 max:3000 step:100 value:[SPDPrefs offsetMs] sel:@selector(stepOffset:)];
            } else {
                c.textLabel.text = @"Dùng Netease khi LRCLIB không có";
                c.accessoryView = [self sw:SPD_K_NETEASE tag:tag];
            }
            break;
        case SecUI: {
            NSArray *titles = @[ @"Tự mở khi vào Now Playing", @"Màu nền theo ảnh bìa", @"Nền chuyển động nhẹ", @"Hiện nút ♪ nổi", @"Mini lyrics trên mọi màn hình" ];
            c.textLabel.text = titles[ip.row];
            c.accessoryView = [self sw:KeyForTag(tag) tag:tag];
            break;
        }
        case SecTheme:
            c.textLabel.text = [SPDTheme names][ip.row];
            c.selectionStyle = UITableViewCellSelectionStyleGray;
            c.accessoryType = (ip.row == [SPDPrefs intForKey:SPD_K_SCHEME]) ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
            c.tintColor = SPD_GREEN;
            break;
        case SecTools:
            if (ip.row == 0) {
                c.textLabel.text = @"Thùng rác (tự bỏ qua bài/nghệ sĩ)";
                c.accessoryView = [self sw:SPD_K_TRASH tag:tag];
            } else if (ip.row == 1) {
                c.selectionStyle = UITableViewCellSelectionStyleGray;
                c.textLabel.text = @"Xoá thùng rác";
                c.detailTextLabel.text = [NSString stringWithFormat:@"%d bài · %d nghệ sĩ", (int)[SPDTools trashTrackCount], (int)[SPDTools trashArtistCount]];
            } else if (ip.row == 2) {
                c.selectionStyle = UITableViewCellSelectionStyleGray;
                c.textLabel.text = @"Bookmark";
                c.detailTextLabel.text = [NSString stringWithFormat:@"%d", (int)[SPDTools bookmarks].count];
                c.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
            } else if (ip.row == 3) {
                c.textLabel.text = @"Phím tắt (bàn phím ngoài)";
                c.accessoryView = [self sw:SPD_K_KEYS tag:tag];
            } else {
                c.textLabel.text = @"Loop A–B";
                c.detailTextLabel.text = @"nút A, B trong trình phát";
            }
            break;
        default:
            c.selectionStyle = UITableViewCellSelectionStyleGray;
            c.textLabel.text = @"Ghi dump class/view Spotify";
            c.detailTextLabel.text = _msg;
    }
    return c;
}

- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)ip {
    [t deselectRowAtIndexPath:ip animated:YES];
    if (ip.section == SecTheme) {
        [SPDPrefs setInt:ip.row forKey:SPD_K_SCHEME];
        [t reloadData];
    } else if (ip.section == SecTools && ip.row == 1) {
        UIAlertController *ac = [UIAlertController alertControllerWithTitle:@"Xoá thùng rác?" message:@"Các bài/nghệ sĩ đã ném sẽ phát lại bình thường." preferredStyle:UIAlertControllerStyleAlert];
        [ac addAction:[UIAlertAction actionWithTitle:@"Huỷ" style:UIAlertActionStyleCancel handler:nil]];
        [ac addAction:[UIAlertAction actionWithTitle:@"Xoá" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *a) {
            [SPDTools clearTrash]; [self.table reloadData];
        }]];
        [self presentViewController:ac animated:YES completion:nil];
    } else if (ip.section == SecTools && ip.row == 2) {
        [self.navigationController pushViewController:[SPDBookmarksViewController new] animated:YES];
    } else if (ip.section == SecDiag) {
        [SPDDump dumpWithContainer:[SPDOverlay currentPlayer]];
        _msg = @"Đã ghi ✓";
        [t cellForRowAtIndexPath:ip].detailTextLabel.text = _msg;
    }
}

- (void)segMode:(UISegmentedControl *)s { [SPDPrefs setInt:s.selectedSegmentIndex forKey:SPD_K_MODE]; }
- (void)stepFont:(UIStepper *)s {
    [SPDPrefs setInt:(NSInteger)s.value forKey:SPD_K_FONT];
    [self.table cellForRowAtIndexPath:[NSIndexPath indexPathForRow:1 inSection:SecLyr]].detailTextLabel.text = [NSString stringWithFormat:@"%d pt", (int)s.value];
}
- (void)stepOffset:(UIStepper *)s {
    [SPDPrefs setInt:(NSInteger)s.value forKey:SPD_K_OFFSET];
    [self.table cellForRowAtIndexPath:[NSIndexPath indexPathForRow:2 inSection:SecLyr]].detailTextLabel.text = [NSString stringWithFormat:@"%+d ms", (int)s.value];
}
- (void)swChanged:(UISwitch *)s {
    NSString *k = KeyForTag(s.tag);
    if (k) [SPDPrefs setBool:s.on forKey:k];
}
@end

#pragma mark - Bookmarks

@interface SPDBookmarksViewController () <UITableViewDataSource, UITableViewDelegate>
@end

@implementation SPDBookmarksViewController {
    NSArray *_items;
}

- (NSString *)pageTitleText { return @"Bookmark"; }
- (void)viewWillAppear:(BOOL)animated { _items = [SPDTools bookmarks]; [super viewWillAppear:animated]; }

- (NSInteger)numberOfSectionsInTableView:(UITableView *)t { return 1; }
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s { return MAX(1, (NSInteger)_items.count); }
- (NSString *)tableView:(UITableView *)t titleForFooterInSection:(NSInteger)s {
    return @"Chạm một dòng: nếu bài đó đang phát thì tua tới mốc đã lưu. Vuốt để xoá. (Spotify bản iOS không cho tweak mở bài theo link, nên phải tự phát bài trước.)";
}

- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)ip {
    UITableViewCell *c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:nil];
    if (!_items.count) {
        c.textLabel.text = @"Chưa có bookmark. Bấm \"Lưu\" trong trình phát.";
        c.selectionStyle = UITableViewCellSelectionStyleNone;
        return c;
    }
    NSDictionary *d = _items[ip.row];
    c.textLabel.text = d[@"t"];
    c.detailTextLabel.text = [NSString stringWithFormat:@"%@ · %@", d[@"a"], SPDTimeStr([d[@"p"] doubleValue])];
    c.selectionStyle = UITableViewCellSelectionStyleGray;
    return c;
}

- (BOOL)tableView:(UITableView *)t canEditRowAtIndexPath:(NSIndexPath *)ip { return _items.count > 0; }
- (void)tableView:(UITableView *)t commitEditingStyle:(UITableViewCellEditingStyle)st forRowAtIndexPath:(NSIndexPath *)ip {
    if (st != UITableViewCellEditingStyleDelete) return;
    [SPDTools removeBookmarkAtIndex:ip.row];
    _items = [SPDTools bookmarks];
    [t reloadData];
}

- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)ip {
    [t deselectRowAtIndexPath:ip animated:YES];
    if (!_items.count) return;
    NSDictionary *d = _items[ip.row];
    SPDMedia *m = [SPDMedia shared];
    if ([m.title isEqualToString:d[@"t"]] && [m.artist isEqualToString:d[@"a"]]) {
        [m seekTo:[d[@"p"] doubleValue]];
        [self goBack];
    } else {
        UIAlertController *ac = [UIAlertController alertControllerWithTitle:@"Chưa phát bài này" message:@"Hãy phát bài đó trước, rồi chạm lại bookmark để tua tới mốc đã lưu." preferredStyle:UIAlertControllerStyleAlert];
        [ac addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
        [self presentViewController:ac animated:YES completion:nil];
    }
}
@end

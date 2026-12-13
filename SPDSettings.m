#import "SPDSettings.h"
#import "SPDBranding.h"
#import "SPDPrefs.h"
#import "SPDDump.h"
#import "SPDOverlay.h"

#define SPD_GREEN [UIColor colorWithRed:0.12 green:0.73 blue:0.33 alpha:1]
#define SPD_BG    [UIColor colorWithWhite:.07 alpha:1]

@implementation SPDSettingsViewController {
    UIView *_bar;
    UILabel *_title;
    UIButton *_back;
    UITableView *_t;
    NSString *_msg;
    BOOL _prevHidden;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = SPD_NAME;
    self.view.backgroundColor = SPD_BG;

    _t = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStyleGrouped];
    _t.backgroundColor = SPD_BG;
    _t.separatorColor = [UIColor colorWithWhite:1 alpha:.08];
    _t.dataSource = self; _t.delegate = self;
    [self.view addSubview:_t];

    _bar = [UIView new];
    _bar.backgroundColor = SPD_BG;
    [self.view addSubview:_bar];
    _back = [UIButton buttonWithType:UIButtonTypeCustom];
    [_back setTitle:@"\u2039" forState:UIControlStateNormal];
    _back.titleLabel.font = [UIFont systemFontOfSize:40];
    [_back setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    [_back addTarget:self action:@selector(goBack) forControlEvents:UIControlEventTouchUpInside];
    [_bar addSubview:_back];
    _title = [UILabel new];
    _title.text = SPD_NAME;
    _title.textAlignment = NSTextAlignmentCenter;
    _title.font = [UIFont boldSystemFontOfSize:17];
    _title.textColor = [UIColor whiteColor];
    [_bar addSubview:_title];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGFloat W = self.view.bounds.size.width, H = self.view.bounds.size.height;
    _bar.frame = CGRectMake(0, 0, W, 64);
    _back.frame = CGRectMake(8, 18, 52, 46);
    _title.frame = CGRectMake(70, 20, W - 140, 44);
    _t.frame = CGRectMake(0, 64, W, H - 64);
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    _prevHidden = self.navigationController.navigationBarHidden;
    [self.navigationController setNavigationBarHidden:YES animated:NO];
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

#pragma mark Table

- (NSInteger)numberOfSectionsInTableView:(UITableView *)t { return 3; }
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s { return s == 0 ? 3 : (s == 1 ? 4 : 1); }
- (NSString *)tableView:(UITableView *)t titleForHeaderInSection:(NSInteger)s {
    return @[ @"LỜI BÀI HÁT", @"GIAO DIỆN", @"CHẨN ĐOÁN" ][s];
}
- (NSString *)tableView:(UITableView *)t titleForFooterInSection:(NSInteger)s {
    if (s == 0) return @"Từng câu: chỉ hiện câu hiện tại. Tích lũy: câu nào đã hát thì hiện dần và giữ sáng. Danh sách: toàn bộ lời, dòng hiện tại sáng. Từng chữ: như tích lũy nhưng chữ hiện dần theo nhịp hát.";
    if (s == 1) return @"Nền chuyển động dùng thêm GPU, tắt đi nếu máy bị giật.";
    return [NSString stringWithFormat:@"Ghi ra Documents/%@-dump.txt (Filza → dữ liệu app Spotify) để gửi cho dev tùy biến sâu hơn. %@ là dự án độc lập, không liên kết với Spotify AB.", SPD_NAME, SPD_NAME];
}

- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)ip {
    UITableViewCell *c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:nil];
    c.selectionStyle = UITableViewCellSelectionStyleNone;
    if (ip.section == 0) {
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
            UIStepper *st = [UIStepper new];
            st.minimumValue = 20; st.maximumValue = 52; st.stepValue = 2; st.value = [SPDPrefs fontSize];
            st.tintColor = SPD_GREEN;
            [st addTarget:self action:@selector(stepFont:) forControlEvents:UIControlEventValueChanged];
            c.accessoryView = st;
        } else {
            c.textLabel.text = @"Lệch thời gian lời";
            c.detailTextLabel.text = [NSString stringWithFormat:@"%+d ms", (int)[SPDPrefs offsetMs]];
            UIStepper *st = [UIStepper new];
            st.minimumValue = -3000; st.maximumValue = 3000; st.stepValue = 100; st.value = [SPDPrefs offsetMs];
            st.tintColor = SPD_GREEN;
            [st addTarget:self action:@selector(stepOffset:) forControlEvents:UIControlEventValueChanged];
            c.accessoryView = st;
        }
    } else if (ip.section == 1) {
        NSArray *titles = @[ @"Tự mở khi vào Now Playing", @"Màu nền theo ảnh bìa", @"Nền chuyển động nhẹ", @"Hiện nút ♪ nổi" ];
        NSArray *keys = @[ SPD_K_AUTO, SPD_K_AMBIENT, SPD_K_MOTION, SPD_K_HANDLE ];
        c.textLabel.text = titles[ip.row];
        UISwitch *sw = [UISwitch new];
        sw.on = [SPDPrefs boolForKey:keys[ip.row]];
        sw.tag = ip.row;
        sw.onTintColor = SPD_GREEN;
        [sw addTarget:self action:@selector(sw:) forControlEvents:UIControlEventValueChanged];
        c.accessoryView = sw;
    } else {
        c.selectionStyle = UITableViewCellSelectionStyleGray;
        c.textLabel.text = @"Ghi dump class/view Spotify";
        c.detailTextLabel.text = _msg;
    }
    return c;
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

- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)ip {
    [t deselectRowAtIndexPath:ip animated:YES];
    if (ip.section == 2) {
        [SPDDump dumpWithContainer:[SPDOverlay currentPlayer]];
        _msg = @"Đã ghi ✓";
        [t cellForRowAtIndexPath:ip].detailTextLabel.text = _msg;
    }
}

#pragma mark Actions

- (void)segMode:(UISegmentedControl *)s { [SPDPrefs setInt:s.selectedSegmentIndex forKey:SPD_K_MODE]; }
- (void)stepFont:(UIStepper *)s {
    [SPDPrefs setInt:(NSInteger)s.value forKey:SPD_K_FONT];
    [_t cellForRowAtIndexPath:[NSIndexPath indexPathForRow:1 inSection:0]].detailTextLabel.text = [NSString stringWithFormat:@"%d pt", (int)s.value];
}
- (void)stepOffset:(UIStepper *)s {
    [SPDPrefs setInt:(NSInteger)s.value forKey:SPD_K_OFFSET];
    [_t cellForRowAtIndexPath:[NSIndexPath indexPathForRow:2 inSection:0]].detailTextLabel.text = [NSString stringWithFormat:@"%+d ms", (int)s.value];
}
- (void)sw:(UISwitch *)s {
    NSArray *keys = @[ SPD_K_AUTO, SPD_K_AMBIENT, SPD_K_MOTION, SPD_K_HANDLE ];
    [SPDPrefs setBool:s.on forKey:keys[s.tag]];
}
@end

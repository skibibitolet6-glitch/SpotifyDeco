#import "SPDSettings.h"
#import "SPDPrefs.h"
#import "SPDDump.h"
#import "SPDOverlay.h"

#define SPD_GREEN [UIColor colorWithRed:0.12 green:0.73 blue:0.33 alpha:1]

@implementation SPDSettingsView {
    UIView *_card;
    UILabel *_title;
    UIButton *_done;
    UITableView *_t;
    NSString *_msg;
}

- (instancetype)initWithFrame:(CGRect)f {
    if (!(self = [super initWithFrame:f])) return nil;
    self.backgroundColor = [UIColor colorWithWhite:0 alpha:.6];
    self.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _card = [UIView new];
    _card.backgroundColor = [UIColor colorWithWhite:.11 alpha:1];
    _card.layer.cornerRadius = 14;
    _card.clipsToBounds = YES;
    [self addSubview:_card];
    _title = [UILabel new];
    _title.text = @"SpotifyDeco — Cài đặt";
    _title.font = [UIFont boldSystemFontOfSize:17];
    _title.textColor = [UIColor whiteColor];
    [_card addSubview:_title];
    _done = [UIButton buttonWithType:UIButtonTypeCustom];
    [_done setTitle:@"Xong" forState:UIControlStateNormal];
    [_done setTitleColor:SPD_GREEN forState:UIControlStateNormal];
    _done.titleLabel.font = [UIFont boldSystemFontOfSize:17];
    [_done addTarget:self action:@selector(close) forControlEvents:UIControlEventTouchUpInside];
    [_card addSubview:_done];
    _t = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStyleGrouped];
    _t.backgroundColor = [UIColor clearColor];
    _t.dataSource = self; _t.delegate = self;
    [_card addSubview:_t];
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat W = self.bounds.size.width, H = self.bounds.size.height;
    CGFloat cw = MIN(560, W - 40), ch = MIN(640, H - 80);
    _card.frame = CGRectMake((W - cw) / 2, (H - ch) / 2, cw, ch);
    _title.frame = CGRectMake(20, 10, cw - 120, 36);
    _done.frame = CGRectMake(cw - 90, 10, 80, 36);
    _t.frame = CGRectMake(0, 52, cw, ch - 52);
}

- (void)close { [self removeFromSuperview]; }

#pragma mark Table

- (NSInteger)numberOfSectionsInTableView:(UITableView *)t { return 3; }
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s { return s == 2 ? 1 : 3; }
- (NSString *)tableView:(UITableView *)t titleForHeaderInSection:(NSInteger)s {
    return @[ @"LỜI BÀI HÁT", @"GIAO DIỆN", @"CHẨN ĐOÁN" ][s];
}
- (NSString *)tableView:(UITableView *)t titleForFooterInSection:(NSInteger)s {
    if (s == 0) return @"Từng câu: chỉ hiện câu hiện tại. Tích lũy: câu nào đã hát thì hiện dần và giữ sáng. Danh sách: toàn bộ lời, dòng hiện tại sáng.";
    if (s == 1) return @"Mẹo: chạm 2 ngón 2 lần ở bất kỳ đâu trong Spotify để mở lại cài đặt này.";
    return @"Ghi ra Documents/SpotifyDeco-dump.txt (Filza → dữ liệu app Spotify). Gửi file này để tùy biến sâu hơn.";
}

- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)ip {
    UITableViewCell *c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:nil];
    c.selectionStyle = UITableViewCellSelectionStyleNone;
    if (ip.section == 0) {
        if (ip.row == 0) {
            c.textLabel.text = @"Chế độ";
            UISegmentedControl *sg = [[UISegmentedControl alloc] initWithItems:@[ @"Từng câu", @"Tích lũy", @"Danh sách" ]];
            sg.frame = CGRectMake(0, 0, 270, 30);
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
        NSArray *titles = @[ @"Tự mở khi vào Now Playing", @"Màu nền theo ảnh bìa", @"Hiện nút ♪ nổi" ];
        NSArray *keys = @[ SPD_K_AUTO, SPD_K_AMBIENT, SPD_K_HANDLE ];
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
    c.backgroundColor = [UIColor colorWithWhite:.17 alpha:1];
    c.textLabel.textColor = [UIColor whiteColor];
    c.detailTextLabel.textColor = [UIColor colorWithWhite:.65 alpha:1];
}
- (void)tableView:(UITableView *)t willDisplayHeaderView:(UIView *)v forSection:(NSInteger)s {
    ((UITableViewHeaderFooterView *)v).textLabel.textColor = [UIColor colorWithWhite:.6 alpha:1];
}
- (void)tableView:(UITableView *)t willDisplayFooterView:(UIView *)v forSection:(NSInteger)s {
    ((UITableViewHeaderFooterView *)v).textLabel.textColor = [UIColor colorWithWhite:.5 alpha:1];
}

- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)ip {
    [t deselectRowAtIndexPath:ip animated:YES];
    if (ip.section == 2) {
        [SPDDump dumpWithContainer:[SPDOverlay currentPlayer]];
        _msg = @"Đã ghi ✓";
        UITableViewCell *c = [t cellForRowAtIndexPath:ip];
        c.detailTextLabel.text = _msg;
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
    NSArray *keys = @[ SPD_K_AUTO, SPD_K_AMBIENT, SPD_K_HANDLE ];
    [SPDPrefs setBool:s.on forKey:keys[s.tag]];
}
@end

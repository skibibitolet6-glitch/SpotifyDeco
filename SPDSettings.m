#import "SPDSettings.h"
#import "SPDBranding.h"
#import "SPDPrefs.h"
#import "SPDDump.h"
#import "SPDOverlay.h"
#import "SPDTheme.h"
#import "SPDTools.h"
#import "SPDMedia.h"
#import "SPDBackground.h"

#define SPD_GREEN [UIColor colorWithRed:0.12 green:0.73 blue:0.33 alpha:1]
#define SPD_BG    [UIColor colorWithWhite:.07 alpha:1]

static NSString *SPDTimeStr(NSTimeInterval t) {
    int s = (int)MAX(t, 0);
    return [NSString stringWithFormat:@"%d:%02d", s / 60, s % 60];
}

static UIColor *RGBInt(NSInteger v) {
    return [UIColor colorWithRed:((v >> 16) & 255) / 255.0 green:((v >> 8) & 255) / 255.0 blue:(v & 255) / 255.0 alpha:1];
}

static UIView *Swatch(UIColor *c) {
    UIView *v = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 26, 26)];
    v.backgroundColor = c;
    v.layer.cornerRadius = 13;
    v.layer.borderWidth = 1;
    v.layer.borderColor = [UIColor colorWithWhite:1 alpha:.4].CGColor;
    return v;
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

enum { SecLyr, SecUI, SecColor, SecTheme, SecBG, SecTools, SecDiag, SecCount };

static NSString *KeyForTag(NSInteger tag) {
    switch (tag) {
        case SecUI * 100 + 1: return SPD_K_AUTO;
        case SecUI * 100 + 2: return SPD_K_AMBIENT;
        case SecUI * 100 + 3: return SPD_K_MOTION;
        case SecUI * 100 + 4: return SPD_K_HANDLE;
        case SecUI * 100 + 6: return SPD_K_ROUND;
        case SecUI * 100 + 7: return SPD_K_SPIN;
        case SecUI * 100 + 8: return SPD_K_ARTBG;
        case SecLyr * 100 + 3: return SPD_K_NETEASE;
        case SecBG * 100 + 0: return SPD_K_BG;
        case SecTools * 100 + 0: return SPD_K_TRASH;
        case SecTools * 100 + 3: return SPD_K_LOOP;
    }
    return nil;
}

static NSArray *ColorKeys(void) { return @[ SPD_K_CTEXT, SPD_K_CBTN, SPD_K_CSLIDER, SPD_K_CHI ]; }
static NSArray *ColorNames(void) { return @[ @"Màu chữ (tên bài, nghệ sĩ)", @"Màu nút điều khiển", @"Màu thanh kéo", @"Màu lời đang hát" ]; }

@interface SPDSettingsViewController () <UITableViewDataSource, UITableViewDelegate, UIImagePickerControllerDelegate, UINavigationControllerDelegate>
@end

@implementation SPDSettingsViewController {
    NSString *_msg;
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)t { return SecCount; }
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s {
    switch (s) {
        case SecLyr: return 4;
        case SecUI: return 9;
        case SecColor: return 4;
        case SecTheme: return [SPDTheme names].count;
        case SecBG: return 4;
        case SecTools: return 4;
        default: return 1;
    }
}
- (NSString *)tableView:(UITableView *)t titleForHeaderInSection:(NSInteger)s {
    return @[ @"LỜI BÀI HÁT", @"GIAO DIỆN", @"MÀU SẮC (CHỮ · NÚT · THANH KÉO)", @"BẢNG MÀU NỀN", @"NỀN TÙY CHỆNH (ẢNH / VIDEO)", @"CÔNG CỤ", @"CHẨN ĐOÁN" ][s];
}
- (NSString *)tableView:(UITableView *)t titleForFooterInSection:(NSInteger)s {
    switch (s) {
        case SecLyr: return @"Từng câu: chỉ hiện câu hiện tại. Tích lũy: câu đã hát hiện dần và giữ sáng. Danh sách: toàn bộ lời (Desktop: dòng càng xa càng mờ). Từng chữ: như tích lũy nhưng chữ hiện dần theo nhịp hát. Nguồn lời: LRCLIB, dự phòng Netease.";
        case SecUI: return @"Classic: bố cục gọn, có ±15s. Desktop: kiểu Spotify desktop / Full App Display — nền mờ theo ảnh bìa, ảnh + nút bên trái, lời cỡ lớn giữa màn hình. Tự động: iPad dùng Desktop, máy khác dùng Classic. Ảnh bìa tròn có viền trắng, có thể xoay khi phát. Mini lyrics nổi ở lớp hệ thống (SpringBoard), xem được cả khi thoát Spotify; \"Ngoài Spotify\" = tự ẩn khi Spotify đang mở.";
        case SecColor: return @"Áp dụng cho cả Classic và Desktop. \"Tự động\" = màu trắng mặc định.";
        case SecTheme: return [NSString stringWithFormat:@"Bảng màu chỉnh nền (khi không dùng nền ảnh/video và không phải nền mờ Desktop). Tùy chỉnh: tạo Documents/%@-theme.ini với top=, bottom=, blob1=, blob2=, blob3=, accent= (mã hex).", SPD_NAME];
        case SecBG: return [NSString stringWithFormat:@"Áp dụng cho cả hai giao diện. Video tự lặp và bị loại bỏ hoàn toàn âm thanh; nên dùng video ≤720p cho máy yếu. Hoặc chép file vào Documents/%@-bg.jpg | png | mp4 | mov bằng Filza.", SPD_NAME];
        case SecTools: return @"Thùng rác: nút Rác trong trình phát để bỏ qua bài; giữ lâu để chặn cả nghệ sĩ. Loop A–B: hiện hai nút A, B trên trình phát để lặp một đoạn (tắt mặc định để đỡ chiếm chỗ).";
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

- (UISegmentedControl *)seg:(NSArray *)items sel:(NSInteger)i width:(CGFloat)w action:(SEL)a {
    UISegmentedControl *sg = [[UISegmentedControl alloc] initWithItems:items];
    sg.frame = CGRectMake(0, 0, w, 30);
    sg.selectedSegmentIndex = i;
    sg.tintColor = SPD_GREEN;
    [sg addTarget:self action:a forControlEvents:UIControlEventValueChanged];
    return sg;
}

- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)ip {
    UITableViewCell *c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:nil];
    c.selectionStyle = UITableViewCellSelectionStyleNone;
    NSInteger tag = ip.section * 100 + ip.row;
    CGFloat tw = t.bounds.size.width;
    switch (ip.section) {
        case SecLyr:
            if (ip.row == 0) {
                c.textLabel.text = @"Chế độ";
                c.accessoryView = [self seg:@[ @"Từng câu", @"Tích lũy", @"Danh sách", @"Từng chữ" ] sel:[SPDPrefs mode] width:MIN(360, tw - 140) action:@selector(segMode:)];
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
            NSArray *titles = @[ @"Giao diện", @"Tự mở khi vào Now Playing", @"Màu nền theo ảnh bìa", @"Nền chuyển động nhẹ", @"Hiện nút ♪ nổi",
                                 @"Mini lyrics nổi", @"Ảnh bìa tròn", @"Xoay ảnh bìa khi phát", @"Nền mờ theo ảnh bìa (Desktop)" ];
            c.textLabel.text = titles[ip.row];
            if (ip.row == 0)
                c.accessoryView = [self seg:@[ @"Tự động", @"Classic", @"Desktop" ] sel:[SPDPrefs intForKey:SPD_K_UI] + 1 width:MIN(300, tw - 200) action:@selector(segUI:)];
            else if (ip.row == 5)
                c.accessoryView = [self seg:@[ @"Tắt", @"Mọi nơi", @"Ngoài Spotify" ] sel:[SPDPrefs intForKey:SPD_K_MINI] width:MIN(300, tw - 200) action:@selector(segMini:)];
            else
                c.accessoryView = [self sw:KeyForTag(tag) tag:tag];
            break;
        }
        case SecColor: {
            NSInteger v = [SPDPrefs intForKey:ColorKeys()[ip.row]];
            c.textLabel.text = ColorNames()[ip.row];
            c.detailTextLabel.text = v < 0 ? @"Tự động" : [NSString stringWithFormat:@"#%06X", (unsigned)v];
            c.accessoryView = Swatch(v < 0 ? [UIColor whiteColor] : RGBInt(v));
            c.selectionStyle = UITableViewCellSelectionStyleGray;
            break;
        }
        case SecTheme:
            c.textLabel.text = [SPDTheme names][ip.row];
            c.selectionStyle = UITableViewCellSelectionStyleGray;
            c.accessoryType = (ip.row == [SPDPrefs intForKey:SPD_K_SCHEME]) ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
            c.tintColor = SPD_GREEN;
            break;
        case SecBG:
            if (ip.row == 0) {
                c.textLabel.text = @"Dùng nền tùy chỉnh";
                c.accessoryView = [self sw:SPD_K_BG tag:tag];
            } else if (ip.row == 1) {
                c.selectionStyle = UITableViewCellSelectionStyleGray;
                c.textLabel.text = @"Chọn ảnh / video nền…";
                c.detailTextLabel.text = [SPDBackground kind] ?: @"Chưa có";
                c.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
            } else if (ip.row == 2) {
                c.selectionStyle = UITableViewCellSelectionStyleGray;
                c.textLabel.text = @"Xoá nền";
            } else {
                c.textLabel.text = @"Độ tối nền";
                c.detailTextLabel.text = [NSString stringWithFormat:@"%d%%", (int)[SPDPrefs intForKey:SPD_K_BGDIM]];
                c.accessoryView = [self stepper:0 max:80 step:10 value:[SPDPrefs intForKey:SPD_K_BGDIM] sel:@selector(stepDim:)];
            }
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
            } else {
                c.textLabel.text = @"Loop A–B (nâng cao)";
                c.accessoryView = [self sw:SPD_K_LOOP tag:tag];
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
    if (ip.section == SecColor) {
        SPDColorViewController *vc = [SPDColorViewController new];
        vc.key = ColorKeys()[ip.row];
        vc.heading = ColorNames()[ip.row];
        [self.navigationController pushViewController:vc animated:YES];
    } else if (ip.section == SecTheme) {
        [SPDPrefs setInt:ip.row forKey:SPD_K_SCHEME];
        [t reloadData];
    } else if (ip.section == SecBG && ip.row == 1) {
        [self pickBackground];
    } else if (ip.section == SecBG && ip.row == 2) {
        [SPDBackground clearFiles];
        [SPDPrefs setBool:NO forKey:SPD_K_BG];
        [SPDPrefs setInt:[SPDPrefs intForKey:SPD_K_BGVER] + 1 forKey:SPD_K_BGVER];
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

#pragma mark Background picker

- (void)pickBackground {
    BOOL allowed = [UIDevice currentDevice].systemVersion.floatValue < 10.0 ||
                   [[[NSBundle mainBundle] objectForInfoDictionaryKey:@"NSPhotoLibraryUsageDescription"] length] > 0;
    if (!allowed || ![UIImagePickerController isSourceTypeAvailable:UIImagePickerControllerSourceTypePhotoLibrary]) {
        UIAlertController *ac = [UIAlertController alertControllerWithTitle:@"Không mở được thư viện"
            message:[NSString stringWithFormat:@"Hãy chép ảnh/video vào Documents/%@-bg.jpg (hoặc .png, .mp4, .mov) bằng Filza rồi bật \"Dùng nền tùy chỉnh\".", SPD_NAME]
            preferredStyle:UIAlertControllerStyleAlert];
        [ac addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
        [self presentViewController:ac animated:YES completion:nil];
        return;
    }
    UIImagePickerController *p = [UIImagePickerController new];
    p.sourceType = UIImagePickerControllerSourceTypePhotoLibrary;
    p.mediaTypes = @[ @"public.image", @"public.movie" ];
    p.delegate = self;
    p.modalPresentationStyle = UIModalPresentationFormSheet;
    [self presentViewController:p animated:YES completion:nil];
}

- (void)imagePickerController:(UIImagePickerController *)p didFinishPickingMediaWithInfo:(NSDictionary *)info {
    NSURL *mv = info[UIImagePickerControllerMediaURL];
    UIImage *im = info[UIImagePickerControllerOriginalImage];
    BOOL ok = NO;
    if (mv) ok = [SPDBackground importMovieAtURL:mv];
    else if (im) ok = [SPDBackground importImage:im];
    if (ok) [SPDPrefs setBool:YES forKey:SPD_K_BG];
    [p dismissViewControllerAnimated:YES completion:^{ [self.table reloadData]; }];
}

- (void)imagePickerControllerDidCancel:(UIImagePickerController *)p {
    [p dismissViewControllerAnimated:YES completion:nil];
}

#pragma mark Actions

- (void)segMode:(UISegmentedControl *)s { [SPDPrefs setInt:s.selectedSegmentIndex forKey:SPD_K_MODE]; }
- (void)segMini:(UISegmentedControl *)s { [SPDPrefs setInt:s.selectedSegmentIndex forKey:SPD_K_MINI]; }
- (void)segUI:(UISegmentedControl *)s { [SPDPrefs setInt:s.selectedSegmentIndex - 1 forKey:SPD_K_UI]; }
- (void)stepFont:(UIStepper *)s {
    [SPDPrefs setInt:(NSInteger)s.value forKey:SPD_K_FONT];
    [self.table cellForRowAtIndexPath:[NSIndexPath indexPathForRow:1 inSection:SecLyr]].detailTextLabel.text = [NSString stringWithFormat:@"%d pt", (int)s.value];
}
- (void)stepOffset:(UIStepper *)s {
    [SPDPrefs setInt:(NSInteger)s.value forKey:SPD_K_OFFSET];
    [self.table cellForRowAtIndexPath:[NSIndexPath indexPathForRow:2 inSection:SecLyr]].detailTextLabel.text = [NSString stringWithFormat:@"%+d ms", (int)s.value];
}
- (void)stepDim:(UIStepper *)s {
    [SPDPrefs setInt:(NSInteger)s.value forKey:SPD_K_BGDIM];
    [self.table cellForRowAtIndexPath:[NSIndexPath indexPathForRow:3 inSection:SecBG]].detailTextLabel.text = [NSString stringWithFormat:@"%d%%", (int)s.value];
}
- (void)swChanged:(UISwitch *)s {
    NSString *k = KeyForTag(s.tag);
    if (k) [SPDPrefs setBool:s.on forKey:k];
}
@end

#pragma mark - Colour picker

static NSArray *Presets(void) {
    return @[ @[ @"Trắng", @0xFFFFFF ], @[ @"Đen", @0x000000 ], @[ @"Xám", @0x9CA3AF ], @[ @"Xanh Spotify", @0x1ED760 ],
              @[ @"Đỏ", @0xFF4D4D ], @[ @"Cam", @0xFF9F43 ], @[ @"Vàng", @0xFFD93D ], @[ @"Chanh", @0xA3E635 ],
              @[ @"Lục lam", @0x2DD4BF ], @[ @"Xanh lơ", @0x38BDF8 ], @[ @"Xanh dương", @0x3B82F6 ],
              @[ @"Tím", @0xA855F7 ], @[ @"Hồng", @0xEC4899 ] ];
}

@interface SPDColorViewController () <UITableViewDataSource, UITableViewDelegate>
@end

@implementation SPDColorViewController

- (NSString *)pageTitleText { return self.heading ?: @"Màu"; }
- (NSInteger)numberOfSectionsInTableView:(UITableView *)t { return 3; }
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s { return s == 1 ? (NSInteger)Presets().count : 1; }
- (NSString *)tableView:(UITableView *)t titleForHeaderInSection:(NSInteger)s { return @[ @"MẶC ĐỊNH", @"MÀU CÓ SẵN", @"TỰ NHẬP" ][s]; }
- (NSString *)tableView:(UITableView *)t titleForFooterInSection:(NSInteger)s {
    return s == 2 ? @"Nhập 6 ký tự hex, ví dụ FF8800." : nil;
}

- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)ip {
    NSInteger cur = [SPDPrefs intForKey:self.key];
    UITableViewCell *c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:nil];
    c.selectionStyle = UITableViewCellSelectionStyleGray;
    if (ip.section == 0) {
        c.textLabel.text = [(cur < 0 ? @"✓ " : @"") stringByAppendingString:@"Tự động (trắng)"];
        c.accessoryView = Swatch([UIColor whiteColor]);
    } else if (ip.section == 1) {
        NSArray *p = Presets()[ip.row];
        NSInteger hx = [p[1] integerValue];
        c.textLabel.text = [(cur == hx ? @"✓ " : @"") stringByAppendingString:p[0]];
        c.accessoryView = Swatch(RGBInt(hx));
    } else {
        c.textLabel.text = @"Nhập mã hex…";
        c.detailTextLabel.text = cur < 0 ? nil : [NSString stringWithFormat:@"#%06X", (unsigned)cur];
    }
    return c;
}

- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)ip {
    [t deselectRowAtIndexPath:ip animated:YES];
    if (ip.section == 0) { [SPDPrefs setInt:-1 forKey:self.key]; [t reloadData]; }
    else if (ip.section == 1) { [SPDPrefs setInt:[Presets()[ip.row][1] integerValue] forKey:self.key]; [t reloadData]; }
    else {
        UIAlertController *ac = [UIAlertController alertControllerWithTitle:@"Mã màu hex" message:nil preferredStyle:UIAlertControllerStyleAlert];
        [ac addTextFieldWithConfigurationHandler:^(UITextField *tf) {
            tf.placeholder = @"FF8800";
            tf.autocapitalizationType = UITextAutocapitalizationTypeAllCharacters;
            tf.autocorrectionType = UITextAutocorrectionTypeNo;
        }];
        [ac addAction:[UIAlertAction actionWithTitle:@"Huỷ" style:UIAlertActionStyleCancel handler:nil]];
        __weak UIAlertController *wac = ac;
        [ac addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
            NSString *s = [wac.textFields.firstObject.text stringByReplacingOccurrencesOfString:@"#" withString:@""];
            unsigned hx = 0;
            if (s.length == 6 && [[NSScanner scannerWithString:s] scanHexInt:&hx]) {
                [SPDPrefs setInt:hx forKey:self.key];
                [self.table reloadData];
            }
        }]];
        [self presentViewController:ac animated:YES completion:nil];
    }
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

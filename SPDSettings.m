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

#pragma mark - Navigation (rieng cua tweak: ten lop bat dau bang SPD de lop nen trong suot bo qua)

@interface SPDNavController : UINavigationController
@end
@implementation SPDNavController
- (UIStatusBarStyle)preferredStatusBarStyle { return UIStatusBarStyleLightContent; }
@end

#pragma mark - Base page

@implementation SPDPageViewController

- (NSString *)pageTitleText { return SPD_NAME; }

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = [self pageTitleText];
    self.view.backgroundColor = SPD_BG;
    _table = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStyleGrouped];
    _table.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _table.backgroundColor = SPD_BG;
    _table.separatorColor = [UIColor colorWithWhite:1 alpha:.08];
    _table.dataSource = (id)self; _table.delegate = (id)self;
    [self.view addSubview:_table];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    UINavigationBar *nb = self.navigationController.navigationBar;
    nb.barStyle = UIBarStyleBlack;
    nb.translucent = NO;
    nb.barTintColor = SPD_BG;
    nb.tintColor = [UIColor whiteColor];
    nb.titleTextAttributes = @{ NSForegroundColorAttributeName: [UIColor whiteColor] };
    if (self.navigationController.viewControllers.firstObject == self && !self.navigationItem.leftBarButtonItem)
        self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"Xong" style:UIBarButtonItemStyleDone target:self action:@selector(goBack)];
    [_table reloadData];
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

#pragma mark - Font picker

@interface SPDFontViewController : SPDPageViewController <UITableViewDataSource, UITableViewDelegate>
@property (nonatomic, copy) NSString *key;
@property (nonatomic, copy) NSString *heading;
@end

@implementation SPDFontViewController {
    NSArray *_fams;
}
- (NSString *)pageTitleText { return self.heading ?: @"Phông chữ"; }
- (void)viewDidLoad {
    [super viewDidLoad];
    _fams = [[UIFont familyNames] sortedArrayUsingSelector:@selector(localizedCaseInsensitiveCompare:)];
}
- (NSInteger)numberOfSectionsInTableView:(UITableView *)t { return 1; }
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s { return (NSInteger)_fams.count + 1; }
- (NSString *)tableView:(UITableView *)t titleForFooterInSection:(NSInteger)s {
    return @"Hiện mọi phông có trong máy (kể cả phông cài thêm). Phông thiếu ký tự tiếng Việt sẽ tự dùng phông hệ thống cho ký tự đó.";
}
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)ip {
    NSString *cur = [SPDPrefs stringForKey:self.key];
    UITableViewCell *c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    c.selectionStyle = UITableViewCellSelectionStyleGray;
    if (ip.row == 0) {
        c.textLabel.text = [(cur.length ? @"" : @"✓ ") stringByAppendingString:@"Hệ thống (mặc định)"];
    } else {
        NSString *fam = _fams[ip.row - 1];
        c.textLabel.text = [([cur isEqualToString:fam] ? @"✓ " : @"") stringByAppendingString:fam];
        UIFont *f = [UIFont fontWithName:[UIFont fontNamesForFamilyName:fam].firstObject size:18];
        if (f) c.textLabel.font = f;
    }
    return c;
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)ip {
    [t deselectRowAtIndexPath:ip animated:YES];
    [SPDPrefs setString:(ip.row == 0 ? @"" : _fams[ip.row - 1]) forKey:self.key];
    [t reloadData];
}
@end

#pragma mark - Settings

enum { SecLyr, SecUI, SecColor, SecFont, SecTheme, SecBG, SecTools, SecDiag, SecCount };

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
        case SecBG * 100 + 4: return SPD_K_BGALL;
        case SecTools * 100 + 0: return SPD_K_TRASH;
        case SecTools * 100 + 3: return SPD_K_LOOP;
    }
    return nil;
}

static NSArray *ColorKeys(void) {
    return @[ SPD_K_CTEXT, SPD_K_CARTIST, SPD_K_CTIME, SPD_K_CLYR, SPD_K_CHI, SPD_K_CBTN, SPD_K_CSLIDER, SPD_K_CRING ];
}
static NSArray *ColorNames(void) {
    return @[ @"Tên bài hát", @"Tên nghệ sĩ", @"Thời gian & chữ nhỏ", @"Lời bài hát (dòng thường)", @"Lời đang hát (nổi bật)",
              @"Nút điều khiển & icon", @"Thanh kéo", @"Viền ảnh bìa tròn" ];
}
static NSArray *FontKeys(void) { return @[ SPD_K_FTITLE, SPD_K_FARTIST, SPD_K_FLYR, SPD_K_FSMALL ]; }
static NSArray *FontNames(void) { return @[ @"Phông tên bài", @"Phông tên nghệ sĩ", @"Phông lời bài hát", @"Phông chữ nhỏ (thời gian, nút)" ]; }

@interface SPDSettingsViewController () <UITableViewDataSource, UITableViewDelegate, UIImagePickerControllerDelegate, UINavigationControllerDelegate>
@end

@implementation SPDSettingsViewController {
    NSString *_msg;
}

+ (void)presentFromViewController:(UIViewController *)top {
    if (!top) return;
    SPDNavController *n = [[SPDNavController alloc] initWithRootViewController:[SPDSettingsViewController new]];
    n.modalPresentationStyle = UIModalPresentationFullScreen;
    [top presentViewController:n animated:YES completion:nil];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)t { return SecCount; }
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s {
    switch (s) {
        case SecLyr: return 4;
        case SecUI: return 9;
        case SecColor: return (NSInteger)ColorKeys().count;
        case SecFont: return 6;
        case SecTheme: return [SPDTheme names].count;
        case SecBG: return 5;
        case SecTools: return 4;
        default: return 1;
    }
}
- (NSString *)tableView:(UITableView *)t titleForHeaderInSection:(NSInteger)s {
    return @[ @"LỜI BÀI HÁT", @"GIAO DIỆN", @"MÀU SẮC (MỌI THỨ)", @"PHÔNG CHỮ", @"BẢNG MÀU NỀN", @"NỀN TÙY CHỈNH (ẢNH / VIDEO)", @"CÔNG CỤ", @"CHẨN ĐOÁN" ][s];
}
- (NSString *)tableView:(UITableView *)t titleForFooterInSection:(NSInteger)s {
    switch (s) {
        case SecLyr: return @"Từng câu: chỉ hiện câu hiện tại. Tích lũy: câu đã hát hiện dần và giữ sáng. Danh sách: toàn bộ lời (Desktop: dòng càng xa càng mờ). Từng chữ: như tích lũy nhưng chữ hiện dần theo nhịp hát. Nguồn lời: LRCLIB, dự phòng Netease.";
        case SecUI: return @"Classic: bố cục gọn, có ±15s. Desktop: kiểu Spotify desktop / Full App Display — nền mờ theo ảnh bìa, ảnh + nút bên trái, lời cỡ lớn bên phải. Tự động: iPad dùng Desktop, máy khác dùng Classic. Ảnh bìa tròn có viền, có thể xoay khi phát. Mini lyrics nổi ở lớp hệ thống (SpringBoard), xem được cả khi thoát Spotify; \"Ngoài Spotify\" = tự ẩn khi Spotify đang mở.";
        case SecColor: return @"Áp dụng cho cả Classic và Desktop. \"Tự động\" = mặc định của tweak.";
        case SecFont: return @"Chọn phông có trong máy cho từng phần. Cỡ chữ \"Tự động\" = mặc định theo giao diện. Cỡ chữ lời chỉnh ở mục LỜI BÀI HÁT.";
        case SecTheme: return @"Chọn bảng màu khác \"Tự động\" sẽ thay nền mờ theo ảnh bìa (kể cả Desktop). Không áp dụng khi đang dùng nền ảnh/video. Tùy chỉnh: tạo Documents/Spitide-theme.ini với top=, bottom=, blob1=, blob2=, blob3=, accent= (mã hex).";
        case SecBG: return [NSString stringWithFormat:@"Nền nằm DƯỚI mọi thứ: bật \"Áp dụng cho toàn app\" thì các màn hình Spotify tự trong suốt để thấy nền (tắt nền xong hãy thoát/mở lại Spotify). Video tự lặp và bị loại bỏ hoàn toàn âm thanh; nên dùng video ≤720p cho máy yếu. Hoặc chép file vào Documents/%@-bg.jpg | png | mp4 | mov bằng Filza.", SPD_NAME];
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
                c.textLabel.text = @"Cỡ chữ lời";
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
        case SecFont:
            if (ip.row < 4) {
                NSString *fam = [SPDPrefs stringForKey:FontKeys()[ip.row]];
                c.textLabel.text = FontNames()[ip.row];
                c.detailTextLabel.text = fam.length ? fam : @"Hệ thống";
                c.selectionStyle = UITableViewCellSelectionStyleGray;
                c.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
            } else {
                NSInteger v = [SPDPrefs intForKey:ip.row == 4 ? SPD_K_TSIZE : SPD_K_ASIZE];
                c.textLabel.text = ip.row == 4 ? @"Cỡ chữ tên bài" : @"Cỡ chữ nghệ sĩ";
                c.detailTextLabel.text = v > 0 ? [NSString stringWithFormat:@"%d pt", (int)v] : @"Tự động";
                UIStepper *st = [self stepper:0 max:64 step:2 value:v sel:@selector(stepSize:)];
                st.tag = ip.row;
                c.accessoryView = st;
            }
            break;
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
            } else if (ip.row == 3) {
                c.textLabel.text = @"Độ tối nền";
                c.detailTextLabel.text = [NSString stringWithFormat:@"%d%%", (int)[SPDPrefs intForKey:SPD_K_BGDIM]];
                c.accessoryView = [self stepper:0 max:80 step:10 value:[SPDPrefs intForKey:SPD_K_BGDIM] sel:@selector(stepDim:)];
            } else {
                c.textLabel.text = @"Áp dụng cho toàn app";
                c.accessoryView = [self sw:SPD_K_BGALL tag:tag];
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
    } else if (ip.section == SecFont && ip.row < 4) {
        SPDFontViewController *vc = [SPDFontViewController new];
        vc.key = FontKeys()[ip.row];
        vc.heading = FontNames()[ip.row];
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
- (void)stepSize:(UIStepper *)s {
    NSString *k = s.tag == 4 ? SPD_K_TSIZE : SPD_K_ASIZE;
    NSInteger old = [SPDPrefs intForKey:k], v = (NSInteger)s.value;
    if (v > 0 && v < 16) v = old == 0 ? 16 : 0;
    s.value = v;
    [SPDPrefs setInt:v forKey:k];
    [self.table cellForRowAtIndexPath:[NSIndexPath indexPathForRow:s.tag inSection:SecFont]].detailTextLabel.text = v > 0 ? [NSString stringWithFormat:@"%d pt", (int)v] : @"Tự động";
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
- (NSString *)tableView:(UITableView *)t titleForHeaderInSection:(NSInteger)s { return @[ @"MẶC ĐỊNH", @"MÀU CÓ SẴN", @"TỰ NHẬP" ][s]; }
- (NSString *)tableView:(UITableView *)t titleForFooterInSection:(NSInteger)s {
    return s == 2 ? @"Nhập 6 ký tự hex, ví dụ FF8800." : nil;
}

- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)ip {
    NSInteger cur = [SPDPrefs intForKey:self.key];
    UITableViewCell *c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:nil];
    c.selectionStyle = UITableViewCellSelectionStyleGray;
    if (ip.section == 0) {
        c.textLabel.text = [(cur < 0 ? @"✓ " : @"") stringByAppendingString:@"Tự động (mặc định)"];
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

#import <UIKit/UIKit.h>
#import <CoreGraphics/CoreGraphics.h>

extern NSString *const SPDPrefsChangedNotification;

#define SPD_K_MODE    @"SPD_mode"      // 0 tung cau, 1 tich luy, 2 danh sach, 3 tung chu
#define SPD_K_AUTO    @"SPD_auto"      // tu mo khi vao Now Playing
#define SPD_K_AMBIENT @"SPD_ambient"   // mau nen theo anh bia (khi bang mau = Tu dong)
#define SPD_K_MOTION  @"SPD_motion"    // nen chuyen dong nhe
#define SPD_K_HANDLE  @"SPD_handle"    // hien nut noi
#define SPD_K_FONT    @"SPD_font"
#define SPD_K_OFFSET  @"SPD_offset"    // ms
#define SPD_K_DUMP    @"SPD_dump"      // tu ghi dump class/view
#define SPD_K_SCHEME  @"SPD_scheme"    // bang mau (0 = tu dong theo anh bia)
#define SPD_K_MINI    @"SPD_mini"      // Mini lyrics noi: 0 tat, 1 moi noi, 2 chi ngoai Spotify
#define SPD_K_NETEASE @"SPD_netease"   // nguon loi du phong Netease
#define SPD_K_TRASH   @"SPD_trash_on"  // thung rac
#define SPD_K_LOOP    @"SPD_loop"      // hien Loop A-B (nang cao, an mac dinh)
#define SPD_K_BG      @"SPD_bg"        // dung nen tuy chinh (anh/video)
#define SPD_K_BGDIM   @"SPD_bgdim"     // do toi nen, %
#define SPD_K_BGVER   @"SPD_bgver"     // tang khi doi file nen (de nap lai)
#define SPD_K_BGALL   @"SPD_bgall"     // nen nam duoi TOAN BO app Spotify
#define SPD_K_UI      @"SPD_ui"        // giao dien: -1 tu dong, 0 Classic, 1 Desktop
#define SPD_K_CTEXT   @"SPD_c_text"    // mau ten bai (RGB int, -1 = tu dong)
#define SPD_K_CARTIST @"SPD_c_artist"  // mau ten nghe si
#define SPD_K_CTIME   @"SPD_c_time"    // mau thoi gian + chu nho
#define SPD_K_CLYR    @"SPD_c_lyr"     // mau cac dong loi thuong
#define SPD_K_CHI     @"SPD_c_hi"      // mau loi dang hat
#define SPD_K_CBTN    @"SPD_c_btn"     // mau nut / icon
#define SPD_K_CSLIDER @"SPD_c_slider"  // mau thanh keo
#define SPD_K_CRING   @"SPD_c_ring"    // mau vien anh bia tron
#define SPD_K_FTITLE  @"SPD_f_title"   // phong (ten ho phong, rong = he thong)
#define SPD_K_FARTIST @"SPD_f_artist"
#define SPD_K_FLYR    @"SPD_f_lyr"
#define SPD_K_FSMALL  @"SPD_f_small"
#define SPD_K_TSIZE   @"SPD_t_size"    // co chu ten bai (0 = tu dong)
#define SPD_K_ASIZE   @"SPD_a_size"    // co chu nghe si (0 = tu dong)
#define SPD_K_ROUND   @"SPD_round"     // anh bia tron
#define SPD_K_SPIN    @"SPD_spin"      // anh bia tron xoay khi phat
#define SPD_K_ARTBG   @"SPD_artbg"     // Desktop: nen mo theo anh bia

typedef NS_ENUM(NSInteger, SPDLyricMode) {
    SPDLyricModeSingle = 0, SPDLyricModeStream = 1, SPDLyricModeList = 2, SPDLyricModeWord = 3
};

@interface SPDPrefs : NSObject
+ (BOOL)boolForKey:(NSString *)k;
+ (NSInteger)intForKey:(NSString *)k;
+ (void)setBool:(BOOL)v forKey:(NSString *)k;
+ (void)setInt:(NSInteger)v forKey:(NSString *)k;
+ (NSString *)stringForKey:(NSString *)k;
+ (void)setString:(NSString *)v forKey:(NSString *)k;
+ (SPDLyricMode)mode;
+ (CGFloat)fontSize;
+ (NSInteger)offsetMs;

// 0 = Classic, 1 = Desktop (tu dong: iPad -> Desktop, con lai -> Classic)
+ (NSInteger)uiStyle;
// Mau tuy chinh luu dang 0xRRGGBB; gia tri am = tu dong (tra ve fallback)
+ (UIColor *)colorForKey:(NSString *)k fallback:(UIColor *)fb;
// Phong theo ho phong da chon (rong = phong he thong)
+ (UIFont *)fontForKey:(NSString *)k size:(CGFloat)s bold:(BOOL)b;

// Dong bo sang SpringBoard (Mini lyrics noi): Spotify publish, SpringBoard subscribe
+ (void)publish;
+ (void)startSBSync:(void (^)(void))onChange;
@end

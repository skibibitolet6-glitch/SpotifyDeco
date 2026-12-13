#import <Foundation/Foundation.h>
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
#define SPD_K_BGVER   @"SPD_bgver"     // tang khi doi file nen (de panel nap lai)

typedef NS_ENUM(NSInteger, SPDLyricMode) {
    SPDLyricModeSingle = 0, SPDLyricModeStream = 1, SPDLyricModeList = 2, SPDLyricModeWord = 3
};

@interface SPDPrefs : NSObject
+ (BOOL)boolForKey:(NSString *)k;
+ (NSInteger)intForKey:(NSString *)k;
+ (void)setBool:(BOOL)v forKey:(NSString *)k;
+ (void)setInt:(NSInteger)v forKey:(NSString *)k;
+ (SPDLyricMode)mode;
+ (CGFloat)fontSize;
+ (NSInteger)offsetMs;

// Dong bo sang SpringBoard (Mini lyrics noi): Spotify publish, SpringBoard subscribe
+ (void)publish;
+ (void)startSBSync:(void (^)(void))onChange;
@end

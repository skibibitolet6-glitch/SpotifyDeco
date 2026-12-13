#import <UIKit/UIKit.h>

// Bang mau (lay y tuong tu color.ini cua cac theme Spicetify, tu dinh nghia lai)
@interface SPDScheme : NSObject
@property (nonatomic, strong) UIColor *top, *bottom, *b1, *b2, *b3, *accent;
@end

@interface SPDTheme : NSObject
// 0 = Tu dong (theo anh bia); cuoi cung = Tuy chinh (Documents/Spitide-theme.ini)
+ (NSArray *)names;
+ (SPDScheme *)schemeForIndex:(NSInteger)i;   // nil neu tu dong / file tuy chinh khong hop le
@end

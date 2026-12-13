#import <UIKit/UIKit.h>

// Nen tuy chinh cho giao dien Spitide: anh tinh hoac video (tu lap, loai bo hoan toan am thanh).
// Tep dat o Documents cua Spotify: <Ten>-bg.jpg|png|mp4|mov|m4v
@interface SPDBackground : NSObject
+ (NSString *)path;                 // tep nen hien co, hoac nil
+ (BOOL)isVideoPath:(NSString *)p;
+ (NSString *)kind;                 // @"Ảnh" / @"Video" / nil
+ (void)clearFiles;
+ (BOOL)importImage:(UIImage *)img;
+ (BOOL)importMovieAtURL:(NSURL *)url;

// Instance gan vao 1 CALayer chu (panel). Chen lop nen + lop lam toi ngay tren `below`.
- (instancetype)initWithHost:(CALayer *)host above:(CALayer *)below;
- (void)reload;                     // doc lai cai dat + tep
- (void)setFrame:(CGRect)f;
- (void)setActive:(BOOL)a;          // chay/dung video
@property (nonatomic, readonly) BOOL enabled;
@end

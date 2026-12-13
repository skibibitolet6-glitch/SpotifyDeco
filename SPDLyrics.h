#import <Foundation/Foundation.h>

@interface SPDLine : NSObject
@property (nonatomic) NSTimeInterval time;
@property (nonatomic, copy) NSString *text;
@end

@interface SPDLyrics : NSObject
+ (instancetype)shared;
// completion luon chay tren main thread. synced=NO nghia la loi thuong (khong co moc thoi gian).
// Nguon: LRCLIB (get -> search) roi Netease (du phong, bat/tat trong cai dat).
- (void)fetchTitle:(NSString *)title artist:(NSString *)artist album:(NSString *)album
          duration:(NSTimeInterval)duration
        completion:(void (^)(NSArray *lines, BOOL synced))completion;
@end

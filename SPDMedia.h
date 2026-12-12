#import <UIKit/UIKit.h>

extern NSString *const SPDTrackChangedNotification;
extern NSString *const SPDStateChangedNotification;

@interface SPDMedia : NSObject
@property (nonatomic, copy) NSString *title;
@property (nonatomic, copy) NSString *artist;
@property (nonatomic, copy) NSString *album;
@property (nonatomic) NSTimeInterval duration;
@property (nonatomic) BOOL playing;
@property (nonatomic, strong) UIImage *artwork;

+ (instancetype)shared;
- (void)updateWithInfo:(NSDictionary *)info;
- (NSTimeInterval)elapsed;
- (void)togglePlayPause;
- (void)next;
- (void)previous;
- (void)seekTo:(NSTimeInterval)t;
@end

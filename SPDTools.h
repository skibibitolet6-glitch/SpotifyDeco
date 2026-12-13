#import <UIKit/UIKit.h>

// Cong cu lay y tuong tu cac extension dung san cua Spicetify (viet lai doc lap cho iOS):
// Trash Bin, Bookmark, Loopy Loop.
extern NSString *const SPDToolsChangedNotification;

@interface SPDTools : NSObject
+ (void)bootstrap;

// Trash Bin: bai/nghe si bi nem vao thung rac se tu dong bi bo qua
+ (BOOL)isTrashed;
+ (void)trashCurrentTrack;
+ (void)trashCurrentArtist;
+ (NSInteger)trashTrackCount;
+ (NSInteger)trashArtistCount;
+ (void)clearTrash;

// Bookmark: luu bai + moc thoi gian
+ (void)bookmarkCurrent;
+ (NSArray *)bookmarks;
+ (void)removeBookmarkAtIndex:(NSInteger)i;

// Loopy Loop: lap doan A-B cua bai dang phat
+ (void)toggleLoopA;
+ (void)toggleLoopB;
+ (void)clearLoop;
+ (NSTimeInterval)loopA;   // < 0 neu chua dat
+ (NSTimeInterval)loopB;
@end

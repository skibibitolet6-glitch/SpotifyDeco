#import "SPDTools.h"
#import "SPDMedia.h"
#import "SPDPrefs.h"

NSString *const SPDToolsChangedNotification = @"SPDToolsChanged";
static NSString *const kTracks = @"SPD_trash_tracks";
static NSString *const kArtists = @"SPD_trash_artists";
static NSString *const kMarks = @"SPD_bookmarks";

static NSTimeInterval sA = -1, sB = -1;
static NSTimer *sTimer;
static NSMutableArray *sSkips;

@implementation SPDTools

+ (NSUserDefaults *)ud { return [NSUserDefaults standardUserDefaults]; }
+ (void)changed { [[NSNotificationCenter defaultCenter] postNotificationName:SPDToolsChangedNotification object:nil]; }

+ (NSString *)trackKey {
    SPDMedia *m = [SPDMedia shared];
    return [[NSString stringWithFormat:@"%@|%@", m.artist, m.title] lowercaseString];
}

+ (void)bootstrap {
    NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
    [nc addObserver:self selector:@selector(onTrack) name:SPDTrackChangedNotification object:nil];
    [nc addObserver:self selector:@selector(syncLoop) name:SPDStateChangedNotification object:nil];
}

+ (void)onTrack {
    sA = sB = -1;
    [self syncLoop];
    [self changed];
    if ([SPDPrefs boolForKey:SPD_K_TRASH] && [self isTrashed]) [self skipSoon];
}

#pragma mark Trash Bin

+ (BOOL)isTrashed {
    SPDMedia *m = [SPDMedia shared];
    if (!m.title.length) return NO;
    if ([[[self ud] arrayForKey:kTracks] containsObject:[self trackKey]]) return YES;
    return [[[self ud] arrayForKey:kArtists] containsObject:m.artist.lowercaseString];
}

// Toi da 6 lan bo qua / 8 giay de tranh vong lap khi ca danh sach deu bi nem rac
+ (void)skipSoon {
    NSDate *now = [NSDate date];
    NSMutableArray *keep = [NSMutableArray array];
    for (NSDate *d in sSkips) if ([now timeIntervalSinceDate:d] < 8) [keep addObject:d];
    sSkips = keep;
    if (sSkips.count >= 6) return;
    [sSkips addObject:now];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if ([self isTrashed]) [[SPDMedia shared] next];
    });
}

+ (void)add:(NSString *)v toKey:(NSString *)k {
    if (!v.length) return;
    NSMutableArray *a = [([[self ud] arrayForKey:k] ?: @[]) mutableCopy];
    if (![a containsObject:v]) [a addObject:v];
    [[self ud] setObject:a forKey:k];
    [self changed];
}

+ (void)trashCurrentTrack {
    if (![SPDMedia shared].title.length) return;
    [self add:[self trackKey] toKey:kTracks];
    [[SPDMedia shared] next];
}

+ (void)trashCurrentArtist {
    NSString *a = [SPDMedia shared].artist.lowercaseString;
    if (!a.length) return;
    [self add:a toKey:kArtists];
    [[SPDMedia shared] next];
}

+ (NSInteger)trashTrackCount { return [[self ud] arrayForKey:kTracks].count; }
+ (NSInteger)trashArtistCount { return [[self ud] arrayForKey:kArtists].count; }
+ (void)clearTrash {
    [[self ud] removeObjectForKey:kTracks];
    [[self ud] removeObjectForKey:kArtists];
    [self changed];
}

#pragma mark Bookmark

+ (void)bookmarkCurrent {
    SPDMedia *m = [SPDMedia shared];
    if (!m.title.length) return;
    NSMutableArray *a = [([[self ud] arrayForKey:kMarks] ?: @[]) mutableCopy];
    [a insertObject:@{ @"t": m.title, @"a": m.artist ?: @"", @"p": @([m elapsed]),
                       @"d": @([[NSDate date] timeIntervalSince1970]) } atIndex:0];
    while (a.count > 200) [a removeLastObject];
    [[self ud] setObject:a forKey:kMarks];
    [self changed];
}

+ (NSArray *)bookmarks { return [[self ud] arrayForKey:kMarks] ?: @[]; }

+ (void)removeBookmarkAtIndex:(NSInteger)i {
    NSMutableArray *a = [[self bookmarks] mutableCopy];
    if (i < 0 || i >= (NSInteger)a.count) return;
    [a removeObjectAtIndex:i];
    [[self ud] setObject:a forKey:kMarks];
    [self changed];
}

#pragma mark Loopy Loop

+ (NSTimeInterval)loopA { return sA; }
+ (NSTimeInterval)loopB { return sB; }

+ (void)toggleLoopA {
    if (sA >= 0) sA = -1;
    else {
        sA = [[SPDMedia shared] elapsed];
        if (sB >= 0 && sB <= sA) sB = -1;
    }
    [self syncLoop]; [self changed];
}

+ (void)toggleLoopB {
    if (sB >= 0) sB = -1;
    else {
        NSTimeInterval t = [[SPDMedia shared] elapsed];
        if (sA >= 0 && t <= sA + 0.5) return;
        sB = t;
    }
    [self syncLoop]; [self changed];
}

+ (void)clearLoop { sA = sB = -1; [self syncLoop]; [self changed]; }

+ (void)syncLoop {
    BOOL want = sA >= 0 && sB > sA && [SPDMedia shared].playing;
    if (want && !sTimer) {
        sTimer = [NSTimer scheduledTimerWithTimeInterval:0.25 target:self selector:@selector(loopTick) userInfo:nil repeats:YES];
        sTimer.tolerance = 0.05;
    } else if (!want && sTimer) {
        [sTimer invalidate]; sTimer = nil;
    }
}

+ (void)loopTick {
    if (sA < 0 || sB <= sA) return;
    if ([[SPDMedia shared] elapsed] >= sB - 0.1) [[SPDMedia shared] seekTo:sA];
}
@end

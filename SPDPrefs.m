#import "SPDPrefs.h"

NSString *const SPDPrefsChangedNotification = @"SPDPrefsChanged";

@implementation SPDPrefs

+ (NSUserDefaults *)ud {
    static NSUserDefaults *u; static dispatch_once_t o;
    dispatch_once(&o, ^{
        u = [NSUserDefaults standardUserDefaults];
        [u registerDefaults:@{ SPD_K_MODE: @0, SPD_K_AUTO: @YES, SPD_K_AMBIENT: @YES, SPD_K_MOTION: @YES,
                               SPD_K_HANDLE: @NO, SPD_K_FONT: @30, SPD_K_OFFSET: @0, SPD_K_DUMP: @NO,
                               SPD_K_SCHEME: @0, SPD_K_MINI: @NO, SPD_K_NETEASE: @YES, SPD_K_TRASH: @YES, SPD_K_KEYS: @YES }];
    });
    return u;
}

+ (BOOL)boolForKey:(NSString *)k { return [[self ud] boolForKey:k]; }
+ (NSInteger)intForKey:(NSString *)k { return [[self ud] integerForKey:k]; }

+ (void)post {
    dispatch_async(dispatch_get_main_queue(), ^{
        [[NSNotificationCenter defaultCenter] postNotificationName:SPDPrefsChangedNotification object:nil];
    });
}
+ (void)setBool:(BOOL)v forKey:(NSString *)k { [[self ud] setBool:v forKey:k]; [self post]; }
+ (void)setInt:(NSInteger)v forKey:(NSString *)k { [[self ud] setInteger:v forKey:k]; [self post]; }

+ (SPDLyricMode)mode { return (SPDLyricMode)MAX(0, MIN(3, [self intForKey:SPD_K_MODE])); }
+ (CGFloat)fontSize { return MAX(20, MIN(52, [self intForKey:SPD_K_FONT])); }
+ (NSInteger)offsetMs { return [self intForKey:SPD_K_OFFSET]; }
@end

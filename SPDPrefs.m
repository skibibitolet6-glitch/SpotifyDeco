#import "SPDPrefs.h"
#import <notify.h>

NSString *const SPDPrefsChangedNotification = @"SPDPrefsChanged";

static const char *kNotifyName = "com.skibibitolet6.spitide.prefs";
static NSString *const kSBDomain = @"com.skibibitolet6.spitide";
static NSDictionary *sSB;   // trong SpringBoard: cai dat nhan tu Spotify

static NSDictionary *Defs(void) {
    static NSDictionary *d;
    static dispatch_once_t o;
    dispatch_once(&o, ^{
        d = @{ SPD_K_MODE: @0, SPD_K_AUTO: @YES, SPD_K_AMBIENT: @YES, SPD_K_MOTION: @YES,
               SPD_K_HANDLE: @NO, SPD_K_FONT: @30, SPD_K_OFFSET: @0, SPD_K_DUMP: @NO,
               SPD_K_SCHEME: @0, SPD_K_MINI: @0, SPD_K_NETEASE: @YES, SPD_K_TRASH: @YES,
               SPD_K_LOOP: @NO, SPD_K_BG: @NO, SPD_K_BGDIM: @40, SPD_K_BGVER: @0, SPD_K_BGALL: @YES,
               SPD_K_UI: @-1, SPD_K_CTEXT: @-1, SPD_K_CBTN: @-1, SPD_K_CSLIDER: @-1, SPD_K_CHI: @-1,
               SPD_K_CARTIST: @-1, SPD_K_CTIME: @-1, SPD_K_CLYR: @-1, SPD_K_CRING: @-1,
               SPD_K_TSIZE: @0, SPD_K_ASIZE: @0,
               SPD_K_ROUND: @NO, SPD_K_SPIN: @NO, SPD_K_ARTBG: @YES };
    });
    return d;
}

@implementation SPDPrefs

+ (BOOL)inSB {
    static BOOL r; static dispatch_once_t o;
    dispatch_once(&o, ^{ r = [[[NSBundle mainBundle] bundleIdentifier] isEqualToString:@"com.apple.springboard"]; });
    return r;
}

+ (id)objectForKey:(NSString *)k {
    id v = [self inSB] ? sSB[k] : [[NSUserDefaults standardUserDefaults] objectForKey:k];
    return v ?: Defs()[k];
}

+ (BOOL)boolForKey:(NSString *)k { return [[self objectForKey:k] boolValue]; }
+ (NSInteger)intForKey:(NSString *)k { return [[self objectForKey:k] integerValue]; }
+ (NSString *)stringForKey:(NSString *)k {
    id v = [self objectForKey:k];
    return [v isKindOfClass:[NSString class]] ? v : nil;
}

+ (void)setObject:(id)v forKey:(NSString *)k {
    [[NSUserDefaults standardUserDefaults] setObject:v forKey:k];
    [self publish];
    dispatch_async(dispatch_get_main_queue(), ^{
        [[NSNotificationCenter defaultCenter] postNotificationName:SPDPrefsChangedNotification object:nil];
    });
}
+ (void)setBool:(BOOL)v forKey:(NSString *)k { [self setObject:@(v) forKey:k]; }
+ (void)setInt:(NSInteger)v forKey:(NSString *)k { [self setObject:@(v) forKey:k]; }
+ (void)setString:(NSString *)v forKey:(NSString *)k { [self setObject:(v ?: @"") forKey:k]; }

+ (SPDLyricMode)mode { return (SPDLyricMode)MAX(0, MIN(3, [self intForKey:SPD_K_MODE])); }
+ (CGFloat)fontSize { return MAX(20, MIN(52, [self intForKey:SPD_K_FONT])); }
+ (NSInteger)offsetMs { return [self intForKey:SPD_K_OFFSET]; }

+ (NSInteger)uiStyle {
    NSInteger v = [self intForKey:SPD_K_UI];
    if (v == 0 || v == 1) return v;
    return [UIDevice currentDevice].userInterfaceIdiom == UIUserInterfaceIdiomPad ? 1 : 0;
}

+ (UIColor *)colorForKey:(NSString *)k fallback:(UIColor *)fb {
    NSInteger v = [self intForKey:k];
    if (v < 0) return fb;
    return [UIColor colorWithRed:((v >> 16) & 255) / 255.0 green:((v >> 8) & 255) / 255.0 blue:(v & 255) / 255.0 alpha:1];
}

+ (UIFont *)fontForKey:(NSString *)k size:(CGFloat)s bold:(BOOL)b {
    UIFont *sys = b ? [UIFont boldSystemFontOfSize:s] : [UIFont systemFontOfSize:s];
    NSString *fam = [self stringForKey:k];
    if (!fam.length) return sys;
    UIFontDescriptor *d = [UIFontDescriptor fontDescriptorWithFontAttributes:@{ UIFontDescriptorFamilyAttribute: fam }];
    if (b) {
        UIFontDescriptor *bd = [d fontDescriptorWithSymbolicTraits:UIFontDescriptorTraitBold];
        if (bd) d = bd;
    }
    UIFont *f = [UIFont fontWithDescriptor:d size:s];
    return f ?: sys;
}

#pragma mark - Spotify <-> SpringBoard (notifyd state 64-bit, khong can file chung vi Spotify bi sandbox)

// bit 0-1: mini, 2-5: bang mau, 6-18: offset+4096, 19: netease
+ (uint64_t)encode {
    uint64_t mini = (uint64_t)MAX(0, MIN(3, [self intForKey:SPD_K_MINI]));
    uint64_t sch = (uint64_t)MAX(0, MIN(15, [self intForKey:SPD_K_SCHEME]));
    uint64_t off = (uint64_t)(MAX(-3000, MIN(3000, [self intForKey:SPD_K_OFFSET])) + 4096);
    uint64_t net = [self boolForKey:SPD_K_NETEASE] ? 1 : 0;
    return mini | (sch << 2) | (off << 6) | (net << 19);
}

+ (void)applyState:(uint64_t)s {
    sSB = @{ SPD_K_MINI: @(s & 3), SPD_K_SCHEME: @((s >> 2) & 15),
             SPD_K_OFFSET: @((int)((s >> 6) & 8191) - 4096), SPD_K_NETEASE: @((s >> 19) & 1) };
}

+ (void)publish {
    if ([self inSB]) return;
    static int tok; static BOOL has;
    if (!has) { if (notify_register_check(kNotifyName, &tok) != NOTIFY_STATUS_OK) return; has = YES; }
    notify_set_state(tok, [self encode]);
    notify_post(kNotifyName);
}

+ (void)startSBSync:(void (^)(void))onChange {
    CFPropertyListRef p = CFPreferencesCopyAppValue(CFSTR("state"), (__bridge CFStringRef)kSBDomain);
    if (p) { [self applyState:[(__bridge NSNumber *)p unsignedLongLongValue]]; CFRelease(p); }
    void (^cb)(void) = [onChange copy];
    __block int tok = 0;
    notify_register_dispatch(kNotifyName, &tok, dispatch_get_main_queue(), ^(int t) {
        uint64_t s = 0;
        notify_get_state(t, &s);
        if (!s) return;
        [self applyState:s];
        CFPreferencesSetAppValue(CFSTR("state"), (__bridge CFPropertyListRef)@(s), (__bridge CFStringRef)kSBDomain);
        CFPreferencesAppSynchronize((__bridge CFStringRef)kSBDomain);
        cb();
    });
    uint64_t s0 = 0;
    notify_get_state(tok, &s0);
    if (s0) [self applyState:s0];
}
@end

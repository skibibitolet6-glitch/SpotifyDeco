#import "SPDTheme.h"
#import "SPDBranding.h"

static UIColor *Hx(unsigned h) {
    return [UIColor colorWithRed:((h >> 16) & 255) / 255.0 green:((h >> 8) & 255) / 255.0 blue:(h & 255) / 255.0 alpha:1];
}

@implementation SPDScheme @end

@implementation SPDTheme

+ (NSArray *)names {
    return @[ @"Tự động (theo ảnh bìa)", @"Spotify", @"Dracula", @"Nord", @"Rosé Pine", @"Catppuccin Mocha",
              @"Gruvbox", @"Tokyo Night", @"Hoàng hôn", @"Đại dương",
              [NSString stringWithFormat:@"Tùy chỉnh (%@-theme.ini)", SPD_NAME] ];
}

+ (SPDScheme *)make:(unsigned)t bottom:(unsigned)b b1:(unsigned)c1 b2:(unsigned)c2 b3:(unsigned)c3 accent:(unsigned)a {
    SPDScheme *s = [SPDScheme new];
    s.top = Hx(t); s.bottom = Hx(b); s.b1 = Hx(c1); s.b2 = Hx(c2); s.b3 = Hx(c3); s.accent = Hx(a);
    return s;
}

// File tuy chinh, dang giong color.ini: moi dong "key = hex", key: top bottom blob1 blob2 blob3 accent
+ (SPDScheme *)custom {
    NSString *dir = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
    NSString *txt = [NSString stringWithContentsOfFile:[dir stringByAppendingPathComponent:[SPD_NAME stringByAppendingString:@"-theme.ini"]]
                                              encoding:NSUTF8StringEncoding error:nil];
    if (!txt.length) return nil;
    NSMutableDictionary *kv = [NSMutableDictionary dictionary];
    for (NSString *line in [txt componentsSeparatedByCharactersInSet:[NSCharacterSet newlineCharacterSet]]) {
        NSString *l = [line stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
        if (!l.length || [l hasPrefix:@"["] || [l hasPrefix:@";"] || [l hasPrefix:@"#"]) continue;
        NSRange r = [l rangeOfString:@"="];
        if (r.location == NSNotFound) continue;
        NSString *k = [[[l substringToIndex:r.location] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]] lowercaseString];
        NSString *v = [[l substringFromIndex:r.location + 1] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
        if ([v hasPrefix:@"#"]) v = [v substringFromIndex:1];
        unsigned hx = 0;
        if (v.length >= 6 && [[NSScanner scannerWithString:[v substringToIndex:6]] scanHexInt:&hx]) kv[k] = @(hx);
    }
    if (!kv[@"top"] || !kv[@"bottom"]) return nil;
    unsigned top = [kv[@"top"] unsignedIntValue], bot = [kv[@"bottom"] unsignedIntValue];
    unsigned acc = kv[@"accent"] ? [kv[@"accent"] unsignedIntValue] : 0x1ed760;
    unsigned b1 = kv[@"blob1"] ? [kv[@"blob1"] unsignedIntValue] : acc;
    unsigned b2 = kv[@"blob2"] ? [kv[@"blob2"] unsignedIntValue] : b1;
    unsigned b3 = kv[@"blob3"] ? [kv[@"blob3"] unsignedIntValue] : b1;
    return [self make:top bottom:bot b1:b1 b2:b2 b3:b3 accent:acc];
}

+ (SPDScheme *)schemeForIndex:(NSInteger)i {
    switch (i) {
        case 1:  return [self make:0x0f3d22 bottom:0x050a07 b1:0x1db954 b2:0x17a34a b3:0x0e7a38 accent:0x1ed760];
        case 2:  return [self make:0x3b3e55 bottom:0x1b1c26 b1:0xbd93f9 b2:0xff79c6 b3:0x8be9fd accent:0xbd93f9];
        case 3:  return [self make:0x3b4252 bottom:0x1c2028 b1:0x88c0d0 b2:0x81a1c1 b3:0x5e81ac accent:0x88c0d0];
        case 4:  return [self make:0x2a2740 bottom:0x121018 b1:0xeb6f92 b2:0xc4a7e7 b3:0x9ccfd8 accent:0xeb6f92];
        case 5:  return [self make:0x313244 bottom:0x11111b b1:0xcba6f7 b2:0x89b4fa b3:0xf5c2e7 accent:0xcba6f7];
        case 6:  return [self make:0x3c3836 bottom:0x1d2021 b1:0xfe8019 b2:0xfabd2f b3:0x8ec07c accent:0xfabd2f];
        case 7:  return [self make:0x24283b bottom:0x16161e b1:0x7aa2f7 b2:0xbb9af7 b3:0x7dcfff accent:0x7aa2f7];
        case 8:  return [self make:0x5b2a4e bottom:0x1a0f1a b1:0xff7e5f b2:0xfeb47b b3:0xb24592 accent:0xfeb47b];
        case 9:  return [self make:0x0f3a5a bottom:0x040d16 b1:0x00c6ff b2:0x0072ff b3:0x43e97b accent:0x00c6ff];
        case 10: return [self custom];
        default: return nil;
    }
}
@end

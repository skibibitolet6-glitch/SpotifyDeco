#import "SPDDump.h"
#import "SPDBranding.h"
#import <objc/runtime.h>

static void DV(UIView *v, int d, NSMutableString *o) {
    if (d > 10 || o.length > 160000) return;
    NSString *pad = [@"" stringByPaddingToLength:d * 2 withString:@" " startingAtIndex:0];
    NSMutableString *s = [NSMutableString stringWithFormat:@"%@%@ %@ a=%.2f h=%d", pad, NSStringFromClass([v class]),
                          NSStringFromCGRect(v.frame), v.alpha, v.hidden];
    if ([v isKindOfClass:[UIImageView class]]) {
        UIImage *i = ((UIImageView *)v).image;
        if (i) [s appendFormat:@" img=%@@%.0fx", NSStringFromCGSize(i.size), i.scale];
    } else {
        id c = v.layer.contents;
        if (c && CFGetTypeID((__bridge CFTypeRef)c) == CGImageGetTypeID())
            [s appendFormat:@" contents=%zux%zu", CGImageGetWidth((__bridge CGImageRef)c), CGImageGetHeight((__bridge CGImageRef)c)];
    }
    if ([v isKindOfClass:[UILabel class]]) [s appendFormat:@" text='%@' font=%@", ((UILabel *)v).text, ((UILabel *)v).font];
    if ([v isKindOfClass:[UIScrollView class]]) [s appendFormat:@" content=%@", NSStringFromCGSize(((UIScrollView *)v).contentSize)];
    if ([v isKindOfClass:[UIControl class]]) {
        UIControl *ctl = (UIControl *)v;
        for (id t in ctl.allTargets) {
            if ([t isKindOfClass:[NSNull class]]) continue;
            for (NSString *a in [ctl actionsForTarget:t forControlEvent:UIControlEventTouchUpInside])
                [s appendFormat:@" ->%@.%@", NSStringFromClass([t class]), a];
        }
    }
    [o appendFormat:@"%@\n", s];
    for (UIView *u in v.subviews) DV(u, d + 1, o);
}

static void DC(NSString *name, NSMutableString *o) {
    Class c = NSClassFromString(name);
    if (!c) { [o appendFormat:@"\n[%@ missing]\n", name]; return; }
    [o appendFormat:@"\n== %@ : %@\n", name, NSStringFromClass(class_getSuperclass(c))];
    unsigned n = 0;
    Method *m = class_copyMethodList(c, &n);
    for (unsigned i = 0; i < n && i < 250; i++) [o appendFormat:@"- %s\n", sel_getName(method_getName(m[i]))];
    free(m);
    Method *cm = class_copyMethodList(object_getClass(c), &n);
    for (unsigned i = 0; i < n && i < 60; i++) [o appendFormat:@"+ %s\n", sel_getName(method_getName(cm[i]))];
    free(cm);
    Ivar *iv = class_copyIvarList(c, &n);
    for (unsigned i = 0; i < n && i < 80; i++) [o appendFormat:@"iv %s %s\n", ivar_getName(iv[i]), ivar_getTypeEncoding(iv[i])];
    free(iv);
}

static void DVC(UIViewController *vc, int d, NSMutableString *o) {
    if (!vc || d > 8) return;
    NSString *pad = [@"" stringByPaddingToLength:d * 2 withString:@" " startingAtIndex:0];
    [o appendFormat:@"%@%@ view=%@\n", pad, NSStringFromClass([vc class]), vc.isViewLoaded ? NSStringFromCGRect(vc.view.frame) : @"-"];
    for (UIViewController *c in vc.childViewControllers) DVC(c, d + 1, o);
    if (vc.presentedViewController) { [o appendFormat:@"%@ (presented)\n", pad]; DVC(vc.presentedViewController, d + 1, o); }
}

static UIViewController *FindVC(UIViewController *v, NSString *name) {
    if (!v) return nil;
    if ([NSStringFromClass([v class]) isEqualToString:name]) return v;
    for (UIViewController *c in v.childViewControllers) { UIViewController *r = FindVC(c, name); if (r) return r; }
    return FindVC(v.presentedViewController, name);
}

@implementation SPDDump
+ (NSString *)dumpWithContainer:(UIViewController *)c {
    NSMutableString *o = [NSMutableString string];
    [o appendFormat:@"%@ dump %@\nSpotify %@\n", SPD_NAME, [NSDate date],
     [[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleShortVersionString"]];

    [o appendString:@"\n## windows\n"];
    for (UIWindow *w in [UIApplication sharedApplication].windows)
        [o appendFormat:@"%@ level=%.0f key=%d hidden=%d frame=%@\n", NSStringFromClass([w class]), w.windowLevel, w.isKeyWindow, w.hidden, NSStringFromCGRect(w.frame)];

    UIViewController *root = [UIApplication sharedApplication].keyWindow.rootViewController;
    [o appendString:@"\n## view controller tree (root)\n"];
    DVC(root, 0, o);

    [o appendString:@"\n## classes (NowPlaying|Setting|Preference|Carousel|Lyric|Artwork|Cover|Player)\n"];
    unsigned n = 0;
    Class *cl = objc_copyClassList(&n);
    NSMutableArray *names = [NSMutableArray array];
    NSArray *keys = @[ @"NowPlaying", @"Setting", @"Preference", @"Carousel", @"Lyric", @"Artwork", @"Cover", @"Player" ];
    for (unsigned i = 0; i < n; i++) {
        NSString *nm = [NSString stringWithUTF8String:class_getName(cl[i])];
        if (!nm) continue;
        BOOL spt = [nm hasPrefix:@"SP"];
        BOOL sv = [nm rangeOfString:@"SettingsViewController"].location != NSNotFound;
        if (!spt && !sv) continue;
        for (NSString *k in keys) if ([nm rangeOfString:k].location != NSNotFound) { [names addObject:nm]; break; }
    }
    free(cl);
    [names sortUsingSelector:@selector(compare:)];
    for (NSUInteger i = 0; i < names.count && i < 600; i++) [o appendFormat:@"%@\n", names[i]];

    for (NSString *k in @[ @"RootSettingsViewController", @"SettingsViewController",
                           @"SPTNowPlayingContainerViewController", @"SPTNowPlayingCarouselAreaViewController",
                           @"SPTNowPlayingNavigationBarViewController", @"SPTNowPlayingNavigationButtonsViewController",
                           @"SPTNowPlayingMusicInfoAreaViewController", @"SPTNowPlayingMusicHeadUnitViewController" ])
        DC(k, o);

    UIViewController *rs = FindVC(root, @"RootSettingsViewController");
    if (rs && rs.isViewLoaded) { [o appendString:@"\n## RootSettingsViewController view hierarchy\n"]; DV(rs.view, 0, o); }

    if (c) {
        [o appendString:@"\n## container chain\n"];
        for (UIViewController *p = c; p; p = p.parentViewController)
            [o appendFormat:@"%@ presenting=%@ nav=%@\n", NSStringFromClass([p class]),
             p.presentingViewController ? NSStringFromClass([p.presentingViewController class]) : @"-",
             p.navigationController ? NSStringFromClass([p.navigationController class]) : @"-"];
        [o appendString:@"\n## container subtree\n"];
        DVC(c, 0, o);
        if (c.isViewLoaded) { [o appendString:@"\n## container view hierarchy\n"]; DV(c.view, 0, o); }
    }

    NSString *dir = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
    NSString *p = [dir stringByAppendingPathComponent:[SPD_NAME stringByAppendingString:@"-dump.txt"]];
    [o writeToFile:p atomically:YES encoding:NSUTF8StringEncoding error:nil];
    return p;
}
@end

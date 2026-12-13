#import "SPDLyrics.h"
#import "SPDBranding.h"
#import "SPDPrefs.h"
#import <CommonCrypto/CommonDigest.h>

// iOS 9 khong co root cert ISRG/Let's Encrypt moi -> neu TLS loi, thu lai 1 lan
// voi trust-bypass CHI cho cac host lyrics (lrclib.net, music.163.com). Dat 0 de tat.
#define SPD_TLS_FALLBACK 1
#define SPD_API @"https://lrclib.net/api"

@implementation SPDLine @end

static NSString *SPDMD5(NSString *s) {
    const char *c = s.UTF8String; unsigned char d[CC_MD5_DIGEST_LENGTH];
    CC_MD5(c, (CC_LONG)strlen(c), d);
    NSMutableString *o = [NSMutableString string];
    for (int i = 0; i < CC_MD5_DIGEST_LENGTH; i++) [o appendFormat:@"%02x", d[i]];
    return o;
}

@interface SPDLyrics () <NSURLSessionDelegate>
@end

@implementation SPDLyrics {
    NSURLSession *_strict, *_relaxed;
    NSString *_dir;
}

+ (instancetype)shared {
    static SPDLyrics *i; static dispatch_once_t o;
    dispatch_once(&o, ^{ i = [SPDLyrics new]; });
    return i;
}

- (instancetype)init {
    if ((self = [super init])) {
        NSURLSessionConfiguration *c = [NSURLSessionConfiguration ephemeralSessionConfiguration]; // khong cache RAM/disk
        c.timeoutIntervalForRequest = 10;
        c.HTTPAdditionalHeaders = @{ @"User-Agent": [NSString stringWithFormat:@"%@/0.3 (https://github.com/skibibitolet6-glitch/SpotifyDeco)", SPD_NAME] };
        _strict = [NSURLSession sessionWithConfiguration:c];
#if SPD_TLS_FALLBACK
        _relaxed = [NSURLSession sessionWithConfiguration:c delegate:self delegateQueue:nil];
#endif
        NSString *caches = NSSearchPathForDirectoriesInDomains(NSCachesDirectory, NSUserDomainMask, YES).firstObject;
        _dir = [caches stringByAppendingPathComponent:SPD_NAME];
        [[NSFileManager defaultManager] createDirectoryAtPath:_dir withIntermediateDirectories:YES attributes:nil error:nil];
    }
    return self;
}

- (void)URLSession:(NSURLSession *)s didReceiveChallenge:(NSURLAuthenticationChallenge *)c
 	completionHandler:(void (^)(NSURLSessionAuthChallengeDisposition, NSURLCredential *))h {
    NSURLProtectionSpace *p = c.protectionSpace;
    BOOL ok = [p.host isEqualToString:@"lrclib.net"] || [p.host isEqualToString:@"music.163.com"];
    if ([p.authenticationMethod isEqualToString:NSURLAuthenticationMethodServerTrust] && ok && p.serverTrust) {
        h(NSURLSessionAuthChallengeUseCredential, [NSURLCredential credentialForTrust:p.serverTrust]);
    } else {
        h(NSURLSessionAuthChallengePerformDefaultHandling, nil);
    }
}

#pragma mark - Network

- (void)getJSON:(NSURL *)url relaxed:(BOOL)relaxed done:(void (^)(id json))done {
    NSURLSession *s = (relaxed && _relaxed) ? _relaxed : _strict;
    NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:url];
    if ([url.host hasSuffix:@"music.163.com"]) [req setValue:@"https://music.163.com" forHTTPHeaderField:@"Referer"];
    [[s dataTaskWithRequest:req completionHandler:^(NSData *d, NSURLResponse *r, NSError *e) {
#if SPD_TLS_FALLBACK
        if (e && !relaxed && [e.domain isEqualToString:NSURLErrorDomain] && e.code <= -1200 && e.code >= -1206) {
            [self getJSON:url relaxed:YES done:done];
            return;
        }
#endif
        id j = nil;
        if (d.length && [r isKindOfClass:[NSHTTPURLResponse class]] && [(NSHTTPURLResponse *)r statusCode] == 200)
            j = [NSJSONSerialization JSONObjectWithData:d options:0 error:nil];
        done(j);
    }] resume];
}

- (NSString *)str:(id)o { return ([o isKindOfClass:[NSString class]] && [o length]) ? o : nil; }

- (NSDictionary *)best:(id)j {
    if ([j isKindOfClass:[NSDictionary class]])
        return ([self str:j[@"syncedLyrics"]] || [self str:j[@"plainLyrics"]]) ? j : nil;
    if ([j isKindOfClass:[NSArray class]]) {
        NSDictionary *plain = nil;
        for (id o in j) {
            if (![o isKindOfClass:[NSDictionary class]]) continue;
            if ([self str:o[@"syncedLyrics"]]) return o;
            if (!plain && [self str:o[@"plainLyrics"]]) plain = o;
        }
        return plain;
    }
    return nil;
}

// Nguon du phong: Netease (API web cong khai), lay LRC co moc thoi gian
- (void)neteaseTitle:(NSString *)title artist:(NSString *)artist duration:(NSTimeInterval)d done:(void (^)(NSString *lrc))done {
    NSURLComponents *c = [NSURLComponents componentsWithString:@"https://music.163.com/api/search/get/web"];
    c.queryItems = @[ [NSURLQueryItem queryItemWithName:@"s" value:[NSString stringWithFormat:@"%@ %@", title, artist]],
                      [NSURLQueryItem queryItemWithName:@"type" value:@"1"],
                      [NSURLQueryItem queryItemWithName:@"limit" value:@"5"],
                      [NSURLQueryItem queryItemWithName:@"offset" value:@"0"] ];
    [self getJSON:c.URL relaxed:NO done:^(id j) {
        NSDictionary *res = [j isKindOfClass:[NSDictionary class]] ? j[@"result"] : nil;
        NSArray *songs = [res isKindOfClass:[NSDictionary class]] ? res[@"songs"] : nil;
        if (![songs isKindOfClass:[NSArray class]] || !songs.count) { done(nil); return; }
        NSDictionary *pick = nil;
        for (id s in songs) {
            if (![s isKindOfClass:[NSDictionary class]]) continue;
            double ms = [s[@"duration"] doubleValue];
            if (d > 0 && fabs(ms / 1000.0 - d) <= 4) { pick = s; break; }
            if (!pick) pick = s;
        }
        id sid = pick[@"id"];
        if (!sid) { done(nil); return; }
        NSURLComponents *l = [NSURLComponents componentsWithString:@"https://music.163.com/api/song/lyric"];
        l.queryItems = @[ [NSURLQueryItem queryItemWithName:@"id" value:[NSString stringWithFormat:@"%@", sid]],
                          [NSURLQueryItem queryItemWithName:@"lv" value:@"1"],
                          [NSURLQueryItem queryItemWithName:@"kv" value:@"1"],
                          [NSURLQueryItem queryItemWithName:@"tv" value:@"-1"] ];
        [self getJSON:l.URL relaxed:NO done:^(id j2) {
            NSDictionary *lrc = [j2 isKindOfClass:[NSDictionary class]] ? j2[@"lrc"] : nil;
            done([lrc isKindOfClass:[NSDictionary class]] ? [self str:lrc[@"lyric"]] : nil);
        }];
    }];
}

- (void)fetchTitle:(NSString *)title artist:(NSString *)artist album:(NSString *)album
          duration:(NSTimeInterval)duration
        completion:(void (^)(NSArray *, BOOL))completion {
    title = title ?: @""; artist = artist ?: @"";
    NSString *path = [_dir stringByAppendingPathComponent:
                      SPDMD5([[NSString stringWithFormat:@"%@|%@", artist, title] lowercaseString])];
    NSData *cd = [NSData dataWithContentsOfFile:path];
    if (cd.length) {
        id j = [NSJSONSerialization JSONObjectWithData:cd options:0 error:nil];
        if ([j isKindOfClass:[NSDictionary class]]) {
            [self deliver:j[@"lrc"] synced:[j[@"synced"] boolValue] completion:completion];
            return;
        }
    }
    NSURLComponents *g = [NSURLComponents componentsWithString:[SPD_API stringByAppendingString:@"/get"]];
    NSMutableArray *q = [NSMutableArray arrayWithObjects:
        [NSURLQueryItem queryItemWithName:@"track_name" value:title],
        [NSURLQueryItem queryItemWithName:@"artist_name" value:artist], nil];
    if (album.length) [q addObject:[NSURLQueryItem queryItemWithName:@"album_name" value:album]];
    if (duration > 0) [q addObject:[NSURLQueryItem queryItemWithName:@"duration" value:[NSString stringWithFormat:@"%d", (int)round(duration)]]];
    g.queryItems = q;

    [self getJSON:g.URL relaxed:NO done:^(id j) {
        NSDictionary *r = [self best:j];
        if (r) { [self finish:r path:path completion:completion]; return; }
        NSURLComponents *s = [NSURLComponents componentsWithString:[SPD_API stringByAppendingString:@"/search"]];
        s.queryItems = @[ [NSURLQueryItem queryItemWithName:@"track_name" value:title],
                          [NSURLQueryItem queryItemWithName:@"artist_name" value:artist] ];
        [self getJSON:s.URL relaxed:NO done:^(id j2) {
            NSDictionary *r2 = [self best:j2];
            if (r2) { [self finish:r2 path:path completion:completion]; return; }
            if (![SPDPrefs boolForKey:SPD_K_NETEASE]) { [self deliver:nil synced:NO completion:completion]; return; }
            [self neteaseTitle:title artist:artist duration:duration done:^(NSString *lrc) {
                if (lrc.length) [self finish:@{ @"syncedLyrics": lrc } path:path completion:completion];
                else [self deliver:nil synced:NO completion:completion];
            }];
        }];
    }];
}

- (void)finish:(NSDictionary *)r path:(NSString *)path completion:(void (^)(NSArray *, BOOL))cb {
    NSString *lrc = [self str:r[@"syncedLyrics"]];
    BOOL sy = (lrc != nil);
    if (!lrc) lrc = [self str:r[@"plainLyrics"]];
    if (lrc) {
        NSData *d = [NSJSONSerialization dataWithJSONObject:@{ @"lrc": lrc, @"synced": @(sy) } options:0 error:nil];
        [d writeToFile:path atomically:YES];
        [self prune];
    }
    [self deliver:lrc synced:sy completion:cb];
}

- (void)prune {   // giu toi da ~80 file cache
    NSFileManager *fm = [NSFileManager defaultManager];
    NSArray *f = [fm contentsOfDirectoryAtPath:_dir error:nil];
    if (f.count <= 80) return;
    NSMutableArray *a = [NSMutableArray array];
    for (NSString *n in f) {
        NSString *p = [_dir stringByAppendingPathComponent:n];
        NSDate *m = [[fm attributesOfItemAtPath:p error:nil] fileModificationDate] ?: [NSDate distantPast];
        [a addObject:@{ @"p": p, @"m": m }];
    }
    [a sortUsingComparator:^NSComparisonResult(NSDictionary *x, NSDictionary *y) { return [x[@"m"] compare:y[@"m"]]; }];
    for (NSUInteger i = 0; i < a.count - 60; i++) [fm removeItemAtPath:a[i][@"p"] error:nil];
}

#pragma mark - Parse

- (void)deliver:(NSString *)lrc synced:(BOOL)sy completion:(void (^)(NSArray *, BOOL))cb {
    NSArray *lines = lrc.length ? (sy ? [self parseLRC:lrc] : [self parsePlain:lrc]) : @[];
    BOOL ok = sy && lines.count;
    dispatch_async(dispatch_get_main_queue(), ^{ cb(lines, ok); });
}

- (NSArray *)parsePlain:(NSString *)s {
    NSMutableArray *a = [NSMutableArray array];
    for (NSString *l in [s componentsSeparatedByCharactersInSet:[NSCharacterSet newlineCharacterSet]]) {
        NSString *t = [l stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
        if (!t.length) continue;
        SPDLine *x = [SPDLine new]; x.time = 0; x.text = t; [a addObject:x];
    }
    return a;
}

- (NSArray *)parseLRC:(NSString *)s {
    static NSRegularExpression *re; static dispatch_once_t o;
    dispatch_once(&o, ^{ re = [NSRegularExpression regularExpressionWithPattern:@"\\[(\\d{1,3}):(\\d{1,2}(?:[\\.:]\\d{1,3})?)\\]" options:0 error:nil]; });
    NSMutableArray *a = [NSMutableArray array];
    for (NSString *l in [s componentsSeparatedByCharactersInSet:[NSCharacterSet newlineCharacterSet]]) {
        NSArray *m = [re matchesInString:l options:0 range:NSMakeRange(0, l.length)];
        if (!m.count) continue;
        NSTextCheckingResult *last = m.lastObject;
        NSString *t = [[l substringFromIndex:NSMaxRange(last.range)] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
        if (!t.length) continue;
        for (NSTextCheckingResult *r in m) {
            double mi = [[l substringWithRange:[r rangeAtIndex:1]] doubleValue];
            NSString *ss = [[l substringWithRange:[r rangeAtIndex:2]] stringByReplacingOccurrencesOfString:@":" withString:@"."];
            SPDLine *x = [SPDLine new]; x.time = mi * 60 + ss.doubleValue; x.text = t; [a addObject:x];
        }
    }
    [a sortUsingComparator:^NSComparisonResult(SPDLine *x, SPDLine *y) { return x.time < y.time ? NSOrderedAscending : (x.time > y.time ? NSOrderedDescending : NSOrderedSame); }];
    return a;
}
@end

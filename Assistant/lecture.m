// Lit le morceau en cours de macOS et envoie les commandes (lecture, suivant, avancer).
// Depuis macOS 15.4, seuls les programmes d'Apple peuvent lire ces informations : ce fichier est donc
// chargé par /usr/bin/perl (voir NowPlaying.swift), qui en est un.
// Sortie : une ligne JSON à chaque changement. Entrée : « cmd 4 », « seek 35.2 », « ask ».
// L'assistant s'arrête quand l'app ferme son entrée.
#import <Foundation/Foundation.h>
#import <dlfcn.h>

typedef void (*GetInfo)(dispatch_queue_t, void (^)(CFDictionaryRef));
typedef void (*GetFlag)(dispatch_queue_t, void (^)(Boolean));
typedef void (*GetClient)(dispatch_queue_t, void (^)(id));
typedef void (*Register)(dispatch_queue_t);
typedef Boolean (*Send)(int, CFDictionaryRef);
typedef void (*Seek)(double);
typedef CFStringRef (*ClientText)(id);

static GetInfo getInfo; static GetFlag getPlaying; static GetClient getClient;
static Send sendCommand; static Seek seekTo; static ClientText bundleOf, parentOf;
static NSString *sentArtwork; static NSString *sentLine; static NSUInteger turn;

static id value(NSDictionary *info, NSString *name) { return info[[@"kMRMediaRemoteNowPlayingInfo" stringByAppendingString:name]]; }

static void emit(NSDictionary *line) {
    NSData *data = [NSJSONSerialization dataWithJSONObject:line options:NSJSONWritingSortedKeys error:nil];
    if (!data) return;
    fwrite(data.bytes, 1, data.length, stdout); fputc('\n', stdout); fflush(stdout);
}

static void report(void) {
    getPlaying(dispatch_get_main_queue(), ^(Boolean playing) {
        getClient(dispatch_get_main_queue(), ^(id client) {
            getInfo(dispatch_get_main_queue(), ^(CFDictionaryRef raw) {
                NSDictionary *info = (__bridge NSDictionary *)raw;
                NSMutableDictionary *line = [NSMutableDictionary dictionary];
                line[@"playing"] = @(playing != 0);
                NSString *parent = client && parentOf ? (__bridge NSString *)parentOf(client) : nil;
                NSString *bundle = client && bundleOf ? (__bridge NSString *)bundleOf(client) : nil;
                line[@"app"] = parent.length ? parent : (bundle ?: @"");
                line[@"title"] = value(info, @"Title") ?: @"";
                line[@"artist"] = value(info, @"Artist") ?: @"";
                line[@"album"] = value(info, @"Album") ?: @"";
                line[@"duration"] = value(info, @"Duration") ?: @0;
                line[@"elapsed"] = value(info, @"ElapsedTime") ?: @0;
                line[@"rate"] = value(info, @"PlaybackRate") ?: @(playing ? 1 : 0);
                NSDate *stamp = value(info, @"Timestamp");
                line[@"at"] = @(stamp ? stamp.timeIntervalSince1970 : NSDate.date.timeIntervalSince1970);
                NSData *art = value(info, @"ArtworkData");
                NSString *key = art.length ? [NSString stringWithFormat:@"%lu-%lu", (unsigned long)art.length, (unsigned long)art.hash] : @"";
                line[@"artKey"] = key;
                NSString *same = line.description;
                if ([same isEqualToString:sentLine]) return;
                sentLine = same;
                if (art.length && ![key isEqualToString:sentArtwork]) { sentArtwork = key; line[@"art"] = [art base64EncodedStringWithOptions:0]; }
                emit(line);
            });
        });
    });
}

/// Un changement de morceau arrive en plusieurs annonces : on lit tout de suite, puis quand c'est posé.
static void changed(void) {
    NSUInteger mine = ++turn;
    report();
    for (NSNumber *delay in @[@0.25, @0.9]) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delay.doubleValue * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ if (mine == turn) report(); });
    }
}

__attribute__((visibility("default"))) void aero_stream(void) {
    @autoreleasepool {
        void *lib = dlopen("/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote", RTLD_NOW);
        getInfo = (GetInfo)dlsym(lib, "MRMediaRemoteGetNowPlayingInfo");
        getPlaying = (GetFlag)dlsym(lib, "MRMediaRemoteGetNowPlayingApplicationIsPlaying");
        getClient = (GetClient)dlsym(lib, "MRMediaRemoteGetNowPlayingClient");
        sendCommand = (Send)dlsym(lib, "MRMediaRemoteSendCommand");
        seekTo = (Seek)dlsym(lib, "MRMediaRemoteSetElapsedTime");
        bundleOf = (ClientText)dlsym(lib, "MRNowPlayingClientGetBundleIdentifier");
        parentOf = (ClientText)dlsym(lib, "MRNowPlayingClientGetParentAppBundleIdentifier");
        Register listen = (Register)dlsym(lib, "MRMediaRemoteRegisterForNowPlayingNotifications");
        if (!getInfo || !getPlaying || !getClient || !listen) { emit(@{@"error": @"MediaRemote introuvable"}); exit(3); }
        listen(dispatch_get_main_queue());
        for (NSString *name in @[@"kMRMediaRemoteNowPlayingInfoDidChangeNotification", @"kMRMediaRemoteNowPlayingApplicationIsPlayingDidChangeNotification", @"kMRMediaRemoteNowPlayingApplicationDidChangeNotification"]) {
            [NSNotificationCenter.defaultCenter addObserverForName:name object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *note) { changed(); }];
        }
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
            char buffer[128];
            while (fgets(buffer, sizeof buffer, stdin)) {
                NSArray<NSString *> *words = [[@(buffer) stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet] componentsSeparatedByString:@" "];
                dispatch_async(dispatch_get_main_queue(), ^{
                    if ([words[0] isEqualToString:@"cmd"] && words.count > 1 && sendCommand) sendCommand(words[1].intValue, NULL);
                    else if ([words[0] isEqualToString:@"seek"] && words.count > 1 && seekTo) seekTo(words[1].doubleValue);
                    else if ([words[0] isEqualToString:@"ask"]) sentLine = nil;
                    changed();
                });
            }
            exit(0);
        });
        report();
        [NSRunLoop.mainRunLoop run];
    }
}

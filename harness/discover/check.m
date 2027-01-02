#import "../harness-fail.h"
#import "Redesigned/Navbar/NavbarRadio.h"
#import "Redesigned/Explore/ExploreFeed.h"
#import "Redesigned/Radio/RadioPlayer.h"
#import "Shared/Player/PlayerState.h"
#import <AVFoundation/AVFoundation.h>

@interface SampleItem : NSObject
@property (nonatomic) AVPlayerItemStatus status;
@property (nonatomic) CMTime duration;
@end
@implementation SampleItem
@end

static SampleItem *playing;
static NSString *handoff;
static __weak id<SGPlayerStateObserver> observer;
static void (^pending)(NSArray *);

@interface SamplePlayer : NSObject
@property (nonatomic) BOOL allowsExternalPlayback;
@property (nonatomic, strong) SampleItem *currentItem;
@property (nonatomic) AVPlayerTimeControlStatus timeControlStatus;
@property (nonatomic) CMTime currentTime;
@end
@implementation SamplePlayer
+ (instancetype)playerWithURL:(NSURL *)url {
    SamplePlayer *player = [SamplePlayer new];
    player.currentItem = [SampleItem new];
    return player;
}
- (void)replaceCurrentItemWithPlayerItem:(SampleItem *)item { self.currentItem = item; }
- (void)play {
    HARNESS_CHECK(!playing);
    playing = self.currentItem;
    self.timeControlStatus = AVPlayerTimeControlStatusPlaying;
}
- (void)pause {
    if (playing == self.currentItem) playing = nil;
    self.timeControlStatus = AVPlayerTimeControlStatusPaused;
}
@end

#define AVPlayer SamplePlayer
#import "Redesigned/Discover/DiscoverPreview.m"
#undef AVPlayer

@interface Spotify : NSObject
@property (nonatomic) BOOL isPlaying, isPaused, isLoading;
@property (nonatomic, copy) NSArray *future;
@property (nonatomic, copy) NSString *URI;
@property (nonatomic) double positionAsOfTimestamp, duration;
@end
@implementation Spotify
- (id)state { return self; }
- (id)track { return self.URI ? self : nil; }
- (id)pause:(id)options { HARNESS_FAIL(@"unexpected Spotify pause"); }
- (id)resume:(id)options { HARNESS_FAIL(@"unexpected Spotify resume"); }
@end
static Spotify *spotify;

SPTPlayerState *SGPlayerState(void) { return (id)spotify; }
NSString *SGURIString(id uri) { return uri; }
id<SPTPlayer> SGPublishedPlayer(void) { return (id)spotify; }
id SGPlayerInstance(void) { return spotify; }
void SGAddPlayerStateObserver(id<SGPlayerStateObserver> object) { observer = object; }
BOOL DiscoverClipRunning(void) { return playing != nil; }
BOOL SGPlaySong(NSString *song) {
    handoff = song;
#if TARGET_OS_SIMULATOR
    spotify = [Spotify new];
    spotify.URI = song;
    spotify.isPaused = YES;
    spotify.positionAsOfTimestamp = 10;
    spotify.duration = 40;
#endif
    return YES;
}
BOOL SGRDiscoverLeaveForLink(void) { HARNESS_FAIL(@"unexpected link exit"); }
BOOL SGOpenSpotifyURI(NSURL *uri) { HARNESS_FAIL(@"unexpected navigation"); }
NSNotificationName const SGRRadioDidChange = @"radio";
@implementation SGRRadioPlayer
@dynamic station, state, track, active, status, subtitle, actionTitle, actionSymbol, canSkip;
+ (instancetype)shared { return nil; }
- (void)play:(SGRStation *)station {}
- (void)play:(SGRStation *)station inStations:(NSArray *)stations {}
- (void)previous {}
- (void)next {}
- (void)toggle {}
- (void)stop {}
@end
NSString *SGL(NSString *key, NSString *english) { return english; }
BOOL SGSongBlocked(NSString *uri) { return NO; }
BOOL SGArtistBlocked(NSString *uri) { return NO; }
NSString *const SGTabIconSetSymbols = @"symbol";
void SGRRefreshTabBar(void) {}
NSURL *SGSpotifyURIFromText(NSString *text) { return [NSURL URLWithString:text]; }

#if !TARGET_OS_SIMULATOR
static SGRDiscoverSong *fixture(NSInteger index, NSInteger artist) {
    SGRDiscoverSong *song = [SGRDiscoverSong new];
    song.uri = [NSString stringWithFormat:@"spotify:track:%022ld", (long)index];
    song.artists = @[[NSString stringWithFormat:@"spotify:artist:%022ld", (long)artist]];
    song.by = @"Artist";
    song.title = [NSString stringWithFormat:@"Song %ld", (long)index];
    song.preview = song.cover = [NSURL fileURLWithPath:@"/fixture"];
    return song;
}

void SGRDiscoverLoadList(NSUInteger list, BOOL (^current)(void), void (^done)(NSArray *)) {
    pending = [done copy];
}

static void checkTabs(void) {
    NSArray *stock = @[@"Home", @"Search", @"Library"];
    SGRSetNavbarSplit(@[@{@"id": @"Search"}]);
    SGRSetNavbarLayout(@[@{@"id": @"abc", @"uri": @"spotify:queue"}, @{@"id": @"Home"}]);
    NSArray *(^tabs)(void) = ^NSArray *{
        NSArray *groups = SGRReadNavbarGroups(NSUserDefaults.standardUserDefaults, stock);
        return SGRNavbarWithPages(SGRVisibleNavbarGroups(groups, stock, YES, NULL), NULL, NULL);
    };
    HARNESS_CHECK(!SGRDiscoverEnabled());
    NSArray *before = tabs();
    HARNESS_CHECK(([[before[0] valueForKey:@"id"] isEqual:@[@"abc", @"Home", @"Library"]]));
    SGSetEnabled(SGRKeyDiscover, YES);
    SGSetInt(SGRKeyRadioPlacement, SGRRadioTab);
    NSArray *on = tabs();
    HARNESS_CHECK(([[on[0] valueForKey:@"id"] isEqual:@[@"abc", @"Home", @"retrine.discover", @"Library", @"retrine.radio"]]));
    HARNESS_CHECK(([[on[1] valueForKey:@"id"] isEqual:@[@"Search"]]));
    SGSetEnabled(SGRKeyDiscover, NO);
    HARNESS_CHECK(([[tabs()[0] valueForKey:@"id"] isEqual:@[@"abc", @"Home", @"Library", @"retrine.radio"]]));
    SGSetInt(SGRKeyRadioPlacement, SGRRadioDisabled);
    HARNESS_CHECK([before isEqual:tabs()]);
}

static void checkFeed(void) {
    SGRDiscoverFeed *feed = [SGRDiscoverFeed new];
    SGRDiscoverSong *a = fixture(1, 1), *b = fixture(2, 2), *c = fixture(3, 3), *d = fixture(4, 4);
    c.artists = @[c.artists.firstObject, b.artists.firstObject];
    SGRDiscoverSong *bad = fixture(5, 5);
    bad.uri = @"spotify:episode:0123456789abcdefghijkl";
    NSArray *source = @[a, fixture(1, 1), b, c, d, bad];
    [feed loadList:0];
    void (^old)(NSArray *) = pending;
    [feed loadList:1];
    old(@[a]);
    HARNESS_CHECK(feed.loading && !feed.songs.count);
    pending(source);
    HARNESS_CHECK(feed.songs.count == 4 && ![feed.songs containsObject:bad]);
    [feed drop:a artist:NO];
    [feed drop:b artist:YES];
    HARNESS_CHECK([feed.songs isEqual:@[d]]);
    feed = [SGRDiscoverFeed new];
    [feed loadList:0];
    pending(source);
    HARNESS_CHECK([feed.songs isEqual:@[d]]);
    [feed loadList:2];
    [feed close];
    pending(@[d]);
    HARNESS_CHECK(!feed.songs.count && !feed.loading);
}

static void checkPlayback(void) {
    spotify = [Spotify new];
    spotify.future = @[@"queued", @"queued", @"next"];
    spotify.isPlaying = YES;
    SGRDiscoverPlayer *player = [SGRDiscoverPlayer new];
    SGRDiscoverSong *one = fixture(1, 1), *two = fixture(2, 2);
    [player play:one];
    HARNESS_CHECK(!playing && player.playback == SGRDiscoverBusy && spotify.isPlaying);
    spotify.isPaused = YES;
    [player toggle];
    SampleItem *old = playing;
    HARNESS_CHECK(old && player.playback == SGRDiscoverPlaying);
    [player play:two];
    NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
    [center postNotificationName:AVPlayerItemDidPlayToEndTimeNotification object:old];
    HARNESS_CHECK(playing && playing != old && player.song == two);
    for (NSString *name in @[UIApplicationWillResignActiveNotification, UIApplicationDidEnterBackgroundNotification, AVAudioSessionInterruptionNotification]) {
        [center postNotificationName:name object:nil userInfo:@{AVAudioSessionInterruptionTypeKey: @(AVAudioSessionInterruptionTypeBegan)}];
        HARNESS_CHECK(!playing && spotify.isPaused);
        [player play:two];
        HARNESS_CHECK(!playing);
        if ([name isEqual:AVAudioSessionInterruptionNotification])
            [center postNotificationName:name object:nil userInfo:@{AVAudioSessionInterruptionTypeKey: @(AVAudioSessionInterruptionTypeEnded)}];
        else [center postNotificationName:UIApplicationDidBecomeActiveNotification object:nil];
        HARNESS_CHECK(!playing);
        [player toggle];
        HARNESS_CHECK(playing);
    }
    spotify.isPaused = NO;
    [observer playerStateDidChange:SGPlayerState()];
    HARNESS_CHECK(!playing && !handoff);
    spotify.isPaused = YES;
    [player play:one];
    old = playing;
    [player leave];
    [center postNotificationName:AVPlayerItemDidPlayToEndTimeNotification object:old];
    HARNESS_CHECK(!playing && !player.song && !handoff && spotify.isPaused);
    HARNESS_CHECK(([spotify.future isEqual:@[@"queued", @"queued", @"next"]]));
    [player play:two];
    [player playWhole:two];
    spotify.URI = two.uri;
    spotify.isPaused = NO;
    [observer playerStateDidChange:SGPlayerState()];
    HARNESS_CHECK(!playing && player.playback == SGRDiscoverWhole);
    [center postNotificationName:UIApplicationWillResignActiveNotification object:nil];
    [center postNotificationName:UIApplicationDidEnterBackgroundNotification object:nil];
    [center postNotificationName:UIApplicationDidBecomeActiveNotification object:nil];
    HARNESS_CHECK(player.song == two && player.playback == SGRDiscoverWhole && !playing);
    spotify.URI = one.uri;
    [observer playerStateDidChange:SGPlayerState()];
    HARNESS_CHECK(player.playback == SGRDiscoverBusy && !playing);
    spotify.isPaused = YES;
    [observer playerStateDidChange:SGPlayerState()];
    HARNESS_CHECK(player.playback == SGRDiscoverPaused && !playing);
    [player toggle];
    HARNESS_CHECK(playing && player.playback == SGRDiscoverPlaying);
    [player leave];
    HARNESS_CHECK(!playing && [handoff isEqual:two.uri]);
}

int main(void) {
    @autoreleasepool {
        checkTabs();
        checkFeed();
        checkPlayback();
        puts("discover: ok");
    }
    return 0;
}
#endif

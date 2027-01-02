#import "DiscoverFeed.h"
#import "Redesigned/Explore/ExploreFeed.h"
#import "Shared/ArtistBlock/ArtistBlock.h"

@implementation SGRDiscoverSong
@end

static NSMutableOrderedSet *history(NSString *key) {
    NSArray *stored = [NSUserDefaults.standardUserDefaults arrayForKey:key];
    return SGRDiscoverHistoryValid(stored, [key isEqual:SGRKeyDiscoverDropped])
        ? [NSMutableOrderedSet orderedSetWithArray:stored] : [NSMutableOrderedSet orderedSet];
}

static void remember(NSMutableOrderedSet *items, NSString *uri, NSString *key, NSUInteger limit) {
    [items removeObject:uri];
    [items addObject:uri];
    if (items.count > limit) [items removeObjectAtIndex:0];
    SGPrefsWriteUnmemoized(^{ [NSUserDefaults.standardUserDefaults setObject:items.array forKey:key]; });
}

@implementation SGRDiscoverFeed {
    NSMutableOrderedSet *_seen, *_dropped;
    NSUInteger _generation;
}

- (instancetype)init {
    if (!(self = [super init])) return nil;
    _seen = history(SGRKeyDiscoverSeen);
    _dropped = history(SGRKeyDiscoverDropped);
    return self;
}

- (BOOL)wants:(SGRDiscoverSong *)song {
    if (!SGSpotifyValidURI(song.uri, @"track") || !song.title.length || !song.cover || !song.artists.count ||
        [_dropped containsObject:song.uri] || SGSongBlocked(song.uri)) return NO;
    BOOL blocked = SGHidden(SGKeyArtistBlock);
    for (NSString *uri in song.artists) {
        if ([_dropped containsObject:uri]) return NO;
        if (blocked && ([uri isEqual:song.artists.firstObject] || SGHidden(SGKeyArtistBlockFeatured)) && SGArtistBlocked(uri)) return NO;
    }
    return YES;
}

- (void)loadList:(NSUInteger)list {
    NSUInteger generation = ++_generation;
    _loading = YES;
    _songs = @[];
    __weak SGRDiscoverFeed *weakSelf = self;
    BOOL (^current)(void) = ^BOOL {
        SGRDiscoverFeed *feed = weakSelf;
        return feed && generation == feed->_generation;
    };
    SGRDiscoverLoadList(list, current, ^(NSArray<SGRDiscoverSong *> *songs) {
        SGRDiscoverFeed *feed = weakSelf;
        if (!current()) return;
        NSMutableSet *known = [NSMutableSet set];
        NSMutableArray *fresh = [NSMutableArray array], *seen = [NSMutableArray array];
        for (SGRDiscoverSong *song in songs) {
            if (![feed wants:song] || [known containsObject:song.uri]) continue;
            [known addObject:song.uri];
            NSMutableArray *pool = !list && [feed->_seen containsObject:song.uri] ? seen : fresh;
            [pool insertObject:song atIndex:arc4random_uniform((uint32_t)pool.count + 1)];
        }
        feed->_songs = fresh.count ? fresh : seen;
        feed->_loading = NO;
        if (feed.changed) feed.changed();
    });
}

- (void)close {
    _generation++;
    _loading = NO;
}

- (void)reached:(NSUInteger)index {
    if (index < _songs.count) remember(_seen, _songs[index].uri, SGRKeyDiscoverSeen, SGRDiscoverMaxSeen);
}

- (void)drop:(SGRDiscoverSong *)song artist:(BOOL)artist {
    if (![_songs containsObject:song]) return;
    remember(_dropped, artist ? song.artists.firstObject : song.uri, SGRKeyDiscoverDropped, SGRDiscoverMaxDropped);
    _songs = [_songs filteredArrayUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(SGRDiscoverSong *item, NSDictionary *bindings) {
        return [self wants:item];
    }]];
    if (self.changed) self.changed();
}
@end

#import <Foundation/Foundation.h>
#import "Core/SGPrefs.h"
#import "Shared/SpotifyMetadata/SGSpotifyAlbumIdentity.h"

#define SGRKeyDiscover @"spotifyglass.redesign.discover"
#define SGRKeyDiscoverRuns @"spotifyglass.redesign.discover.runs"
#define SGRKeyDiscoverDropped @"spotifyglass.redesign.discover.dropped"
#define SGRKeyDiscoverSeen @"spotifyglass.redesign.discover.seen"
#define SGRDiscoverChanged @"SGRDiscoverChanged"

static inline BOOL SGRDiscoverEnabled(void) { return SGFlag(SGRKeyDiscover, NO); }

enum { SGRDiscoverMaxSeen = 600, SGRDiscoverMaxDropped = 400 };
static inline BOOL SGRDiscoverHistoryValid(id value, BOOL dropped) {
    if (![value isKindOfClass:NSArray.class] || [value count] > (dropped ? SGRDiscoverMaxDropped : SGRDiscoverMaxSeen)) return NO;
    for (id uri in value)
        if (!SGSpotifyValidURI(uri, @"track") && !(dropped && SGSpotifyValidURI(uri, @"artist"))) return NO;
    return YES;
}

@interface SGRDiscoverSong : NSObject
@property (nonatomic, copy) NSString *uri, *title, *by, *source;
@property (nonatomic, copy) NSArray<NSString *> *artists;
@property (nonatomic, copy) NSURL *cover, *preview;
@end

@interface SGRDiscoverFeed : NSObject
@property (nonatomic, readonly) NSArray<SGRDiscoverSong *> *songs;
@property (nonatomic, readonly) BOOL loading;
@property (nonatomic, copy) dispatch_block_t changed;
- (void)loadList:(NSUInteger)list;
- (void)close;
- (void)reached:(NSUInteger)index;
- (void)drop:(SGRDiscoverSong *)song artist:(BOOL)artist;
@end

#import "ExploreFeed.h"
#import "Core/SGLocalize.h"
#import "Shared/SpotifyMetadata/SGSpotifyDiscography.h"
#import "Shared/VitrineDJ/SGDJSets.h"

static NSArray<NSArray<NSString *> *> *charts(void) {
    return @[
        @[SGL(@"explore.filter.hits", @"Hits"), @"37i9dQZF1DXcBWIGoYBM5M"],
        @[SGL(@"explore.filter.new_this_week", @"New this week"), @"37i9dQZF1DX4JAvHpjipBk"],
        @[SGL(@"radio.pop", @"Pop"), @"37i9dQZF1DWUa8ZRTfalHk"],
        @[SGL(@"discover.alternative", @"Alternative"), @"37i9dQZF1DX82GYcclJ3Ug"],
        @[SGL(@"discover.rnb", @"R&B"), @"37i9dQZF1DX4SBhb3fqCJd"],
        @[SGL(@"radio.hiphop", @"Hip-hop"), @"37i9dQZF1DX0XUsuxWHRQd"],
        @[SGL(@"discover.latin", @"Latin"), @"37i9dQZF1DX10zKzsJ2jva"],
        @[SGL(@"discover.country", @"Country"), @"37i9dQZF1DX1lVhptIYRda"],
        @[SGL(@"discover.dance", @"Dance"), @"37i9dQZF1DX4dyzvuaRJ0n"],
        @[SGL(@"radio.rock", @"Rock"), @"37i9dQZF1DXcF6B6QPhFDv"]
    ];
}

NSArray<NSString *> *SGRDiscoverLists(void) {
    NSMutableArray *lists = [NSMutableArray arrayWithObject:SGL(@"discover.for_you", @"For you")];
    for (NSArray *chart in charts()) [lists addObject:chart.firstObject];
    return lists;
}

static SGRDiscoverSong *songFrom(NSString *uri, NSArray *track, NSString *source) {
    enum { kName = 2, kAlbum = 3, kArtist = 4, kPreview = 15, kFileID = 1 };
    SGRDiscoverSong *song = [SGRDiscoverSong new];
    song.uri = uri;
    song.title = SGPBText(SGPBFirst(track, kName));
    song.cover = SGSpotifyAlbumCover(SGTrackMessage(track, kAlbum));
    if (!song.title.length || !song.cover) return nil;
    NSMutableArray *names = [NSMutableArray array], *uris = [NSMutableArray array];
    for (SGPBField *field in SGTrackFields(track, kArtist, 2)) {
        NSArray *artist = SGPBParse(field.payload);
        NSString *name = SGPBText(SGPBFirst(artist, kName)), *address = SGSpotifyEntityURI(artist, @"artist");
        if (!name.length || !address) continue;
        [names addObject:name];
        [uris addObject:address];
    }
    if (!uris.count) return nil;
    song.by = [names componentsJoinedByString:@", "];
    song.artists = uris;
    song.source = source;
    NSData *file = SGPBFirst(SGTrackMessage(track, kPreview), kFileID).payload;
    if (file.length == 20) {
        NSMutableString *url = [@"https://p.scdn.co/mp3-preview/" mutableCopy];
        const uint8_t *bytes = file.bytes;
        for (NSUInteger i = 0; i < file.length; i++) [url appendFormat:@"%02x", bytes[i]];
        song.preview = [NSURL URLWithString:url];
    }
    return song;
}

static void readPlaylist(NSString *uri, NSString *title, BOOL (^current)(void), void (^done)(NSArray *)) {
    SGSpotifyJSON([@"context-resolve/v1/" stringByAppendingString:uri], ^(id json, NSInteger status) {
        if (!current()) { done(@[]); return; }
        NSString *source = SGDJNameIn(json) ?: title;
        void (^describe)(NSArray *) = ^(NSArray *addresses) {
            if (!current()) { done(@[]); return; }
            NSMutableArray *tracks = [NSMutableArray array];
            const NSUInteger batch = 40;
            for (NSString *track in addresses) {
                if (SGSpotifyValidURI(track, @"track")) [tracks addObject:track];
                if (tracks.count == batch) break;
            }
            if (!tracks.count) { done(@[]); return; }
            SGSpotifyMetadataRequest(SGSpotifyExtendedMetadataPath, SGSpotifyExtensionRequest(tracks, @[@(SGSpotifyTrackV4)]),
                ^(NSData *data, NSInteger code, NSError *error) {
                    NSMutableArray *songs = [NSMutableArray array];
                    if (!error && code == 200)
                        SGSpotifyVisitEntityPage(data, [NSSet setWithArray:tracks], SGSpotifyTrackV4, @"Track", YES, ^BOOL(NSString *address, NSArray *fields) {
                            SGRDiscoverSong *song = songFrom(address, fields, source);
                            if (song) [songs addObject:song];
                            return NO;
                        });
                    dispatch_async(dispatch_get_main_queue(), ^{ done(songs); });
                });
        };
        NSArray *inlineTracks = SGDJTracksIn(json);
        id pages = [json isKindOfClass:NSDictionary.class] ? json[@"pages"] : nil;
        if (!inlineTracks.count && [pages isKindOfClass:NSArray.class]) for (id page in pages) {
            id url = [page isKindOfClass:NSDictionary.class] ? page[@"page_url"] : nil;
            if (![url isKindOfClass:NSString.class] || ![url hasPrefix:@"hm://"]) continue;
            SGSpotifyJSON([url substringFromIndex:@"hm://".length], ^(id next, NSInteger code) {
                describe(next ? SGDJTracksIn(@{@"pages": @[next]}) : nil);
            });
            return;
        }
        describe(inlineTracks);
    });
}

void SGRDiscoverLoadList(NSUInteger list, BOOL (^current)(void), void (^done)(NSArray<SGRDiscoverSong *> *)) {
    NSArray *lists = charts();
    if (list) {
        NSArray *chart = lists[list - 1];
        readPlaylist([@"spotify:playlist:" stringByAppendingString:chart.lastObject], chart.firstObject, current, done);
        return;
    }
    SGSpotifyJSON(@"playlist/v2/section/0JQ5DACFo5h0jxzOyHOsIf", ^(id json, NSInteger status) {
        if (!current()) return;
        NSMutableDictionary *sources = [NSMutableDictionary dictionary];
        for (NSString *uri in SGDJPlaylistsIn(json))
            if (SGSpotifyValidURI(uri, @"playlist")) sources[uri] = SGRDiscoverLists().firstObject;
        for (NSUInteger i = 0; i < 2; i++) {
            NSArray *chart = lists[i];
            sources[[@"spotify:playlist:" stringByAppendingString:chart.lastObject]] = chart.firstObject;
        }
        dispatch_group_t group = dispatch_group_create();
        NSMutableArray *songs = [NSMutableArray array];
        for (NSString *uri in sources) {
            dispatch_group_enter(group);
            readPlaylist(uri, sources[uri], current, ^(NSArray *found) {
                [songs addObjectsFromArray:found];
                dispatch_group_leave(group);
            });
        }
        dispatch_group_notify(group, dispatch_get_main_queue(), ^{ done(songs); });
    });
}

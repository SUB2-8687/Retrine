#import "DiscoverFeed.h"

typedef NS_ENUM(NSInteger, SGRDiscoverPlayback) {
    SGRDiscoverIdle, SGRDiscoverLoading, SGRDiscoverPlaying, SGRDiscoverPaused,
    SGRDiscoverBusy, SGRDiscoverUnavailable, SGRDiscoverWhole
};

@interface SGRDiscoverPlayer : NSObject
@property (nonatomic, readonly) SGRDiscoverPlayback playback;
@property (nonatomic, readonly) double progress;
@property (nonatomic, readonly) SGRDiscoverSong *song;
@property (nonatomic, copy) dispatch_block_t finished;
- (void)play:(SGRDiscoverSong *)song;
- (void)toggle;
- (void)playWhole:(SGRDiscoverSong *)song;
- (void)suspend;
- (void)leave;
@end

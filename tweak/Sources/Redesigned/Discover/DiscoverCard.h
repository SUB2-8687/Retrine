#import <UIKit/UIKit.h>
#import "DiscoverPreview.h"

typedef NS_ENUM(NSInteger, SGRDiscoverAsk) {
    SGRDiscoverAskPause, SGRDiscoverAskWhole, SGRDiscoverAskArtist, SGRDiscoverAskSave,
    SGRDiscoverAskDrop, SGRDiscoverAskExclude
};

@interface SGRDiscoverCard : UICollectionViewCell
@property (nonatomic, strong) SGRDiscoverSong *song;
@property (nonatomic, copy) void (^asked)(SGRDiscoverAsk what);
- (void)showPlayer:(SGRDiscoverPlayer *)player;
@end

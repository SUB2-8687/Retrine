#import "Redesigned/Discover/DiscoverFeed.h"

NSArray<NSString *> *SGRDiscoverLists(void);
void SGRDiscoverLoadList(NSUInteger list, BOOL (^current)(void), void (^done)(NSArray<SGRDiscoverSong *> *songs));

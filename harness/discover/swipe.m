#import "../harness-wait.h"
#import "Redesigned/Discover/DiscoverPage.h"
#import "Redesigned/Discover/DiscoverCard.h"
#import "Redesigned/Discover/DiscoverLine.h"
#import "Redesigned/Kit/SGRCoverRead.h"
#import "Shared/Lyrics/Lyrics.h"
#import "Shared/Player/PlayerState.h"
#import "Shared/SpotifyMetadata/SGSpotifyMetadata.h"

NSNotificationName const SGPlayerBarMovedNotification = @"bar";
NSNotificationName const SGAccountDidChange = @"account";
NSNotificationName const SGKaraokeLinesKeptNotification = @"lyrics";
extern BOOL DiscoverClipRunning(void);
static BOOL playerOpen;
static NSInteger delayMs;
BOOL SGPlayerIsOpen(void) { return playerOpen; }
BOOL SGViewShown(UIView *view) { return view.window != nil; }
BOOL SGRReduceMotion(void) { return YES; }
CGRect SGRTabBarGlassRow(UIView *host) { return CGRectNull; }
UIView *SGRNowPlayingCardSource(UIView **glass) { return nil; }
UIView *SGRNowPlayingRadioMini(void) { return nil; }
static NSString *const firstURI = @"spotify:track:0123456789abcdefghijkl", *const nextURI = @"spotify:track:123456789abcdefghijklm";
void SGSpotifyJSON(NSString *path, void (^done)(id, NSInteger)) {
    NSArray *tracks = @[@{@"uri": firstURI}, @{@"uri": nextURI}];
    done([path hasPrefix:@"context-resolve/v1/"] ? @{@"pages": @[@{@"tracks": tracks}]} : @{}, 200);
}
dispatch_block_t SGSpotifyMetadataRequest(NSString *path, NSData *body, SGSpotifyMetadataReply done) {
    NSData *status = SGPBSerialize(@[SGPBVarint(1, 200)]);
    NSMutableArray *reply = [NSMutableArray arrayWithObjects:SGPBBytes(1, status), SGPBVarint(2, 10), nil];
    for (NSString *uri in @[firstURI, nextURI]) {
        NSData *artist = SGPBSerialize(@[SGPBBytes(1, [NSMutableData dataWithLength:16]), SGPBString(2, @"Artist")]);
        NSData *image = SGPBSerialize(@[SGPBBytes(1, [NSMutableData dataWithLength:20])]);
        NSData *album = SGPBSerialize(@[SGPBBytes(9, image)]);
        NSData *track = SGPBSerialize(@[SGPBString(2, [uri isEqual:firstURI] ? @"A" : @"B"), SGPBBytes(3, album),
                                        SGPBBytes(4, artist), SGPBBytes(15, image)]);
        NSData *any = SGPBSerialize(@[SGPBString(1, @"type.googleapis.com/spotify.metadata.Track"), SGPBBytes(2, track)]);
        [reply addObject:SGPBBytes(3, SGPBSerialize(@[SGPBBytes(1, status), SGPBString(2, uri), SGPBBytes(3, any)]))];
    }
    done(SGPBSerialize(@[SGPBBytes(2, SGPBSerialize(reply))]), 200, nil);
    return ^{};
}
BOOL SGArtistFollowing(UIView *owner, NSString *uri, BOOL *liked, dispatch_block_t changed) { return NO; }
BOOL SGRemoveLikedTracks(NSArray *tracks, void (^done)(BOOL)) { return NO; }
BOOL SGLikeTrackURI(NSString *uri) { return NO; }
NSProgress *SGRLoadTrackCover(NSURL *url, void (^done)(UIImage *)) {
    done([UIImage systemImageNamed:@"music.note"]);
    return nil;
}
BOOL SGRCoverRead(UIImage *image, void (^done)(SGRCoverReading *)) { return NO; }
NSInteger SGKaraokeDelayMs(void) { return delayMs; }
NSArray *SGKaraokeLinesForTrack(NSString *track) {
    return SGKaraokeEstimatedLines(@[@9000, @10000], @[@"Before", @"After"]);
}
void SGKaraokeRequestLyrics(NSString *track) {}
id SGKaraokeAcquireReader(void) { return nil; }

static UIButton *previewControl(SGRDiscoverCard *card) {
    for (UIView *view in card.contentView.subviews)
        if ([view isKindOfClass:UIButton.class] && [@[@"Play", @"Pause"] containsObject:view.accessibilityLabel]) return (id)view;
    return nil;
}

static void checkRecovery(SGRDiscoverCard *card, dispatch_block_t done) {
    SGRDiscoverLine *line = nil;
    UIProgressView *progress = nil;
    for (UIView *view in card.contentView.subviews) {
        if ([view isKindOfClass:SGRDiscoverLine.class]) line = (id)view;
        if ([view isKindOfClass:UIProgressView.class]) progress = (id)view;
    }
    HARNESS_CHECK(line && progress);
    playerOpen = YES;
    HarnessWhen(@"preview silenced under player", ^BOOL { return !DiscoverClipRunning(); }, ^{
        playerOpen = NO;
        HarnessWhen(@"preview UI recovered after player dismissal", ^BOOL {
            return [previewControl(card).accessibilityLabel isEqual:@"Play"];
        }, ^{
            delayMs = 100;
            card.asked(SGRDiscoverAskWhole);
            HarnessWhen(@"positive lyric delay", ^BOOL {
                return [line.text isEqual:@"Before"] && progress.progress == 0.25f && previewControl(card).hidden;
            }, ^{
                NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
                [center postNotificationName:UIApplicationWillResignActiveNotification object:nil];
                delayMs = -100;
                [center postNotificationName:UIApplicationDidBecomeActiveNotification object:nil];
                HarnessWhen(@"full track and negative lyric delay on return", ^BOOL {
                    return [line.text isEqual:@"After"] && progress.progress == 0.25f && !DiscoverClipRunning();
                }, done);
            });
        });
    });
}

@interface DiscoverScene : UIResponder <UIWindowSceneDelegate>
@property (nonatomic, strong) UIWindow *window;
@end
@implementation DiscoverScene
- (void)scene:(UIScene *)scene willConnectToSession:(UISceneSession *)session options:(UISceneConnectionOptions *)options {
    self.window = [[UIWindow alloc] initWithWindowScene:(UIWindowScene *)scene];
    self.window.traitOverrides.displayScale = 2;
    SGSetEnabled(SGRKeyDiscover, YES);
    SGRDiscoverPage *page = [SGRDiscoverPage new];
    self.window.rootViewController = page;
    [self.window makeKeyAndVisible];
    UICollectionView *pages = nil;
    for (UIView *child in page.view.subviews) if ([child isKindOfClass:UICollectionView.class]) pages = (id)child;
    HARNESS_CHECK(pages && pages.pagingEnabled);
    HarnessWhen(@"first song", ^BOOL {
        return [pages numberOfItemsInSection:0] == 2 && DiscoverClipRunning() &&
            [previewControl((id)pages.visibleCells.firstObject).accessibilityLabel isEqual:@"Pause"];
    }, ^{
        SGRDiscoverCard *first = (id)pages.visibleCells.firstObject;
        HARNESS_CHECK(first.song.preview && first.song.title.length && CGRectEqualToRect(first.bounds, (CGRect){CGPointZero, pages.bounds.size}));
        NSString *title = first.song.title;
        [previewControl(first) sendActionsForControlEvents:UIControlEventTouchUpInside];
        HARNESS_CHECK(!DiscoverClipRunning());
        [pages.delegate scrollViewWillBeginDragging:pages];
        [pages setContentOffset:CGPointMake(0, 12) animated:NO];
        [pages setContentOffset:CGPointZero animated:NO];
        [pages.delegate scrollViewDidEndDragging:pages willDecelerate:NO];
        HARNESS_CHECK(!DiscoverClipRunning());
        [pages.delegate scrollViewWillBeginDragging:pages];
        [pages setContentOffset:CGPointMake(0, pages.bounds.size.height) animated:NO];
        [pages.delegate scrollViewDidEndDecelerating:pages];
        HarnessWhen(@"next song", ^BOOL {
            SGRDiscoverCard *card = [pages cellForItemAtIndexPath:[NSIndexPath indexPathForItem:1 inSection:0]];
            return card.window && card.song.title.length && ![card.song.title isEqual:title] &&
                DiscoverClipRunning() && [previewControl(card).accessibilityLabel isEqual:@"Pause"];
        }, ^{
            checkRecovery([pages cellForItemAtIndexPath:[NSIndexPath indexPathForItem:1 inSection:0]], ^{
                [page scrollToTop];
                HARNESS_CHECK(pages.contentOffset.y == 0);
                self.window.rootViewController = [UIViewController new];
                HarnessWhen(@"Discover dismissal", ^BOOL { return !page.view.window && !DiscoverClipRunning(); }, ^{
                    puts("discover swipe: ok");
                    exit(0);
                });
            });
        });
    });
}
@end

int main(int argc, char **argv) {
    @autoreleasepool { return UIApplicationMain(argc, argv, nil, nil); }
}

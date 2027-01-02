#import "DiscoverPage.h"
#import "DiscoverCard.h"
#import "Core/SGLocalize.h"
#import "Core/SGTopController.h"
#import "Redesigned/Explore/ExploreFeed.h"
#import "Redesigned/Kit/SGRTokens.h"
#import "Redesigned/Navbar/Navbar.h"
#import "Redesigned/NowPlayingBar/NowPlayingBar.h"
#import "Settings/SGPageStyle.h"
#import "Shared/Account/SGAccountScope.h"
#import "Shared/Navigation/Links.h"
#import "Shared/Player/PlayerEvents.h"

@interface SGRDiscoverPage () <UICollectionViewDataSource, UICollectionViewDelegate>
@end

@implementation SGRDiscoverPage {
    SGRDiscoverFeed *_feed;
    SGRDiscoverPlayer *_player;
    UICollectionView *_pages;
    UICollectionViewFlowLayout *_layout;
    UILabel *_title;
    UIScrollView *_chips;
    NSArray<UIButton *> *_lists;
    NSUInteger _index, _list;
    UIActivityIndicatorView *_wait;
    UIButton *_retry;
    NSTimer *_clock;
    BOOL _visible, _advancing;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.accessibilityIdentifier = @"retrine.discover";
    self.view.backgroundColor = UIColor.blackColor;
    self.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;
    _title = [UILabel new];
    _title.textColor = UIColor.whiteColor;
    _title.font = [UIFont systemFontOfSize:30 weight:UIFontWeightBold];
    _title.text = SGL(@"discover.title", @"Discover");
    _title.accessibilityTraits = UIAccessibilityTraitHeader;
    [self.view addSubview:_title];
    _chips = [UIScrollView new];
    _chips.showsHorizontalScrollIndicator = NO;
    _chips.scrollsToTop = NO;
    [self.view addSubview:_chips];
    NSMutableArray *chips = [NSMutableArray array];
    for (NSString *name in SGRDiscoverLists()) {
        UIButtonConfiguration *style = UIButtonConfiguration.grayButtonConfiguration;
        style.cornerStyle = UIButtonConfigurationCornerStyleCapsule;
        style.title = name;
        style.baseForegroundColor = UIColor.whiteColor;
        UIButton *chip = [UIButton buttonWithConfiguration:style primaryAction:nil];
        [chip addTarget:self action:@selector(pick:) forControlEvents:UIControlEventTouchUpInside];
        chip.tag = chips.count;
        [chips addObject:chip];
        [_chips addSubview:chip];
    }
    _lists = chips;
    _layout = [UICollectionViewFlowLayout new];
    _layout.minimumLineSpacing = 0;
    _layout.minimumInteritemSpacing = 0;
    _pages = [[UICollectionView alloc] initWithFrame:CGRectZero collectionViewLayout:_layout];
    _pages.accessibilityIdentifier = @"retrine.discover.pages";
    _pages.pagingEnabled = YES;
    _pages.alwaysBounceVertical = YES;
    _pages.showsVerticalScrollIndicator = NO;
    _pages.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    _pages.delegate = self;
    _pages.dataSource = self;
    [_pages registerClass:SGRDiscoverCard.class forCellWithReuseIdentifier:@"song"];
    _pages.refreshControl = [UIRefreshControl new];
    [_pages.refreshControl addTarget:self action:@selector(reload) forControlEvents:UIControlEventValueChanged];
    [self.view addSubview:_pages];
    _wait = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleLarge];
    [self.view addSubview:_wait];
    _retry = [UIButton buttonWithType:UIButtonTypeSystem];
    [_retry setTitle:SGL(@"settings.headgestures.teach.try_again", @"Try again") forState:UIControlStateNormal];
    [_retry addTarget:self action:@selector(reload) forControlEvents:UIControlEventTouchUpInside];
    _retry.hidden = YES;
    [self.view addSubview:_retry];
    NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
    [center addObserver:self selector:@selector(layoutChanged:) name:SGPlayerBarMovedNotification object:nil];
    [center addObserver:self selector:@selector(accountChanged:) name:SGAccountDidChange object:nil];
    [center addObserver:self selector:@selector(resigned:) name:UIApplicationWillResignActiveNotification object:nil];
    [center addObserver:self selector:@selector(resigned:) name:UIApplicationDidEnterBackgroundNotification object:nil];
    [center addObserver:self selector:@selector(resigned:) name:SGRDiscoverForgotten object:nil];
    [center addObserver:self selector:@selector(active:) name:UIApplicationDidBecomeActiveNotification object:nil];
}

- (void)layoutChanged:(NSNotification *)note { [self.view setNeedsLayout]; }
- (void)accountChanged:(NSNotification *)note {
    if (!_visible) return;
    [self close];
    if (self.view.window && SGRDiscoverEnabled()) [self start];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGRect bounds = self.view.safeAreaLayoutGuide.layoutFrame;
    if (CGRectIsEmpty(bounds)) return;
    CGFloat left = CGRectGetMinX(bounds), top = CGRectGetMinY(bounds), width = bounds.size.width;
    CGFloat bottom = CGRectGetMaxY(bounds);
    CGRect row = SGRTabBarGlassRow(self.view);
    if (CGRectIntersectsRect(bounds, row)) bottom = MIN(bottom, CGRectGetMinY(row));
    UIView *mini = SGRNowPlayingRadioMini();
    if (!SGViewShown(mini)) SGRNowPlayingCardSource(&mini);
    if (SGViewShown(mini) && mini.window == self.view.window)
        bottom = MIN(bottom, CGRectGetMinY([self.view convertRect:mini.bounds fromView:mini]));
    const CGFloat margin = 16, header = 44, chipHeight = 36, gap = 8;
    _title.hidden = bottom - top < 400;
    _title.frame = CGRectMake(left + margin, top, MAX(0, width - 2 * margin), header);
    _chips.frame = CGRectMake(left, top + (_title.hidden ? 0 : header), width, chipHeight);
    CGFloat x = margin;
    for (UIButton *chip in _lists) {
        CGFloat w = ceil(chip.intrinsicContentSize.width);
        chip.frame = CGRectMake(x, 0, w, chipHeight);
        x += w + gap;
    }
    _chips.contentSize = CGSizeMake(x + margin - gap, chipHeight);
    CGFloat y = CGRectGetMaxY(_chips.frame) + gap;
    CGRect frame = CGRectMake(left, y, width, MAX(0, bottom - y));
    if (!CGRectEqualToRect(frame, _pages.frame) && !CGRectIsEmpty(frame)) {
        _pages.frame = frame;
        _layout.itemSize = frame.size;
        _pages.contentOffset = CGPointMake(0, _index * frame.size.height);
        _advancing = NO;
    }
    _wait.center = _pages.center;
    _retry.frame = CGRectMake(left, CGRectGetMidY(frame) - 22, width, 44);
}

- (BOOL)covered {
    return SGPlayerIsOpen() || self.view.window.rootViewController.presentedViewController || self.presentedViewController;
}

- (BOOL)canPlay {
    return _visible && SGRDiscoverEnabled() && SGViewShown(self.viewIfLoaded) && ![self covered] &&
        UIApplication.sharedApplication.applicationState == UIApplicationStateActive;
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    if (_visible) [self active:nil];
    else [self start];
}

- (void)start {
    if (_visible || !SGRDiscoverEnabled()) return;
    _visible = YES;
    __weak SGRDiscoverPage *weakSelf = self;
    _player = [SGRDiscoverPlayer new];
    _player.finished = ^{ [weakSelf finished]; };
    _feed = [SGRDiscoverFeed new];
    _feed.changed = ^{ [weakSelf takeSongs]; };
    [self reload];
    [self active:nil];
}

- (void)active:(NSNotification *)note {
    if (!_visible || _clock || UIApplication.sharedApplication.applicationState != UIApplicationStateActive) return;
    __weak SGRDiscoverPage *weakSelf = self;
    _clock = [NSTimer timerWithTimeInterval:1.0 / 15 repeats:YES block:^(NSTimer *timer) { [weakSelf tick]; }];
    [NSRunLoop.mainRunLoop addTimer:_clock forMode:NSRunLoopCommonModes];
}

- (void)resigned:(NSNotification *)note {
    [_clock invalidate];
    _clock = nil;
    _advancing = NO;
    [_player suspend];
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    if ([self covered]) [self resigned:nil];
    else [self close];
}

- (void)close {
    if (!_visible) return;
    _visible = NO;
    [self resigned:nil];
    [self silence];
    [_feed close];
    _feed = nil;
    _player = nil;
    [_wait stopAnimating];
    [_pages.refreshControl endRefreshing];
    [_pages reloadData];
}

- (void)dealloc {
    [_clock invalidate];
    [NSNotificationCenter.defaultCenter removeObserver:self];
}

- (void)silence {
    [_player leave];
    for (SGRDiscoverCard *card in _pages.visibleCells) [card showPlayer:nil];
}

- (void)tick {
    if (!SGRDiscoverEnabled() || !self.view.window) {
        [self close];
        if (!SGRDiscoverEnabled()) SGRRefreshTabBar();
        return;
    }
    if (![self canPlay]) {
        [_player suspend];
        return;
    }
    if (!_player.song && !_pages.tracking && !_pages.decelerating && !_advancing) [self settled];
    SGRDiscoverCard *card = [_pages cellForItemAtIndexPath:[NSIndexPath indexPathForItem:_index inSection:0]];
    if (card.song == _player.song) [card showPlayer:_player];
}

- (void)pick:(UIButton *)chip {
    _list = chip.tag;
    [_chips scrollRectToVisible:chip.frame animated:!SGRReduceMotion()];
    [self reload];
}

- (void)reload {
    if (!_visible) return;
    [self silence];
    _index = 0;
    _advancing = NO;
    for (UIButton *chip in _lists) {
        chip.selected = chip.tag == (NSInteger)_list;
        UIButtonConfiguration *style = chip.configuration;
        style.baseForegroundColor = chip.selected ? UIColor.blackColor : UIColor.whiteColor;
        style.background.backgroundColor = chip.selected ? UIColor.whiteColor : [UIColor.whiteColor colorWithAlphaComponent:0.15];
        chip.configuration = style;
    }
    _retry.hidden = YES;
    [_wait startAnimating];
    [_feed loadList:_list];
    [_pages reloadData];
}

- (void)takeSongs {
    [_pages.refreshControl endRefreshing];
    [_wait stopAnimating];
    _retry.hidden = _feed.songs.count > 0;
    _index = _feed.songs.count ? MIN(_index, _feed.songs.count - 1) : 0;
    [_pages reloadData];
    [self.view layoutIfNeeded];
    [_pages layoutIfNeeded];
    [_pages setContentOffset:CGPointMake(0, _index * _pages.bounds.size.height) animated:NO];
    [self settled];
}

- (NSInteger)collectionView:(UICollectionView *)collectionView numberOfItemsInSection:(NSInteger)section {
    return _feed.songs.count;
}

- (UICollectionViewCell *)collectionView:(UICollectionView *)collectionView cellForItemAtIndexPath:(NSIndexPath *)path {
    SGRDiscoverCard *card = [collectionView dequeueReusableCellWithReuseIdentifier:@"song" forIndexPath:path];
    SGRDiscoverSong *song = _feed.songs[path.item];
    card.song = song;
    __weak SGRDiscoverPage *weakSelf = self;
    card.asked = ^(SGRDiscoverAsk what) { [weakSelf ask:what song:song]; };
    return card;
}

- (void)ask:(SGRDiscoverAsk)what song:(SGRDiscoverSong *)song {
    if (!_visible || !SGRDiscoverEnabled() || _index >= _feed.songs.count || _feed.songs[_index] != song) return;
    if (what == SGRDiscoverAskDrop || what == SGRDiscoverAskExclude) {
        [self silence];
        [_feed drop:song artist:what == SGRDiscoverAskExclude];
    } else if (what == SGRDiscoverAskArtist || what == SGRDiscoverAskSave) {
        if (!SGRDiscoverLeaveForLink()) return;
        if (what == SGRDiscoverAskArtist) SGOpenSpotifyURI([NSURL URLWithString:song.artists.firstObject]);
        else SGAddTracksToPlaylist(@[song.uri]);
    } else if ([self canPlay]) {
        [self active:nil];
        if (what == SGRDiscoverAskWhole) [_player playWhole:song];
        else if (_player.song != song) [_player play:song];
        else [_player toggle];
    }
}

- (void)scrollToTop {
    [_pages setContentOffset:CGPointZero animated:NO];
    [self settled];
}

- (void)finished {
    if (![self canPlay] || _pages.tracking || _pages.decelerating || _index >= _feed.songs.count) return;
    if (!SGEnabled(SGRKeyDiscoverRuns)) { [_player play:_feed.songs[_index]]; return; }
    if (_index + 1 == _feed.songs.count) return;
    _advancing = !SGRReduceMotion();
    [_pages setContentOffset:CGPointMake(0, (_index + 1) * _pages.bounds.size.height) animated:_advancing];
    if (!_advancing) [self settled];
}

- (void)settled {
    _advancing = NO;
    if (!_feed.songs.count || _pages.bounds.size.height <= 0) return;
    NSInteger index = lround(_pages.contentOffset.y / _pages.bounds.size.height);
    if (index < 0 || index >= (NSInteger)_feed.songs.count) return;
    _index = index;
    if (![self canPlay] || _player.song == _feed.songs[_index]) return;
    [self active:nil];
    [_feed reached:_index];
    [_player play:_feed.songs[_index]];
}

- (void)scrollViewDidEndDecelerating:(UIScrollView *)scroll { [self settled]; }
- (void)scrollViewDidEndDragging:(UIScrollView *)scroll willDecelerate:(BOOL)decelerate {
    if (!decelerate) [self settled];
}
- (void)scrollViewDidEndScrollingAnimation:(UIScrollView *)scroll { if (_advancing) [self settled]; }
- (void)scrollViewWillBeginDragging:(UIScrollView *)scroll {
    _advancing = NO;
}
@end

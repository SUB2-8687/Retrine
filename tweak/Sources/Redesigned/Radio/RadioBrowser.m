#import "RadioBrowser.h"
#import "RadioPlayer.h"
#import "RadioDirectory.h"
#import "RadioArtwork.h"
#import "RadioNowPlaying.h"
#import "RadioMusic.h"
#import "Redesigned/Navbar/Navbar.h"
#import "Redesigned/NowPlayingBar/NowPlayingBar.h"
#import "Redesigned/Theme/AppLook.h"
#import "Core/SGLocalize.h"
#import "Core/SGTopController.h"
#import "Core/SGGlass.h"
#import "Core/SGVisualMode.h"
#import "Redesigned/Kit/SGRTokens.h"
#import "Redesigned/Kit/SGRGlass.h"
#import "Redesigned/Kit/SGRRestyle.h"
#import "Settings/SGPageStyle.h"

NSString *SGRRadioFilterName(SGRRadioFilter filter) {
    switch (filter) {
        case SGRRadioAll: return SGL(@"radio.all", @"All");
        case SGRRadioChill: return SGL(@"radio.chill", @"Chill");
        case SGRRadioFocus: return SGL(@"radio.focus", @"Focus");
        case SGRRadioEnergy: return SGL(@"radio.energy", @"Energy");
        case SGRRadioSleep: return SGL(@"radio.sleep", @"Sleep");
        case SGRRadioElectronic: return SGL(@"radio.electronic", @"Electronic");
        case SGRRadioIndie: return SGL(@"radio.indie", @"Indie");
        case SGRRadioJazz: return SGL(@"radio.jazz", @"Jazz");
        case SGRRadioClassical: return SGL(@"radio.classical", @"Classical");
        case SGRRadioHipHop: return SGL(@"radio.hiphop", @"Hip-hop");
        case SGRRadioLoFi: return SGL(@"radio.lofi", @"Lo-fi");
        case SGRRadioRock: return SGL(@"radio.rock", @"Rock");
        case SGRRadioPop: return SGL(@"radio.pop", @"Pop");
        case SGRRadioWorld: return SGL(@"radio.world", @"World");
        case SGRRadioAmbient: return SGL(@"radio.ambient", @"Ambient");
        case SGRRadioFilterCount: break;
    }
    return nil;
}

static NSLocale *displayLocale(void) {
    return [NSLocale localeWithLocaleIdentifier:SGLanguage()];
}

static UILabel *label(UIView *parent, UIFontTextStyle style, UIFontWeight weight) {
    UILabel *view = [UILabel new];
    view.font = SGCategoryCappedFont(style, weight, UIContentSizeCategoryLarge);
    view.textColor = SGRPrimary();
    [parent addSubview:view];
    return view;
}

static UIButton *button(UIView *parent, NSString *symbol, NSString *title, id target, SEL action) {
    UIButton *view = [UIButton buttonWithType:UIButtonTypeSystem];
    view.tintColor = SGRPrimary();
    [view setImage:[UIImage systemImageNamed:symbol] forState:UIControlStateNormal];
    view.accessibilityLabel = title;
    [view addTarget:target action:action forControlEvents:UIControlEventTouchUpInside];
    [parent addSubview:view];
    return view;
}

@interface SGRStationCard : UIControl
@property (nonatomic, readonly) SGRStation *station;
- (void)configure:(SGRStation *)station stations:(NSArray *)stations;
- (void)loadImage;
@end

@implementation SGRStationCard {
    UILabel *_name, *_style, *_live, *_location;
    UIImageView *_art;
    NSArray *_stations;
}

+ (Class)layerClass { return CAGradientLayer.class; }

- (instancetype)initWithStation:(SGRStation *)station stations:(NSArray *)stations {
    if (!(self = [super initWithFrame:CGRectZero])) return nil;
    self.isAccessibilityElement = YES;
    self.layer.cornerCurve = kCACornerCurveContinuous;
    self.clipsToBounds = YES;
    CAGradientLayer *gradient = (id)self.layer;
    gradient.startPoint = CGPointMake(1, 0);
    gradient.endPoint = CGPointMake(0, 1);
    gradient.colors = SGRRadioPalette(station);
    _art = [UIImageView new];
    _art.contentMode = UIViewContentModeScaleAspectFit;
    _art.layer.cornerRadius = SGRRadiusCover;
    _art.clipsToBounds = YES;
    [self addSubview:_art];
    _live = label(self, UIFontTextStyleCaption1, UIFontWeightBold);
    _name = label(self, UIFontTextStyleHeadline, UIFontWeightBold);
    _name.numberOfLines = 2;
    _name.adjustsFontSizeToFitWidth = YES;
    _name.minimumScaleFactor = .75;
    _style = label(self, UIFontTextStyleCaption1, UIFontWeightSemibold);
    _style.adjustsFontSizeToFitWidth = YES;
    _style.minimumScaleFactor = .75;
    _location = label(self, UIFontTextStyleCaption1, UIFontWeightMedium);
    _location.adjustsFontSizeToFitWidth = YES;
    _location.minimumScaleFactor = .72;
    _location.textColor = _live.textColor = _name.textColor = _style.textColor = UIColor.whiteColor;
    [self addTarget:self action:@selector(selectStation) forControlEvents:UIControlEventTouchUpInside];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(refresh:) name:SGRRadioDidChange object:nil];
    [self configure:station stations:stations];
    return self;
}

- (void)configure:(SGRStation *)station stations:(NSArray *)stations {
    _stations = stations;
    CGFloat radius = SGRLookNow().square || SGCurrentVisualMode() == SGModePixelCity ? 2 : SGRRadiusCard;
    if (self.layer.cornerRadius != radius) self.layer.cornerRadius = radius;
    if (_station == station) return;
    _station = station;
    _art.image = nil;
    _name.text = station.name;
    NSString *genre = SGRRadioFilterName(station.genre);
    _style.text = station.mood ? [NSString stringWithFormat:@"%@ · %@", genre, SGRRadioFilterName(station.mood)] : genre;
    NSString *place = station.region.length ? [NSString stringWithFormat:@"%@ · %@", station.region, station.countryCode] : station.countryCode;
    _location.text = [NSString stringWithFormat:@"%@ · %@", place, [displayLocale() localizedStringForLanguageCode:station.languageCode] ?: station.languageCode];
    self.accessibilityLabel = [NSString stringWithFormat:@"%@, %@, %@", _name.text, _location.text, _style.text];
    [self refresh:nil];
    [self setNeedsLayout];
}

- (void)loadImage {
    if (_art.image) return;
    __weak typeof(self) weakSelf = self;
    SGRStation *station = _station;
    SGRRadioArtwork(station, YES, ^(UIImage *image) {
        SGRStationCard *card = weakSelf;
        if (card.station == station) card->_art.image = image;
    });
}

- (void)refresh:(NSNotification *)note {
    SGRRadioPlayer *radio = SGRRadioPlayer.shared;
    BOOL selected = [radio.station.stationID isEqual:_station.stationID];
    NSString *live = SGL(@"radio.live", @"Live");
    _live.text = selected ? [@"●  " stringByAppendingString:radio.status] : [@"▶  " stringByAppendingString:live];
    self.accessibilityValue = selected ? radio.status : live;
    self.accessibilityTraits = UIAccessibilityTraitButton | (selected ? UIAccessibilityTraitSelected : 0);
}

- (void)selectStation {
    SGRRadioPlayer *radio = SGRRadioPlayer.shared;
    if ([radio.station.stationID isEqual:_station.stationID]) [radio toggle];
    else [radio play:_station inStations:_stations];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    if (CGRectIsEmpty(self.bounds)) return;
    CGFloat w = self.bounds.size.width, h = self.bounds.size.height, pad = SGRGrid * 1.5;
    CGFloat width = MAX(0, w - 2 * pad);
    CGFloat side = MIN(width, MIN(h/3, SGRActionHeight));
    _art.frame = CGRectMake(w - side - pad, pad, side, side);
    _live.frame = CGRectMake(pad, pad, MAX(0, width - side - pad), _live.font.lineHeight);
    _location.frame = CGRectMake(pad, h - pad - _location.font.lineHeight, width, _location.font.lineHeight);
    _style.frame = CGRectMake(pad, CGRectGetMinY(_location.frame) - _style.font.lineHeight, width, _style.font.lineHeight);
    CGFloat height = width ? ceil([_name sizeThatFits:CGSizeMake(width, CGFLOAT_MAX)].height) : 0;
    _name.frame = CGRectMake(pad, CGRectGetMinY(_style.frame) - height - SGRGrid / 2, width, height);
}
@end

@interface SGRRadioShelf : UIView
@end

static void showHomeBrowser(UIWindow *window);

@implementation SGRRadioShelf {
    UIButton *_open;
    UIScrollView *_rail;
    NSArray<SGRStationCard *> *_cards;
}
- (instancetype)initWithFrame:(CGRect)frame {
    if (!(self = [super initWithFrame:frame])) return nil;
    self.accessibilityIdentifier = @"radio.shelf";
    _open = [UIButton buttonWithType:UIButtonTypeSystem];
    _open.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeading;
    _open.titleLabel.font = SGCategoryCappedFont(UIFontTextStyleTitle2, UIFontWeightBold, UIContentSizeCategoryLarge);
    [_open setTitleColor:SGRPrimary() forState:UIControlStateNormal];
    NSString *title = SGL(@"radio.title", @"Radio");
    [_open setTitle:[title stringByAppendingString:@"  ›"] forState:UIControlStateNormal];
    _open.accessibilityLabel = title;
    [_open addTarget:self action:@selector(browse) forControlEvents:UIControlEventTouchUpInside];
    [self addSubview:_open];
    _rail = [UIScrollView new];
    _rail.showsHorizontalScrollIndicator = NO;
    [self addSubview:_rail];
    NSMutableArray *cards = [NSMutableArray array];
    NSArray *stations = [[SGRRadioQuery new] matches:SGRStations(SGRRadioAll)];
    for (SGRStation *entry in stations) {
        SGRStationCard *card = [[SGRStationCard alloc] initWithStation:entry stations:stations];
        [card loadImage];
        [cards addObject:card];
        [_rail addSubview:card];
    }
    _cards = cards;
    return self;
}

- (void)browse { showHomeBrowser(self.window); }

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat width = self.bounds.size.width;
    _open.frame = CGRectMake(SGRSideMargin, 0, MAX(0, width - 2 * SGRSideMargin), SGRActionHeight);
    CGFloat height = MAX(0, self.bounds.size.height - SGRActionHeight - 2 * SGRGrid);
    _rail.frame = CGRectMake(0, SGRActionHeight, width, height);
    CGFloat x = SGRSideMargin;
    for (SGRStationCard *card in _cards) {
        card.frame = CGRectMake(x, 0, height * 1.5, height);
        x = CGRectGetMaxX(card.frame) + SGRGrid;
    }
    _rail.contentSize = CGSizeMake(x - SGRGrid + SGRSideMargin, height);
}
@end

UIView *SGRRadioHomeShelf(void) {
    if (SGRRadioLocation() != SGRRadioHome) return nil;
    return [[SGRRadioShelf alloc] initWithFrame:CGRectMake(0, 0, 0, SGRActionHeight + 18 * SGRGrid)];
}

@interface SGRRadioBrowser () <UIScrollViewDelegate, UITextFieldDelegate, UIGestureRecognizerDelegate>
@property (nonatomic) BOOL fromHome;
@end

static SGRRadioQuery *query;
static BOOL lastListing;
static CGFloat lastOffset, lastShelfOffset;
static NSArray<SGRStation *> *lastCatalog;

@implementation SGRRadioBrowser {
    UIScrollView *_filters, *_scopes;
    SGRRadioMusicPage *_grid;
    SGRRadioButtonRow *_bar;
    UIButton *_back, *_list;
    BOOL _listing;
    CGFloat _shelfOffset;
    NSArray<UIButton *> *_chips;
    NSArray<SGRStationItem *> *_cards;
    NSArray<SGRStation *> *_catalog;
    UILabel *_title, *_heading;
    UIButton *_done, *_local, *_country, *_language, *_region;
    UISearchTextField *_search;
    UIView *_controls;
    NSMutableSet<NSString *> *_pending;
    BOOL _restoring;
}

- (UIButton *)chip:(NSString *)title rail:(UIScrollView *)rail {
    UIButton *chip = [UIButton buttonWithType:UIButtonTypeSystem];
    [chip setTitle:title forState:UIControlStateNormal];
    chip.accessibilityLabel = title;
    [rail addSubview:chip];
    return chip;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.accessibilityIdentifier = @"radio.browser";
    self.view.backgroundColor = SGRNeutralField();
    _bar = [SGRRadioButtonRow new];
    [self.view addSubview:_bar];
    _title = label(_bar, UIFontTextStyleLargeTitle, UIFontWeightBold);
    _title.adjustsFontSizeToFitWidth = YES;
    _title.accessibilityTraits = UIAccessibilityTraitHeader;
    _back = button(_bar, @"chevron.backward", SGL(@"menu.dropdown.back", @"Back"), self, @selector(back));
    _list = button(_bar, @"list.bullet", SGL(@"radio.stations", @"Stations"), self, @selector(listAll));
    _done = button(_bar, @"xmark", SGL(@"common.done", @"Done"), self, @selector(close));
    _done.hidden = !self.fromHome;
    if (!query) query = [SGRRadioQuery new];
    _catalog = lastCatalog ?: SGRStations(SGRRadioAll);
    _pending = [NSMutableSet set];
    _listing = lastListing;
    _shelfOffset = lastShelfOffset;
    _grid = [SGRRadioMusicPage new];
    __weak typeof(self) weakSelf = self;
    _grid.open = ^(SGRRadioFilter filter) { [weakSelf openFilter:filter]; };
    _grid.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    _grid.delegate = self;
    _grid.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;
    _grid.accessibilityIdentifier = @"radio.grid";
    [self.view addSubview:_grid];
    UIScreenEdgePanGestureRecognizer *swipe = [[UIScreenEdgePanGestureRecognizer alloc] initWithTarget:self action:@selector(swiped:)];
    swipe.edges = SGRRightToLeft(self.view) ? UIRectEdgeRight : UIRectEdgeLeft;
    swipe.delegate = self;
    [self.view addGestureRecognizer:swipe];
    _search = [UISearchTextField new];
    _search.placeholder = SGL(@"radio.search", @"Search stations");
    _search.accessibilityLabel = _search.placeholder;
    _search.delegate = self;
    _search.text = query.search;
    _search.attributedPlaceholder = [[NSAttributedString alloc] initWithString:_search.placeholder
        attributes:@{NSForegroundColorAttributeName: SGRPageSecondary()}];
    [_search addTarget:self action:@selector(searchChanged) forControlEvents:UIControlEventEditingChanged];
    [_bar addSubview:_search];
    _scopes = [SGRRadioScroll new];
    _scopes.showsHorizontalScrollIndicator = NO;
    _scopes.scrollsToTop = NO;
    [_grid addSubview:_scopes];
    _local = [self chip:SGL(@"radio.local", @"Local") rail:_scopes];
    [_local addTarget:self action:@selector(local) forControlEvents:UIControlEventTouchUpInside];
    _country = [self chip:nil rail:_scopes];
    _region = [self chip:nil rail:_scopes];
    _language = [self chip:nil rail:_scopes];
    _filters = [SGRRadioScroll new];
    _filters.showsHorizontalScrollIndicator = NO;
    _filters.scrollsToTop = NO;
    [_grid addSubview:_filters];
    NSMutableArray *chips = [NSMutableArray array];
    for (NSInteger index = SGRRadioAll; index < SGRRadioFilterCount; index++) {
        UIButton *chip = [self chip:SGRRadioFilterName(index) rail:_filters];
        chip.tag = index;
        [chip addTarget:self action:@selector(filter:) forControlEvents:UIControlEventTouchUpInside];
        [chips addObject:chip];
    }
    _chips = chips;
    _heading = label(_grid, UIFontTextStyleHeadline, UIFontWeightBold);
    _heading.accessibilityTraits = UIAccessibilityTraitHeader;
    _heading.numberOfLines = 0;
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(refresh:) name:SGRRadioDidChange object:nil];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(refresh:) name:SGRRadioPlacementChanged object:nil];
    for (NSString *name in @[SGRRadioBarDidChange, SGPlayerBarMovedNotification])
        [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(barChanged:) name:name object:nil];
    [self reload];
    _restoring = YES;
    [self refresh:nil];
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    [self.view setNeedsLayout];
    [self discover];
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    lastListing = _listing;
    lastOffset = _grid.contentOffset.y;
    lastShelfOffset = _shelfOffset;
    lastCatalog = _catalog;
    [_search resignFirstResponder];
}

- (void)close {
    if (self.navigationController.topViewController == self)
        [self.navigationController popViewControllerAnimated:!SGRReduceMotion()];
    else if (self.navigationController) {
        NSMutableArray *stack = [self.navigationController.viewControllers mutableCopy];
        [stack removeObject:self];
        self.navigationController.viewControllers = stack;
    } else if (self.presentingViewController) [self dismissViewControllerAnimated:!SGRReduceMotion() completion:nil];
}

- (void)scrollToTop {
    [_grid setContentOffset:CGPointZero animated:!SGRReduceMotion()];
}

- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)gesture { return !_back.hidden; }

- (void)swiped:(UIScreenEdgePanGestureRecognizer *)swipe {
    if (swipe.state != UIGestureRecognizerStateEnded) return;
    CGFloat way = SGRRightToLeft(self.view) ? -1 : 1;
    if (way * [swipe translationInView:self.view].x >= SGRGlassCircleSize && way * [swipe velocityInView:self.view].x >= 0) [self back];
}

- (BOOL)accessibilityPerformEscape {
    if (_back.hidden) return NO;
    [self back];
    return YES;
}

- (void)back {
    [_search resignFirstResponder];
    _search.text = query.search = nil;
    _listing = NO;
    query.filter = SGRRadioAll;
    [self updateCards];
    [self.view layoutIfNeeded];
    [_filters scrollRectToVisible:_chips.firstObject.frame animated:!SGRReduceMotion()];
    CGFloat end = MAX(0, _grid.contentSize.height + _grid.contentInset.bottom - _grid.bounds.size.height);
    _grid.contentOffset = CGPointMake(0, MIN(_shelfOffset, end));
    UIAccessibilityPostNotification(UIAccessibilityScreenChangedNotification, _title);
}

- (void)discover {
    NSString *country = query.country ?: query.localCountry;
    NSString *request = country ?: @"";
    if ([_pending containsObject:request]) return;
    [_pending addObject:request];
    __weak typeof(self) weakSelf = self;
    SGRRadioDiscover(country, ^(NSArray *catalog) {
        SGRRadioBrowser *page = weakSelf;
        if (!page) return;
        [page->_pending removeObject:request];
        if (![request isEqual:query.country ?: query.localCountry ?: @""] || [page->_catalog isEqual:catalog]) return;
        page->_catalog = catalog;
        [page reload];
    });
}

- (void)local {
    query.local = !query.local;
    query.country = query.region = nil;
    [self changed];
}

- (BOOL)textFieldShouldReturn:(UITextField *)field {
    [field resignFirstResponder];
    return YES;
}

- (void)searchChanged {
    if (_back.hidden) _shelfOffset = _grid.contentOffset.y;
    query.search = _search.text;
    _grid.contentOffset = CGPointZero;
    [self updateCards];
}

- (void)changed {
    _shelfOffset = 0;
    _grid.contentOffset = CGPointZero;
    [self reload];
    [self discover];
}

- (void)style:(UIButton *)chip selected:(BOOL)selected {
    chip.backgroundColor = selected ? SGRPrimary() : SGRFlatControlFill();
    [chip setTitleColor:selected ? SGRNeutralField() : SGRPrimary() forState:UIControlStateNormal];
    chip.accessibilityTraits = UIAccessibilityTraitButton | (selected ? UIAccessibilityTraitSelected : 0);
}

- (void)picker:(UIButton *)chip title:(NSString *)title selected:(NSString *)selected choices:(NSDictionary *)choices {
    NSArray *keys = [choices keysSortedByValueUsingSelector:@selector(localizedCaseInsensitiveCompare:)];
    NSMutableArray *items = [NSMutableArray array];
    __weak typeof(self) weakSelf = self;
    __weak UIButton *picker = chip;
    for (NSString *key in [@[@""] arrayByAddingObjectsFromArray:keys]) {
        NSString *value = key.length ? key : nil;
        UIAction *item = [UIAction actionWithTitle:choices[key] ?: SGL(@"radio.all", @"All") image:nil identifier:value ?: @"all"
            handler:^(UIAction *action) {
                SGRRadioBrowser *page = weakSelf;
                if (!page) return;
                if (picker == page->_country) {
                    query.local = NO;
                    query.country = value;
                    query.region = nil;
                } else if (picker == page->_language) query.language = value;
                else query.region = value;
                [page changed];
            }];
        if ([key isEqual:selected ?: @""]) item.state = UIMenuElementStateOn;
        [items addObject:item];
    }
    chip.menu = [UIMenu menuWithTitle:title children:items];
    chip.showsMenuAsPrimaryAction = YES;
    chip.accessibilityLabel = title;
    chip.accessibilityValue = selected ? choices[selected] ?: selected : nil;
    [chip setTitle:[(chip.accessibilityValue ?: title) stringByAppendingString:@" ⌄"] forState:UIControlStateNormal];
    [self style:chip selected:selected != nil];
}

- (void)reload {
    NSMutableDictionary *countries = [NSMutableDictionary dictionary], *regions = [NSMutableDictionary dictionary], *languages = [NSMutableDictionary dictionary];
    NSLocale *locale = displayLocale();
    for (NSString *code in NSLocale.ISOCountryCodes) countries[code] = [locale localizedStringForCountryCode:code] ?: code;
    NSString *country = query.local ? query.localCountry : query.country;
    for (SGRStation *station in _catalog) {
        if (country && ![country isEqual:station.countryCode]) continue;
        if (station.region.length) regions[station.region] = station.region;
        languages[station.languageCode] = [locale localizedStringForLanguageCode:station.languageCode] ?: station.languageCode;
    }
    [self style:_local selected:query.local];
    [self picker:_country title:SGL(@"radio.country", @"Country") selected:query.country choices:countries];
    [self picker:_region title:SGL(@"radio.region", @"Region") selected:query.region choices:regions];
    [self picker:_language title:SGL(@"radio.language", @"Language") selected:query.language choices:languages];
    [self updateCards];
}

- (void)showStations:(NSArray<SGRStation *> *)matches {
    NSMutableDictionary<NSString *, SGRStationItem *> *previous = [NSMutableDictionary dictionaryWithCapacity:_cards.count];
    for (SGRStationItem *card in _cards) previous[card.station.stationID] = card;
    NSMutableArray *cards = [NSMutableArray array];
    for (SGRStation *entry in matches) {
        SGRStationItem *card = previous[entry.stationID];
        if (card) [previous removeObjectForKey:entry.stationID];
        else {
            card = [[SGRStationItem alloc] initWithStyle:SGRStationRow];
            [_grid addSubview:card];
        }
        [card configure:entry stations:matches];
        card.last = entry == matches.lastObject;
        [cards addObject:card];
    }
    for (SGRStationItem *card in previous.objectEnumerator) [card removeFromSuperview];
    _cards = cards;
}

- (void)updateCards {
    for (UIButton *chip in _chips) [self style:chip selected:chip.tag == query.filter];
    NSArray<SGRStation *> *matches = [query matches:_catalog];
    BOOL listing = _listing || query.search.length;
    _back.hidden = !listing;
    _list.hidden = listing;
    _title.text = !listing ? SGL(@"radio.title", @"Radio") :
        query.filter ? SGRRadioFilterName(query.filter) : SGL(@"radio.stations", @"Stations");
    [_grid show:listing ? @[] : matches];
    [self showStations:listing ? matches : @[]];
    _heading.hidden = matches.count && (!listing || (!query.filter && ![matches.firstObject.countryCode isEqual:query.localCountry]));
    _heading.text = !matches.count ? SGL(@"radio.empty", @"No stations found") :
        [matches.firstObject.countryCode isEqual:query.localCountry] ? SGL(@"radio.local_first", @"Local stations first") :
        SGL(@"radio.stations", @"Stations");
    [self.view setNeedsLayout];
}

- (void)filter:(UIButton *)selected {
    if (selected.tag == SGRRadioAll && !query.search.length) {
        if (_back.hidden) [self scrollToTop];
        else [self back];
        return;
    }
    [self openFilter:selected.tag];
}

- (void)listAll { [self openFilter:SGRRadioAll]; }

- (void)openFilter:(SGRRadioFilter)filter {
    if (_back.hidden) _shelfOffset = _grid.contentOffset.y;
    _listing = YES;
    query.filter = filter;
    [_filters scrollRectToVisible:CGRectInset(_chips[filter].frame, -SGRSideMargin, 0) animated:!SGRReduceMotion()];
    _grid.contentOffset = CGPointZero;
    [self updateCards];
    UIAccessibilityPostNotification(UIAccessibilityScreenChangedNotification, _title);
}

- (void)refresh:(NSNotification *)note {
    if (self.fromHome && SGRRadioLocation() != SGRRadioHome) { [self close]; return; }
    [self.view setNeedsLayout];
}

- (void)barChanged:(NSNotification *)note {
    if (self.viewIfLoaded.window && !self.presentingViewController) [self.view setNeedsLayout];
}

- (void)scrollViewDidScroll:(UIScrollView *)scrollView {
    [_grid loadImages];
    CGRect near = CGRectInset(_grid.bounds, 0, -2 * _grid.bounds.size.height);
    for (SGRStationItem *card in _cards) {
        if (CGRectIntersectsRect(_grid.bounds, card.frame)) [card loadImage];
        else if (!CGRectIntersectsRect(near, card.frame)) [card unloadImage];
    }
}

- (void)layoutRail:(UIScrollView *)rail chips:(NSArray *)chips y:(CGFloat)y {
    CGFloat side = SGRGlassCircleSize;
    rail.frame = CGRectMake(0, y, _grid.bounds.size.width, side);
    CGFloat available = MAX(0, _grid.bounds.size.width - 2 * SGRSideMargin);
    BOOL rtl = SGRRightToLeft(self.view);
    BOOL atStart = rtl && rail.contentOffset.x + rail.bounds.size.width >= rail.contentSize.width;
    CGFloat x = SGRSideMargin;
    for (UIButton *chip in chips) {
        chip.titleLabel.font = SGCategoryCappedFont(UIFontTextStyleSubheadline, UIFontWeightSemibold, UIContentSizeCategoryLarge);
        CGFloat width = MIN(available, ceil(chip.intrinsicContentSize.width) + 4 * SGRGrid);
        chip.frame = CGRectMake(x, 0, width, side);
        chip.layer.cornerRadius = SGRLookNow().square || SGCurrentVisualMode() == SGModePixelCity ? 2 : side/2;
        x += width + SGRGrid;
    }
    CGFloat content = MAX(rail.bounds.size.width, x + SGRSideMargin - SGRGrid);
    if (rtl) for (UIButton *chip in chips) {
        CGRect frame = chip.frame;
        frame.origin.x = content - CGRectGetMaxX(frame);
        chip.frame = frame;
    }
    rail.contentSize = CGSizeMake(content, side);
    if (atStart) rail.contentOffset = CGPointMake(content - rail.bounds.size.width, 0);
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGRect bounds = self.view.safeAreaLayoutGuide.layoutFrame;
    if (CGRectIsEmpty(bounds)) return;
    CGFloat left = CGRectGetMinX(bounds), top = CGRectGetMinY(bounds) + SGRSideMargin;
    CGFloat w = bounds.size.width, margin = SGRSideMargin, gap = SGRGrid, side = SGRGlassCircleSize;
    CGFloat inner = MAX(0, w - 2 * margin);
    BOOL rtl = SGRRightToLeft(self.view);
    _bar.frame = CGRectMake(left, top, w, 2 * side + gap);
    CGFloat leading = _back.hidden ? 0 : side + gap;
    CGFloat trailing = (_done.hidden ? 0 : side + gap) + (_list.hidden ? 0 : side + gap);
    _title.font = SGCategoryCappedFont(_back.hidden ? UIFontTextStyleLargeTitle : UIFontTextStyleTitle2, UIFontWeightBold, UIContentSizeCategoryExtraLarge);
    _title.frame = CGRectMake(margin + (rtl ? trailing : leading), 0, MAX(0, inner - leading - trailing), side);
    _back.frame = CGRectMake(rtl ? w - margin - side : margin, 0, side, side);
    _done.frame = CGRectMake(rtl ? margin : w - margin - side, 0, side, side);
    _list.frame = CGRectMake(rtl ? margin + trailing - side - gap : w - margin - trailing + gap, 0, side, side);
    static char closeGlass, miniGlass, backGlass, listGlass;
    if (!_done.hidden) SGRGlassInside(_done, &closeGlass, side);
    if (!_back.hidden) SGRGlassInside(_back, &backGlass, side);
    if (!_list.hidden) SGRGlassInside(_list, &listGlass, side);
    _search.font = SGCategoryCappedFont(UIFontTextStyleBody, UIFontWeightRegular, UIContentSizeCategoryLarge);
    _search.textColor = SGRPrimary();
    _search.backgroundColor = SGRReduceTransparency() ? SGRSolidGlassFill() : SGRFlatControlFill();
    _search.frame = CGRectMake(margin, side + gap, inner, side);
    CGFloat gridTop = CGRectGetMaxY(_bar.frame) + margin, bottom = CGRectGetMaxY(bounds);
    BOOL hosted = NO;
    UIWindow *window = self.view.window;
    if (window && !self.presentingViewController) {
        CGRect row = SGRTabBarGlassRow(self.view);
        if (CGRectIntersectsRect(row, bounds)) bottom = MIN(bottom, CGRectGetMinY(row));
        UIView *card = SGRNowPlayingRadioMini();
        hosted = card.window == window && !CGRectIsEmpty(SGRVisibleRectInWindow(card));
        if (!hosted) SGRNowPlayingCardSource(&card);
        if (hosted || (card.window == window && !CGRectIsEmpty(SGRVisibleRectInWindow(card)))) {
            CGRect frame = [self.view convertRect:card.bounds fromView:card];
            if (CGRectIntersectsRect(frame, bounds)) bottom = MIN(bottom, CGRectGetMinY(frame));
        }
    }
    UIView *fallback = hosted ? nil : SGRRadioMiniPlayer(_controls);
    if (_controls != fallback) {
        [_controls removeFromSuperview];
        _controls = fallback;
        if (fallback) [self.view addSubview:fallback];
    }
    CGFloat controlHeight = side + 2 * gap;
    if (_controls) {
        _controls.frame = CGRectMake(left + margin, bottom - controlHeight - gap, inner, controlHeight);
        _controls.layer.cornerRadius = SGRRadiusCard;
        SGRGlassCapsuleInside(_controls, &miniGlass, _controls.bounds.size, NO);
    }
    _grid.frame = CGRectMake(left, gridTop, w, MAX(0, CGRectGetMaxY(bounds) - gridTop));
    _grid.contentInset = UIEdgeInsetsMake(0, 0, CGRectGetMaxY(bounds) - bottom + margin + (_controls ? controlHeight : 0), 0);
    [self layoutRail:_scopes chips:@[_local, _country, _region, _language] y:0];
    [self layoutRail:_filters chips:_chips y:side + gap];
    CGFloat y = CGRectGetMaxY(_filters.frame) + margin;
    if (!_heading.hidden) {
        _heading.font = SGCategoryCappedFont(UIFontTextStyleHeadline, UIFontWeightBold, UIContentSizeCategoryExtraLarge);
        _heading.frame = CGRectMake(margin, y, inner, ceil([_heading sizeThatFits:CGSizeMake(inner, CGFLOAT_MAX)].height));
        y = CGRectGetMaxY(_heading.frame) + gap;
    }
    y = [_grid layoutShelvesAt:y];
    CGFloat height = [SGRStationItem heightOf:SGRStationRow width:inner];
    for (SGRStationItem *card in _cards) {
        card.frame = CGRectMake(margin, y, inner, height);
        y += height;
    }
    _grid.contentSize = CGSizeMake(w, y);
    if (_restoring) {
        _restoring = NO;
        _grid.contentOffset = CGPointMake(0, lastOffset);
    }
    [self scrollViewDidScroll:_grid];
}
@end

static void showHomeBrowser(UIWindow *window) {
    if (SGRRadioLocation() != SGRRadioHome) return;
    UIViewController *host = SGTopControllerInWindow(window, nil, nil);
    if ([host isKindOfClass:SGRRadioBrowser.class] || host.presentedViewController) return;
    SGRRadioBrowser *browser = [SGRRadioBrowser new];
    browser.fromHome = YES;
    if (host.navigationController) {
        [host.navigationController pushViewController:browser animated:!SGRReduceMotion()];
        return;
    }
    browser.modalPresentationStyle = UIModalPresentationFullScreen;
    SGPresentDark(browser);
    [host presentViewController:browser animated:!SGRReduceMotion() completion:nil];
}

#import "RadioMusic.h"
#import "RadioArtwork.h"
#import "RadioBrowser.h"
#import "RadioPlayer.h"
#import "Core/SGLocalize.h"
#import "Core/SGTopController.h"
#import "Core/SGVisualMode.h"
#import "Redesigned/Kit/SGRTokens.h"
#import "Redesigned/Kit/SGRRestyle.h"
#import "Redesigned/Theme/AppLook.h"
#import <objc/runtime.h>

static const CGFloat gap = 12, liveRatio = 2.0 / 3, livePadding = 16;
static const CGFloat rowArt = 88, rowSpacing = 7, coverText = 6, shelfSpacing = 30;
static const NSUInteger tileCount = 6, liveCount = 8, rowCount = 12, coverCount = 12, minimumCovers = 3;

static UIFont *type(UIFontTextStyle style, UIFontWeight weight) {
    return SGCategoryCappedFont(style, weight, UIContentSizeCategoryExtraLarge);
}

static UILabel *text(UIView *parent) {
    UILabel *label = [UILabel new];
    [parent addSubview:label];
    return label;
}

static UIColor *panelColor(CGFloat hue) {
    return [UIColor colorWithHue:hue saturation:.7 brightness:.48 alpha:1];
}

@interface SGRLogoColors : NSObject
@property (nonatomic, strong) UIColor *field, *panel;
@property (nonatomic) BOOL bleeds;
@end
@implementation SGRLogoColors
@end

static SGRLogoColors *logoColors(UIImage *image) {
    static char key;
    SGRLogoColors *colors = objc_getAssociatedObject(image, &key);
    if (colors) return colors;
    colors = [SGRLogoColors new];
    colors.field = [UIColor colorWithWhite:.95 alpha:1];
    objc_setAssociatedObject(image, &key, colors, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    enum { side = 12 };
    uint8_t pixels[side * side * 4] = {0};
    CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
    CGContextRef context = CGBitmapContextCreate(pixels, side, side, 8, side * 4, space, (CGBitmapInfo)kCGImageAlphaPremultipliedLast);
    CGColorSpaceRelease(space);
    if (!context) return colors;
    CGContextDrawImage(context, CGRectMake(0, 0, side, side), image.CGImage);
    CGContextRelease(context);
    CGFloat edge[3] = {0}, low = 1, x = 0, y = 0, weight = 0, light = 0, solid = 0;
    NSInteger edges = 0;
    for (NSInteger i = 0; i < side * side; i++) {
        CGFloat r = pixels[i * 4] / 255.0, g = pixels[i * 4 + 1] / 255.0;
        CGFloat b = pixels[i * 4 + 2] / 255.0, a = pixels[i * 4 + 3] / 255.0;
        NSInteger row = i / side, column = i % side;
        if (!row || !column || row == side - 1 || column == side - 1) {
            edge[0] += r;
            edge[1] += g;
            edge[2] += b;
            low = MIN(low, a);
            edges++;
        }
        light += .2126 * r + .7152 * g + .0722 * b;
        solid += a;
        CGFloat most = MAX(r, MAX(g, b)), spread = most - MIN(r, MIN(g, b));
        if (spread < .12) continue;
        CGFloat hue = most == r ? (g - b) / spread : most == g ? 2 + (b - r) / spread : 4 + (r - g) / spread;
        x += spread * cos(hue * M_PI / 3);
        y += spread * sin(hue * M_PI / 3);
        weight += spread;
    }
    colors.bleeds = low > .95;
    if (colors.bleeds) colors.field = [UIColor colorWithRed:edge[0] / edges green:edge[1] / edges blue:edge[2] / edges alpha:1];
    else if (solid > 1 && light / solid > .8) colors.field = [UIColor colorWithWhite:.17 alpha:1];
    if (weight > 1) {
        CGFloat turn = atan2(y, x) / (2 * M_PI);
        colors.panel = panelColor(turn < 0 ? turn + 1 : turn);
    }
    return colors;
}

@implementation SGRStationItem {
    SGRStationStyle _style;
    NSArray<SGRStation *> *_stations;
    UIView *_picture, *_line;
    UIImageView *_art;
    UILabel *_mark, *_caption, *_name, *_detail;
    UIButton *_more;
    BOOL _asked;
}

+ (CGFloat)heightOf:(SGRStationStyle)style width:(CGFloat)width {
    CGFloat body = ceil(type(UIFontTextStyleSubheadline, UIFontWeightRegular).lineHeight);
    CGFloat caption = ceil(type(UIFontTextStyleCaption2, UIFontWeightSemibold).lineHeight);
    switch (style) {
        case SGRStationTile: return width;
        case SGRStationLive: return round(width * liveRatio) + caption + 3 * body + 2 * livePadding;
        case SGRStationRow: return MAX(rowArt, caption + 3 * body) + 2 * rowSpacing;
        case SGRStationCover: return width + coverText + 2 * body;
    }
}

- (instancetype)initWithStyle:(SGRStationStyle)style {
    if (!(self = [super initWithFrame:CGRectZero])) return nil;
    _style = style;
    self.isAccessibilityElement = YES;
    self.layer.cornerCurve = kCACornerCurveContinuous;
    self.clipsToBounds = style == SGRStationLive;
    _picture = [UIView new];
    _picture.userInteractionEnabled = NO;
    _picture.clipsToBounds = YES;
    _picture.layer.cornerCurve = kCACornerCurveContinuous;
    [self addSubview:_picture];
    _mark = text(_picture);
    _mark.numberOfLines = 3;
    _mark.textAlignment = NSTextAlignmentCenter;
    _mark.adjustsFontSizeToFitWidth = YES;
    _mark.minimumScaleFactor = .4;
    _art = [UIImageView new];
    [_picture addSubview:_art];
    if (style != SGRStationTile) {
        _name = text(self);
        _detail = text(self);
        if (style != SGRStationCover) {
            _caption = text(self);
            _detail.numberOfLines = 2;
        }
    }
    if (style == SGRStationRow) {
        _line = [UIView new];
        _line.userInteractionEnabled = NO;
        [self addSubview:_line];
        _more = [UIButton buttonWithType:UIButtonTypeSystem];
        [_more setImage:[UIImage systemImageNamed:@"ellipsis"] forState:UIControlStateNormal];
        _more.accessibilityLabel = SGL(@"menu.dropdown.title", @"Menu");
        _more.showsMenuAsPrimaryAction = YES;
        [self addSubview:_more];
    }
    [self addTarget:self action:@selector(play) forControlEvents:UIControlEventTouchUpInside];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(refresh:) name:SGRRadioDidChange object:nil];
    return self;
}

- (void)setLast:(BOOL)last {
    _last = last;
    _line.hidden = last;
}

- (void)configure:(SGRStation *)station stations:(NSArray<SGRStation *> *)stations {
    _stations = stations;
    if (_station == station) return;
    _station = station;
    NSLocale *locale = [NSLocale localeWithLocaleIdentifier:SGLanguage()];
    NSString *genre = SGRRadioFilterName(station.genre);
    if (station.mood) genre = [NSString stringWithFormat:@"%@ · %@", genre, SGRRadioFilterName(station.mood)];
    NSString *country = [locale localizedStringForCountryCode:station.countryCode] ?: station.countryCode;
    NSString *place = station.region.length ? [NSString stringWithFormat:@"%@, %@", station.region, country] : country;
    NSString *language = [locale localizedStringForLanguageCode:station.languageCode] ?: station.languageCode;
    _name.text = _mark.text = station.name;
    _detail.text = _style == SGRStationCover ? genre : [NSString stringWithFormat:@"%@\n%@ · %@", genre, place, language];
    self.accessibilityLabel = [NSString stringWithFormat:@"%@, %@, %@, %@", station.name, place, language, genre];
    _asked = NO;
    _art.image = nil;
    [self refresh:nil];
}

- (void)unloadImage {
    if (!_asked) return;
    _asked = NO;
    _art.image = nil;
    [self setNeedsLayout];
}

- (void)loadImage {
    if (_asked || !_station.artworkURL) return;
    _asked = YES;
    __weak typeof(self) weakSelf = self;
    SGRStation *station = _station;
    SGRRadioArtwork(station, YES, ^(UIImage *image) {
        SGRStationItem *item = weakSelf;
        if (!item || item->_station != station || !item->_asked || [image.accessibilityIdentifier isEqual:SGRRadioStandIn]) return;
        item->_art.image = image;
        [item setNeedsLayout];
    });
}

- (void)refresh:(NSNotification *)note {
    SGRRadioPlayer *radio = SGRRadioPlayer.shared;
    BOOL selected = [radio.station.stationID isEqual:_station.stationID];
    NSString *status = selected ? radio.status : SGL(@"radio.live", @"Live");
    _caption.text = _style == SGRStationRow && !selected ? nil : status.localizedUppercaseString;
    self.accessibilityValue = status;
    self.accessibilityTraits = UIAccessibilityTraitButton | (selected ? UIAccessibilityTraitSelected : 0);
    if (_more) {
        __weak typeof(self) weakSelf = self;
        UIAction *play = [UIAction actionWithTitle:selected ? radio.actionTitle : SGL(@"radio.play", @"Play")
            image:[UIImage systemImageNamed:selected ? radio.actionSymbol : @"play.fill"] identifier:nil
            handler:^(UIAction *action) { [weakSelf play]; }];
        UIAction *share = [UIAction actionWithTitle:SGL(@"common.share", @"Share") image:[UIImage systemImageNamed:@"square.and.arrow.up"]
            identifier:nil handler:^(UIAction *action) { [weakSelf share]; }];
        _more.menu = [UIMenu menuWithChildren:@[play, share]];
    }
    [self setNeedsLayout];
}

- (void)share {
    NSURL *stream = _station.streams.firstObject;
    if (!stream || !self.window) return;
    UIActivityViewController *sheet = [[UIActivityViewController alloc] initWithActivityItems:@[_station.name, stream] applicationActivities:nil];
    sheet.popoverPresentationController.sourceView = _more;
    sheet.popoverPresentationController.sourceRect = _more.bounds;
    [SGTopControllerInWindow(self.window, nil, nil) presentViewController:sheet animated:!SGRReduceMotion() completion:nil];
}

- (NSArray<UIAccessibilityCustomAction *> *)accessibilityCustomActions {
    if (!_more) return nil;
    __weak typeof(self) weakSelf = self;
    return @[[[UIAccessibilityCustomAction alloc] initWithName:SGL(@"common.share", @"Share")
        actionHandler:^BOOL(UIAccessibilityCustomAction *action) {
            [weakSelf share];
            return YES;
        }]];
}

- (void)play {
    [self.window endEditing:YES];
    SGRRadioPlayer *radio = SGRRadioPlayer.shared;
    if ([radio.station.stationID isEqual:_station.stationID]) [radio toggle];
    else [radio play:_station inStations:_stations];
}

- (void)setHighlighted:(BOOL)highlighted {
    if (self.highlighted == highlighted) return;
    [super setHighlighted:highlighted];
    SGRAnimate(SGRMotionRespond, ^{ self.alpha = highlighted ? .6 : 1; }, nil);
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = self.bounds.size.width, h = self.bounds.size.height;
    if (w <= 0 || h <= 0) return;
    BOOL rtl = SGRRightToLeft(self), live = _style == SGRStationLive;
    BOOL square = SGRLookNow().square || SGCurrentVisualMode() == SGModePixelCity;
    if (live) self.layer.cornerRadius = square ? 2 : SGRRadiusCard;
    else _picture.layer.cornerRadius = square ? 2 : _style == SGRStationTile ? SGRRadiusCard : SGRRadiusThumb;
    CGRect picture = CGRectMake(0, 0, w, live ? round(w * liveRatio) : w);
    if (_style == SGRStationRow) picture = CGRectMake(rtl ? w - rowArt : 0, (h - rowArt) / 2, rowArt, rowArt);
    _picture.frame = picture;
    CGSize slot = picture.size, logo = _art.image.size;
    CGFloat least = MIN(slot.width, slot.height);
    SGRLogoColors *colors = _art.image ? logoColors(_art.image) : nil;
    _picture.backgroundColor = colors.field ?: SGRElevated(SGRNeutralField());
    _mark.hidden = _art.image != nil;
    _mark.textColor = SGRPrimary();
    _mark.font = [UIFont systemFontOfSize:round(least * .22) weight:UIFontWeightHeavy];
    _mark.frame = CGRectInset(_picture.bounds, slot.width * .1, slot.height * .1);
    BOOL fills = logo.height > 0 && fabs(logo.width / logo.height - slot.width / slot.height) < .06;
    _art.contentMode = fills ? UIViewContentModeScaleAspectFill : UIViewContentModeScaleAspectFit;
    _art.frame = colors.bleeds ? _picture.bounds : CGRectInset(_picture.bounds, least * .1, least * .1);
    BOOL selected = self.accessibilityTraits & UIAccessibilityTraitSelected;
    _picture.layer.borderWidth = selected ? 3 : 0;
    _picture.layer.borderColor = SGRAccent().CGColor;
    if (_style == SGRStationTile) return;
    _name.font = type(UIFontTextStyleSubheadline, live ? UIFontWeightSemibold : UIFontWeightRegular);
    _detail.font = type(UIFontTextStyleSubheadline, UIFontWeightRegular);
    _caption.font = type(UIFontTextStyleCaption2, UIFontWeightSemibold);
    _name.textColor = live ? UIColor.whiteColor : SGRPrimary();
    _detail.textColor = _caption.textColor = live ? UIColor.whiteColor : SGRPageSecondary();
    CGFloat caption = _caption.text.length ? ceil(_caption.font.lineHeight) : 0;
    CGFloat name = ceil(_name.font.lineHeight), detail = ceil(_detail.font.lineHeight);
    if (_style == SGRStationCover) {
        _name.frame = CGRectMake(0, w + coverText, w, name);
        _detail.frame = CGRectMake(0, w + coverText + name, w, detail);
        return;
    }
    CGFloat x = livePadding, y = CGRectGetMaxY(picture) + livePadding, inner = w - 2 * livePadding;
    if (live) self.backgroundColor = colors.panel ?: panelColor(_station.hue);
    else {
        CGFloat start = rowArt + gap, button = SGRGlassCircleSize, pixel = 1 / MAX(1, self.traitCollection.displayScale);
        inner = MAX(0, w - start - button);
        x = rtl ? button : start;
        y = round((h - caption - name - 2 * detail) / 2);
        _more.tintColor = SGRPageSecondary();
        _more.frame = CGRectMake(rtl ? 0 : w - button, (h - button) / 2, button, button);
        _line.backgroundColor = SGRHairline();
        _line.frame = CGRectMake(rtl ? 0 : start, h - pixel, MAX(0, w - start), pixel);
    }
    _caption.frame = CGRectMake(x, y, inner, caption);
    _name.frame = CGRectMake(x, y + caption, inner, name);
    _detail.frame = CGRectMake(x, y + caption + name, inner, 2 * detail);
}
@end

@implementation SGRRadioScroll
- (BOOL)touchesShouldCancelInContentView:(UIView *)view { return YES; }
@end

@implementation SGRRadioButtonRow
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    UIView *hit = [super hitTest:point withEvent:event];
    return hit == self ? nil : hit;
}
@end

@interface SGRRadioMusicShelf : UIView <UIScrollViewDelegate>
@property (nonatomic, copy) dispatch_block_t open;
- (instancetype)initWithTitle:(NSString *)title style:(SGRStationStyle)style stations:(NSArray<SGRStation *> *)stations;
- (CGFloat)heightForWidth:(CGFloat)width;
- (void)loadImages;
@end

@implementation SGRRadioMusicShelf {
    SGRStationStyle _style;
    UIButton *_heading;
    SGRRadioScroll *_rail;
    NSArray<SGRStationItem *> *_items;
    BOOL _loaded;
}

- (NSUInteger)rows { return _style == SGRStationRow ? 3 : 1; }

- (instancetype)initWithTitle:(NSString *)title style:(SGRStationStyle)style stations:(NSArray<SGRStation *> *)stations {
    if (!(self = [super initWithFrame:CGRectZero])) return nil;
    _style = style;
    _heading = [UIButton buttonWithType:UIButtonTypeSystem];
    _heading.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeading;
    BOOL opens = style != SGRStationLive;
    [_heading setTitle:opens ? [title stringByAppendingString:@"  ›"] : title forState:UIControlStateNormal];
    _heading.accessibilityLabel = title;
    _heading.accessibilityTraits = UIAccessibilityTraitHeader | (opens ? UIAccessibilityTraitButton : 0);
    _heading.userInteractionEnabled = opens;
    [_heading addTarget:self action:@selector(openShelf) forControlEvents:UIControlEventTouchUpInside];
    [self addSubview:_heading];
    _rail = [SGRRadioScroll new];
    _rail.showsHorizontalScrollIndicator = NO;
    _rail.scrollsToTop = NO;
    _rail.delegate = self;
    _rail.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    _rail.decelerationRate = UIScrollViewDecelerationRateFast;
    [self addSubview:_rail];
    NSMutableArray *items = [NSMutableArray array];
    for (SGRStation *station in stations) {
        SGRStationItem *item = [[SGRStationItem alloc] initWithStyle:style];
        [item configure:station stations:stations];
        [_rail addSubview:item];
        [items addObject:item];
        item.last = items.count % self.rows == 0 || items.count == stations.count;
    }
    _items = items;
    return self;
}

- (void)openShelf { if (self.open) self.open(); }

- (CGFloat)itemWidth:(CGFloat)width {
    CGFloat inner = width - 2 * SGRSideMargin;
    return _style == SGRStationCover ? MIN(160, round(inner / 2 - gap * 2.25)) : MIN(360, round(inner * .83));
}

- (CGFloat)heightForWidth:(CGFloat)width {
    return SGRGlassCircleSize + MIN(_items.count, self.rows) * [SGRStationItem heightOf:_style width:[self itemWidth:width]];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat width = self.bounds.size.width, top = SGRGlassCircleSize, side = [self itemWidth:width];
    if (side <= 0) return;
    _heading.titleLabel.font = type(UIFontTextStyleTitle3, UIFontWeightSemibold);
    [_heading setTitleColor:SGRPrimary() forState:UIControlStateNormal];
    _heading.frame = CGRectMake(SGRSideMargin, 0, width - 2 * SGRSideMargin, top);
    _rail.frame = CGRectMake(0, top, width, MAX(0, self.bounds.size.height - top));
    CGFloat height = [SGRStationItem heightOf:_style width:side];
    NSUInteger rows = self.rows, columns = (_items.count + rows - 1) / rows;
    CGFloat content = MAX(width, 2 * SGRSideMargin + columns * side + (columns - 1) * gap);
    BOOL rtl = SGRRightToLeft(self);
    CGFloat previous = _rail.contentSize.width;
    [_items enumerateObjectsUsingBlock:^(SGRStationItem *item, NSUInteger i, BOOL *stop) {
        CGFloat x = SGRSideMargin + (i / rows) * (side + gap);
        item.frame = CGRectMake(rtl ? content - x - side : x, (i % rows) * height, side, height);
    }];
    _rail.contentSize = CGSizeMake(content, _rail.bounds.size.height);
    if (rtl && !previous) _rail.contentOffset = CGPointMake(content - width, 0);
    [self loadImages];
}

- (void)scrollViewDidScroll:(UIScrollView *)scrollView { [self loadImages]; }

- (void)scrollViewWillEndDragging:(UIScrollView *)scrollView withVelocity:(CGPoint)velocity
              targetContentOffset:(inout CGPoint *)target {
    CGFloat step = [self itemWidth:self.bounds.size.width] + gap, end = scrollView.contentSize.width - scrollView.bounds.size.width;
    if (step <= 0 || end <= 0 || target->x <= 0 || target->x >= end) return;
    CGFloat x = SGRRightToLeft(self) ? end - round((end - target->x) / step) * step : round(target->x / step) * step;
    target->x = MIN(MAX(0, x), end);
}

- (void)loadImages {
    UIView *page = self.superview;
    if (!self.window || !page) return;
    if (!CGRectIntersectsRect(page.bounds, self.frame)) {
        if (!_loaded || CGRectIntersectsRect(CGRectInset(page.bounds, 0, -2 * page.bounds.size.height), self.frame)) return;
        _loaded = NO;
        [_items makeObjectsPerformSelector:@selector(unloadImage)];
        return;
    }
    _loaded = YES;
    CGRect seen = CGRectInset(_rail.bounds, -_rail.bounds.size.width / 2, 0);
    for (SGRStationItem *item in _items) if (CGRectIntersectsRect(seen, item.frame)) [item loadImage];
}
@end

static NSArray<SGRStation *> *distinct(NSArray<SGRStation *> *stations) {
    NSMutableArray<SGRStation *> *kept = [NSMutableArray array];
    NSMutableDictionary<NSString *, NSNumber *> *places = [NSMutableDictionary dictionary];
    for (SGRStation *station in stations) {
        NSString *name = [station.name stringByFoldingWithOptions:NSCaseInsensitiveSearch | NSDiacriticInsensitiveSearch locale:nil];
        NSString *key = [NSString stringWithFormat:@"%@|%@", [name stringByReplacingOccurrencesOfString:@" " withString:@""], station.countryCode];
        NSNumber *place = places[key];
        if (!place) {
            places[key] = @(kept.count);
            [kept addObject:station];
        } else if (station.artworkURL && !kept[place.unsignedIntegerValue].artworkURL) kept[place.unsignedIntegerValue] = station;
    }
    return kept;
}

@implementation SGRRadioMusicPage {
    NSArray<SGRStation *> *_shown;
    NSArray<SGRStationItem *> *_tiles;
    NSArray<SGRRadioMusicShelf *> *_shelves;
}

- (SGRRadioMusicShelf *)shelf:(NSString *)title style:(SGRStationStyle)style stations:(NSArray<SGRStation *> *)stations
                       filter:(SGRRadioFilter)filter {
    SGRRadioMusicShelf *shelf = [[SGRRadioMusicShelf alloc] initWithTitle:title style:style stations:stations];
    __weak typeof(self) weakSelf = self;
    shelf.open = ^{
        SGRRadioMusicPage *page = weakSelf;
        if (page.open) page.open(filter);
    };
    [self addSubview:shelf];
    return shelf;
}

- (void)show:(NSArray<SGRStation *> *)stations {
    if ([_shown isEqualToArray:stations]) return;
    _shown = [stations copy];
    [_tiles makeObjectsPerformSelector:@selector(removeFromSuperview)];
    [_shelves makeObjectsPerformSelector:@selector(removeFromSuperview)];
    NSArray<SGRStation *> *all = distinct(stations);
    NSMutableOrderedSet<SGRStation *> *left = [NSMutableOrderedSet orderedSet];
    for (SGRStation *station in all) if (station.artworkURL) [left addObject:station];
    [left addObjectsFromArray:all];
    NSArray<SGRStation *> *(^take)(NSUInteger) = ^NSArray<SGRStation *> *(NSUInteger count) {
        NSArray *taken = [left.array subarrayWithRange:NSMakeRange(0, MIN(count, left.count))];
        [left removeObjectsInArray:taken];
        return taken;
    };
    NSMutableArray *tiles = [NSMutableArray array];
    for (SGRStation *station in take(tileCount)) {
        SGRStationItem *tile = [[SGRStationItem alloc] initWithStyle:SGRStationTile];
        [tile configure:station stations:all];
        [self addSubview:tile];
        [tiles addObject:tile];
    }
    _tiles = tiles;
    NSMutableArray *shelves = [NSMutableArray array];
    NSArray *live = take(liveCount), *rows = take(rowCount);
    if (live.count) [shelves addObject:[self shelf:SGL(@"radio.live_radio", @"Listen to Live Radio") style:SGRStationLive stations:live filter:SGRRadioAll]];
    if (rows.count) [shelves addObject:[self shelf:SGL(@"radio.stations", @"Stations") style:SGRStationRow stations:rows filter:SGRRadioAll]];
    for (NSInteger filter = SGRRadioAll + 1; filter < SGRRadioFilterCount; filter++) {
        NSMutableArray *kind = [NSMutableArray array];
        for (NSArray *group in @[left.array, all]) {
            for (SGRStation *station in group) {
                if ((station.genre == filter || station.mood == filter) && ![kind containsObject:station]) [kind addObject:station];
                if (kind.count == coverCount) break;
            }
            if (kind.count >= minimumCovers) break;
        }
        if (kind.count < minimumCovers) continue;
        [left removeObjectsInArray:kind];
        [shelves addObject:[self shelf:SGRRadioFilterName(filter) style:SGRStationCover stations:kind filter:filter]];
    }
    _shelves = shelves;
}

- (CGFloat)layoutShelvesAt:(CGFloat)y {
    CGFloat width = self.bounds.size.width, inner = width - 2 * SGRSideMargin;
    BOOL rtl = SGRRightToLeft(self);
    NSUInteger columns = inner >= 560 ? tileCount : tileCount / 2, i = 0;
    CGFloat side = floor((inner - (columns - 1) * gap) / columns);
    for (SGRStationItem *tile in _tiles) {
        CGFloat x = SGRSideMargin + (i % columns) * (side + gap);
        tile.frame = CGRectMake(rtl ? width - x - side : x, y + (i / columns) * (side + gap), side, side);
        i++;
    }
    if (i) y += ((i + columns - 1) / columns) * (side + gap) - gap + shelfSpacing;
    for (SGRRadioMusicShelf *shelf in _shelves) {
        shelf.frame = CGRectMake(0, y, width, [shelf heightForWidth:width]);
        y = CGRectGetMaxY(shelf.frame) + shelfSpacing;
    }
    return y;
}

- (void)loadImages {
    if (!self.window) return;
    for (SGRStationItem *tile in _tiles) if (CGRectIntersectsRect(self.bounds, tile.frame)) [tile loadImage];
    for (SGRRadioMusicShelf *shelf in _shelves) [shelf loadImages];
}
@end

#import "Core/SGCore.h"
#import "Core/SGLocalize.h"
#import "Artist.h"
#import "Redesigned/Kit/SGRKit.h"
#import "Redesigned/Kit/SGRPass.h"
#import "Redesigned/Pages/SongWash.h"
#import "Settings/SGPageStyle.h"
#import "Shared/ContextMenu/SGMenuPageURI.h"

static const CGFloat kBar = 60, kPill = 36, kInset = 16;
static const CGFloat kUnderBar = 8, kFade = 20;

@interface SGRArtistAboutSheet : UIViewController
- (instancetype)initWithPage:(UIViewController *)page name:(NSString *)name;
@end

@implementation SGRArtistAboutSheet {
    UIViewController *_page;
    NSString *_name;
    UIView *_bar, *_pill, *_holder;
    CAGradientLayer *_edge;
    UILabel *_title;
    SGRGlyphButton *_close;
}

- (instancetype)initWithPage:(UIViewController *)page name:(NSString *)name {
    if (!(self = [super initWithNibName:nil bundle:nil])) return nil;
    _page = page;
    _name = [name copy];
    self.modalPresentationStyle = UIModalPresentationPageSheet;
    self.sheetPresentationController.detents = @[UISheetPresentationControllerDetent.largeDetent];
    SGPresentDark(self);
    if (SGPageColors) self.overrideUserInterfaceStyle = SGPageColors.style;
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    UIView *root = self.view;
    root.backgroundColor = SGPageBackground();
    [SGRSongWash washIn:root];
    [self addChildViewController:_page];
    _holder = [[UIView alloc] initWithFrame:root.bounds];
    _edge = [CAGradientLayer layer];
    _edge.colors = @[(id)UIColor.clearColor.CGColor, (id)UIColor.blackColor.CGColor];
    _holder.layer.mask = _edge;
    [root addSubview:_holder];
    _page.view.frame = _holder.bounds;
    _page.view.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [_holder addSubview:_page.view];
    [_page didMoveToParentViewController:self];
    _bar = [UIView new];
    [root addSubview:_bar];
    _pill = [UIView new];
    _pill.isAccessibilityElement = YES;
    _pill.accessibilityTraits = UIAccessibilityTraitHeader;
    _pill.accessibilityLabel = _name ?: SGL(@"settings.artist.hide.about.title", @"About");
    [_bar addSubview:_pill];
    _title = [UILabel new];
    _title.text = _pill.accessibilityLabel;
    _title.textAlignment = NSTextAlignmentCenter;
    _title.lineBreakMode = NSLineBreakByTruncatingTail;
    [_pill addSubview:_title];
    _close = [SGRGlyphButton buttonWithSymbol:@"xmark" pointSize:17 title:SGL(@"common.close", @"Close")];
    __weak SGRArtistAboutSheet *weakSelf = self;
    _close.onTap = ^{
        SGRArtistAboutSheet *sheet = weakSelf;
        if (!sheet.isBeingDismissed) [sheet dismissViewControllerAnimated:YES completion:nil];
    };
    [_bar addSubview:_close];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    static char pillGlassKey, closeGlassKey;
    CGFloat width = self.view.bounds.size.width, side = SGRGlassCircleSize;
    UIEdgeInsets safe = self.view.safeAreaInsets;
    BOOL rtl = self.view.effectiveUserInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionRightToLeft;
    _bar.frame = CGRectMake(0, safe.top, width, kBar);
    CGFloat top = CGRectGetMaxY(_bar.frame) + kUnderBar - kFade;
    CGFloat height = MAX(kFade, self.view.bounds.size.height - top);
    CGRect below = CGRectMake(0, top, width, height);
    if (!CGRectEqualToRect(_holder.frame, below)) _holder.frame = below;
    CGRect page = CGRectMake(0, kFade, width, height - kFade);
    if (!CGRectEqualToRect(_page.view.frame, page)) _page.view.frame = page;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    _edge.frame = _holder.bounds;
    _edge.locations = @[@(kFade * 0.6 / height), @(kFade * 1.6 / height)];
    [CATransaction commit];
    _title.font = SGCategoryCappedFont(UIFontTextStyleHeadline, UIFontWeightSemibold, UIContentSizeCategoryExtraExtraLarge);
    _title.textColor = SGRPrimary();
    CGFloat margin = MAX(safe.left, safe.right) + kInset + side + kUnderBar;
    CGFloat words = MIN(ceil([_title sizeThatFits:CGSizeZero].width), MAX(0, width - 2 * (margin + kInset)));
    _pill.frame = CGRectMake(round((width - words) / 2) - kInset, (kBar - kPill) / 2, words + 2 * kInset, kPill);
    _title.frame = CGRectMake(kInset, 0, words, kPill);
    SGRGlassCapsuleInside(_pill, &pillGlassKey, _pill.bounds.size, NO);
    [_pill bringSubviewToFront:_title];
    _close.frame = CGRectMake(rtl ? kInset + safe.left : width - kInset - safe.right - side, (kBar - side) / 2, side, side);
    SGRGlassInside(_close, &closeGlassKey, side);
}

@end

static BOOL holdsAbout(UIViewController *controller) {
    if ([controller isKindOfClass:SGClassOnce(NSClassFromString(@"SPTArtistAboutViewController"))]) return YES;
    for (UIViewController *child in controller.childViewControllers) if (holdsAbout(child)) return YES;
    return NO;
}

static BOOL isAbout(UIViewController *controller, UIView *artist) {
    if (!SGClassNamed(controller.class, @"PageHosting") || controller.isViewLoaded) return holdsAbout(controller);
    if (!artist) return NO;
    NSString *uri = SGRPageURI(controller, @"URI") ?: SGRPageURI(controller, @"spt_pageURI");
    if (![uri isEqual:[SGRArtistPageArtist(artist, NULL) stringByAppendingString:@":about"]]) return NO;
    [controller loadViewIfNeeded];
    return holdsAbout(controller);
}

%hook SPNavigationController
- (void)pushViewController:(UIViewController *)controller animated:(BOOL)animated {
    UINavigationController *navigation = (UINavigationController *)self;
    if (!controller || controller.parentViewController || controller.presentingViewController || controller.presentedViewController ||
        !navigation.viewIfLoaded.window || !navigation.viewControllers.count || navigation.presentedViewController ||
        (!SGClassNamed(controller.class, @"PageHosting") && ![controller isKindOfClass:SGClassOnce(NSClassFromString(@"SPTArtistAboutViewController"))])) {
        %orig;
        return;
    }
    UIView *artist = SGFirstView(navigation.topViewController.viewIfLoaded, ^BOOL(UIView *view) {
        return [view.accessibilityIdentifier isEqual:@"creator-page"];
    });
    if (!isAbout(controller, artist)) {
        %orig;
        return;
    }
    NSString *name = nil;
    if (artist) SGRArtistPageArtist(artist, &name);
    SGRArtistAboutSheet *sheet = [[SGRArtistAboutSheet alloc] initWithPage:controller name:name];
    [navigation presentViewController:sheet animated:animated completion:nil];
}
%end

static void clearGround(UIView *view, NSUInteger depth) {
    if (view.backgroundColor && SGIsBaseSurface(view.backgroundColor.CGColor)) view.backgroundColor = UIColor.clearColor;
    if (depth) for (UIView *child in view.subviews) clearGround(child, depth - 1);
}

static void collectLeaves(UIView *view, NSMutableArray<UIView *> *into) {
    if (view.hidden || view.alpha < 0.01) return;
    if ([view isKindOfClass:UILabel.class] || [view isKindOfClass:UIImageView.class] || SGClassNamed(view.class, @"IconView")) {
        if (view.bounds.size.width >= 1) [into addObject:view];
        return;
    }
    for (UIView *child in view.subviews) collectLeaves(child, into);
}

static UIView *groupCardIn(UIView *parent, UIView *card, CGRect frame) {
    if (!card) {
        card = [[UIView alloc] initWithFrame:frame];
        card.userInteractionEnabled = NO;
        card.layer.cornerRadius = SGCardRadius;
        card.layer.cornerCurve = kCACornerCurveContinuous;
    }
    if (card.superview != parent) [parent insertSubview:card atIndex:0];
    if (!CGRectEqualToRect(card.frame, frame)) card.frame = frame;
    if (![card.backgroundColor isEqual:SGCardBackground()]) card.backgroundColor = SGCardBackground();
    return card;
}

static void groupLinks(UIView *root) {
    static char cardsKey;
    Class rowClass = SGClassOnce(NSClassFromString(@"_TtC23ArtistAbout_CommonUIKit18ArtistAboutRowView"));
    Class listeners = SGClassOnce(NSClassFromString(@"SPTArtistAboutListenersView"));
    Class rank = SGClassOnce(NSClassFromString(@"SPTArtistAboutRankView"));
    BOOL (^isRow)(UIView *) = ^BOOL(UIView *view) {
        return [view isKindOfClass:rowClass] || [view isKindOfClass:listeners] || [view isKindOfClass:rank];
    };
    NSMapTable<UIView *, NSMutableArray<UIView *> *> *groups = [NSMapTable strongToStrongObjectsMapTable];
    SGForEachView(root, ^(UIView *view) {
        if (view.hidden || view.alpha < 0.01 || !view.superview || CGRectIsEmpty(view.frame) || !isRow(view)) return;
        for (UIView *up = view.superview; up && up != root; up = up.superview) if (isRow(up)) return;
        NSMutableArray<UIView *> *rows = [groups objectForKey:view.superview];
        if (!rows) [groups setObject:rows = [NSMutableArray array] forKey:view.superview];
        [rows addObject:view];
    });
    NSMutableArray<UIView *> *cards = objc_getAssociatedObject(root, &cardsKey);
    if (!cards) objc_setAssociatedObject(root, &cardsKey, cards = [NSMutableArray array], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    NSUInteger used = 0;
    CGFloat width = root.bounds.size.width;
    BOOL rtl = root.effectiveUserInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionRightToLeft;
    for (UIView *parent in groups) {
        NSArray<UIView *> *rows = [[groups objectForKey:parent] sortedArrayUsingComparator:^NSComparisonResult(UIView *a, UIView *b) {
            CGFloat ay = CGRectGetMinY(a.frame), by = CGRectGetMinY(b.frame);
            return ay < by ? NSOrderedAscending : ay > by ? NSOrderedDescending : NSOrderedSame;
        }];
        NSMutableArray<NSMutableArray<UIView *> *> *runs = [NSMutableArray array];
        CGFloat end = -CGFLOAT_MAX;
        for (UIView *row in rows) {
            if (!runs.count || CGRectGetMinY(row.frame) > end + 28) [runs addObject:[NSMutableArray array]];
            [runs.lastObject addObject:row];
            end = MAX(end, CGRectGetMaxY(row.frame));
        }
        for (NSArray<UIView *> *run in runs) {
            CGRect whole = CGRectNull;
            NSMutableArray<UIView *> *leaves = [NSMutableArray array];
            for (UIView *row in run) {
                whole = CGRectUnion(whole, row.frame);
                collectLeaves(row, leaves);
            }
            CGRect card = [parent convertRect:CGRectMake(kInset, 0, width - 2 * kInset, 1) fromView:root];
            card.origin.y = CGRectGetMinY(whole) - 8;
            card.size.height = whole.size.height + 16;
            cards[used] = groupCardIn(parent, used < cards.count ? cards[used] : nil, card);
            used++;
            CGFloat (^lead)(UIView *) = ^CGFloat(UIView *leaf) {
                CGRect frame = SGFrameIn(leaf, root);
                CGFloat x = CGRectGetMinX(frame) - leaf.transform.tx;
                return rtl ? width - x - frame.size.width : x;
            };
            CGFloat first = CGFLOAT_MAX, last = 0;
            for (UIView *leaf in leaves) {
                CGFloat x = lead(leaf);
                if (x < width / 2) first = MIN(first, x);
                else last = MAX(last, x + leaf.bounds.size.width);
            }
            CGFloat in = first < CGFLOAT_MAX ? MAX(0, 2 * kInset - first) : 0;
            CGFloat out = MAX(0, last - (width - 2 * kInset));
            for (UIView *leaf in leaves) {
                CGFloat move = round(lead(leaf) < width / 2 ? in : -out);
                CGAffineTransform wanted = CGAffineTransformMakeTranslation(rtl ? -move : move, 0);
                if (!CGAffineTransformEqualToTransform(leaf.transform, wanted)) leaf.transform = wanted;
            }
        }
    }
    while (cards.count > used) {
        [cards.lastObject removeFromSuperview];
        [cards removeLastObject];
    }
}

%ctor {
    if (!SGRedesignedUI()) return;
    %init;
    SGRequireClasses(@[@"SPNavigationController"]);
    SGRPassController(NSClassFromString(@"SPTArtistAboutViewController"), ^(UIViewController *controller) {
        UIView *root = controller.viewIfLoaded;
        if (!root.window) return;
        UIViewController *parent = controller.parentViewController;
        while (parent && ![parent isKindOfClass:SGRArtistAboutSheet.class]) parent = parent.parentViewController;
        if (!parent) return;
        clearGround(root, 4);
        groupLinks(root);
        for (UIView *view in root.subviews) if ([view isKindOfClass:UIScrollView.class]) ((UIScrollView *)view).showsVerticalScrollIndicator = NO;
    });
}

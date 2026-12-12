#import "Pages.h"
#import "Redesigned/Kit/SGRGlass.h"
#import "Settings/SGPage.h"
#import <objc/runtime.h>

@interface SGRPageBarPlates : NSObject
@property (nonatomic, strong) NSMutableArray<UIView *> *plates;
@property (nonatomic, strong) NSMapTable<UIView *, CALayer *> *masked;
@property (nonatomic) UIUserInterfaceStyle priorStyle;
@property (nonatomic, strong) UIView *cover;
@property (nonatomic, strong) UIView *titlePill;
@end
@implementation SGRPageBarPlates
@end

static char kBar, kGlass;

// The bar's own background is hidden so the glass plates are all that is drawn, which leaves the band behind them
// clear: a mod settings page scrolled under it showed its rows beside and behind the title plate, half cut by it.
// The band gets the page's black instead, with a short fade below it, so rows leave under the bar rather than
// through it. It sits under the bar, so the plates stay on top. Other pages keep Spotify's own look.
static const CGFloat kCoverFade = 10;

static void removeCover(SGRPageBarPlates *state) {
    [state.cover removeFromSuperview];
    state.cover = nil;
}

static void placeCover(SGRPageBarPlates *state, UINavigationController *nav, UINavigationBar *bar) {
    UIView *host = nav.viewIfLoaded;
    if (!host || bar.superview != host) { removeCover(state); return; }
    CGFloat band = CGRectGetMaxY(bar.frame);
    if (!state.cover) {
        UIView *cover = [UIView new];
        cover.userInteractionEnabled = NO;
        cover.accessibilityElementsHidden = YES;
        cover.backgroundColor = UIColor.blackColor;
        cover.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        UIView *fade = [UIView new];
        fade.tag = 1;
        fade.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleTopMargin;
        CAGradientLayer *gradient = [CAGradientLayer layer];
        gradient.colors = @[(id)UIColor.blackColor.CGColor, (id)[UIColor.blackColor colorWithAlphaComponent:0].CGColor];
        [fade.layer addSublayer:gradient];
        [cover addSubview:fade];
        state.cover = cover;
    }
    UIView *cover = state.cover;
    if (cover.superview != host || [host.subviews indexOfObject:cover] > [host.subviews indexOfObject:bar])
        [host insertSubview:cover belowSubview:bar];
    CGRect frame = CGRectMake(0, 0, host.bounds.size.width, band);
    if (!CGRectEqualToRect(cover.frame, frame)) cover.frame = frame;
    UIView *fade = [cover viewWithTag:1];
    CGRect fadeFrame = CGRectMake(0, band, host.bounds.size.width, kCoverFade);
    if (!CGRectEqualToRect(fade.frame, fadeFrame)) {
        // The fade hangs below the cover's own bounds, so the cover must not clip it.
        fade.frame = fadeFrame;
        [fade.layer.sublayers.firstObject setFrame:fade.bounds];
    }
    cover.clipsToBounds = NO;
}

// A mod settings page's title plate is a pill of its own, on top of the bar's other views. The title that shows on
// these pages is not drawn where the title control is (that control can still hold the root's "Retrine"), so a plate
// placed behind the bar's views either covered the page's title or left both titles showing through. The pill is
// solid under its glass and wide enough for the page's own title in the bar's title font, so whatever the bar draws
// beneath it is hidden, and the page's title is drawn inside it.
static const NSInteger kTitleBackingTag = 0x5347, kTitleLabelTag = 0x5348;
static const CGFloat kTitleSide = 60, kTitlePad = 32;

static void removeTitlePill(SGRPageBarPlates *state) {
    [state.titlePill removeFromSuperview];
    state.titlePill = nil;
}

static void placeTitlePill(SGRPageBarPlates *state, UINavigationBar *bar, UIView *content, NSString *text, CGPoint center) {
    UIView *pill = state.titlePill;
    if (!pill) {
        pill = [UIView new];
        pill.userInteractionEnabled = NO;
        pill.accessibilityElementsHidden = YES;
        pill.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;
        UIView *backing = [UIView new];
        backing.tag = kTitleBackingTag;
        backing.backgroundColor = [UIColor colorWithWhite:0.17 alpha:1];
        backing.clipsToBounds = YES;
        [pill addSubview:backing];
        UILabel *label = [UILabel new];
        label.tag = kTitleLabelTag;
        label.textAlignment = NSTextAlignmentCenter;
        label.lineBreakMode = NSLineBreakByTruncatingTail;
        label.textColor = UIColor.whiteColor;
        label.font = [UIFont systemFontOfSize:17 weight:UIFontWeightSemibold];
        [pill addSubview:label];
        state.titlePill = pill;
    }
    UILabel *label = (UILabel *)[pill viewWithTag:kTitleLabelTag];
    UIView *backing = [pill viewWithTag:kTitleBackingTag];
    CGFloat room = MAX(44, content.bounds.size.width - 2 * kTitleSide);
    CGFloat textWidth = ceil([text sizeWithAttributes:@{NSFontAttributeName: label.font}].width);
    CGSize size = CGSizeMake(MAX(44, MIN(textWidth + kTitlePad, room)), 44);
    if (![label.text isEqualToString:text]) label.text = text;
    if (pill.superview != bar || bar.subviews.lastObject != pill) [bar addSubview:pill];
    CGRect frame = CGRectMake(round(center.x - size.width / 2), round(center.y - size.height / 2), size.width, size.height);
    if (!CGRectEqualToRect(pill.frame, frame)) pill.frame = frame;
    backing.frame = pill.bounds;
    backing.layer.cornerRadius = size.height / 2;
    SGRGlassCapsuleInside(pill, &kGlass, size, NO);
    [pill sendSubviewToBack:backing];
    label.frame = CGRectMake(kTitlePad / 2, 0, size.width - kTitlePad, size.height);
    [pill bringSubviewToFront:label];
}

static void conceal(SGRPageBarPlates *state, UIView *background) {
    if (!background || [state.masked objectForKey:background]) return;
    if (background.layer.mask) return;
    CALayer *mask = [CALayer layer];
    [state.masked setObject:mask forKey:background];
    background.layer.mask = mask;
}

static void place(SGRPageBarPlates *state, NSUInteger index, UIView *content, UIView *source, CGSize size) {
    if (index == state.plates.count) {
        UIView *holder = [UIView new];
        holder.userInteractionEnabled = NO;
        holder.accessibilityElementsHidden = YES;
        holder.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;
        [state.plates addObject:holder];
    }
    UIView *holder = state.plates[index];
    if (holder.superview != content || content.subviews[index] != holder)
        [content insertSubview:holder atIndex:index];
    CGRect control = [source convertRect:source.bounds toView:content];
    CGRect frame = CGRectMake(round(CGRectGetMidX(control) - size.width/2),
                              round(CGRectGetMidY(control) - size.height/2), size.width, size.height);
    if (!CGRectEqualToRect(holder.frame, frame)) holder.frame = frame;
    SGRGlassCapsuleInside(holder, &kGlass, size, NO);
}

void SGRLayoutPageBar(UINavigationBar *bar) {
    UINavigationController *nav = nil;
    for (UIResponder *r = bar.nextResponder; r; r = r.nextResponder) {
        if ([r isKindOfClass:UINavigationController.class]) { nav = (id)r; break; }
    }
    SGRPageBarPlates *state = objc_getAssociatedObject(bar, &kBar);
    if (!bar.window || nav.navigationBar != bar || !SGRPageWantsBar(nav.topViewController)) {
        for (UIView *plate in state.plates) [plate removeFromSuperview];
        removeCover(state);
        removeTitlePill(state);
        for (UIView *v in state.masked)
            if (v.layer.mask == [state.masked objectForKey:v]) v.layer.mask = nil;
        if (state) {
            if (bar.overrideUserInterfaceStyle == UIUserInterfaceStyleDark) bar.overrideUserInterfaceStyle = state.priorStyle;
            objc_setAssociatedObject(bar, &kBar, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        return;
    }
    if (!state) {
        state = [SGRPageBarPlates new];
        state.priorStyle = bar.overrideUserInterfaceStyle;
        state.plates = [NSMutableArray array];
        state.masked = [NSMapTable weakToStrongObjectsMapTable];
        objc_setAssociatedObject(bar, &kBar, state, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (bar.overrideUserInterfaceStyle != UIUserInterfaceStyleDark) bar.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;
    UIView *content = nil, *background = nil;
    for (UIView *sub in bar.subviews) {
        if ([sub isKindOfClass:NSClassFromString(@"_UINavigationBarContentView")]) content = sub;
        else if ([sub isKindOfClass:NSClassFromString(@"_UIBarBackground")]) background = sub;
    }
    NSUInteger used = 0;
    NSString *pageTitle = nil;
    if (SGRPageIsMod(nav.topViewController))
        pageTitle = nav.topViewController.title.length ? nav.topViewController.title : bar.topItem.title;
    BOOL pill = pageTitle.length > 0;
    CGPoint pillCenter = [content convertPoint:CGPointMake(CGRectGetMidX(content.bounds), CGRectGetMidY(content.bounds)) toView:bar];
    for (UIView *sub in content.subviews) {
        if (sub.hidden || sub.alpha <= 0 || CGRectIsEmpty(sub.bounds)) continue;
        if ([sub isKindOfClass:NSClassFromString(@"_UINavigationBarTitleControl")] && pill) {
            pillCenter = [sub convertPoint:CGPointMake(CGRectGetMidX(sub.bounds), CGRectGetMidY(sub.bounds)) toView:bar];
        } else if ([sub isKindOfClass:NSClassFromString(@"_UINavigationBarTitleControl")] && bar.topItem.title.length) {
            CGSize size = CGSizeMake(MIN(sub.bounds.size.width + 24, content.bounds.size.width), 44);
            place(state, used++, content, sub, size);
        } else if ([sub isKindOfClass:NSClassFromString(@"_UIButtonBarButton")]) {
            place(state, used++, content, sub, CGSizeMake(MAX(44, sub.bounds.size.width), 44));
        } else if ([sub isKindOfClass:NSClassFromString(@"_UIButtonBarStackView")]) {
            for (UIView *button in sub.subviews)
                if (!button.hidden && button.alpha > 0 && !CGRectIsEmpty(button.bounds))
                    place(state, used++, content, button, CGSizeMake(MAX(44, button.bounds.size.width), 44));
        }
    }
    while (state.plates.count > used) {
        [state.plates.lastObject removeFromSuperview];
        [state.plates removeLastObject];
    }
    if (!used && !pill) {
        removeCover(state);
        removeTitlePill(state);
        for (UIView *v in state.masked)
            if (v.layer.mask == [state.masked objectForKey:v]) v.layer.mask = nil;
        [state.masked removeAllObjects];
        return;
    }
    conceal(state, background);
    if (pill) placeTitlePill(state, bar, content, pageTitle, pillCenter);
    else removeTitlePill(state);
    if (SGRPageIsMod(nav.topViewController)) placeCover(state, nav, bar);
    else removeCover(state);
    for (UIView *sub in nav.viewIfLoaded.subviews) {
        CGRect navigationBand = [bar convertRect:bar.bounds toView:nav.viewIfLoaded];
        if (![sub isMemberOfClass:UIView.class] || CGRectGetMaxY(sub.frame) > CGRectGetMaxY(navigationBand) + 1 ||
            !CGRectIntersectsRect(sub.frame, navigationBand)) continue;
        for (UIView *child in sub.subviews)
            if ([child isKindOfClass:UIVisualEffectView.class]) conceal(state, sub);
    }
}

#import "Core/SGCore.h"
#import "Redesigned/Kit/SGRKit.h"
#import "Redesigned/Kit/SGRPass.h"
#import "Redesigned/Kit/SGRChips.h"
#import "Redesigned/Kit/SGRPageTitle.h"

static const CGFloat kBackReach = 48;

%group SGRBackReach
%hook _TtC28EncoreConsumerMobile_BaseKit16HeaderBackButton
- (BOOL)pointInside:(CGPoint)point withEvent:(UIEvent *)event {
    BOOL inside = %orig;
    if (inside) return YES;
    UIView *button = (UIView *)self;
    CGRect bounds = button.bounds;
    if (CGRectIsEmpty(bounds) || CGRectContainsPoint(bounds, point) || button.hidden ||
        button.alpha <= 0.01 || !button.userInteractionEnabled) return NO;
    return CGRectContainsPoint(CGRectInset(bounds, MIN(0, (bounds.size.width - kBackReach) / 2),
                                                  MIN(0, (bounds.size.height - kBackReach) / 2)), point);
}
%end
%end

%ctor {
    if (!SGRedesignedUI()) return;
    SGRPassView(NSClassFromString(@"Profile_CommonImpl.ProfileView"), ^(UIView *page) {
        SGRDisableLargeTitle(SGRNavigationPage(page).navigationItem);
        if (!SGBelowiOS26()) return;
        static char headerKey, moreKey, trailingKey, pinnedKey, backKey;
        UIView *header = SGRFindByIdentifier(page, @"Components.UI.ProfileHeader", &headerKey);
        if (!page.window || !header) return;
        UIView *more = SGRFindByIdentifier(header, @"Components.UI.ContextMenuButton*", &moreKey);
        UIView *trailing = SGRFindByIdentifier(header, @"Components.UI.NavigationBarContextMenuButton", &trailingKey);
        if (SGRPinnedMore(page, &pinnedKey, more ?: trailing)) {
            SGRBlankView(more);
            SGRBlankView(trailing);
        }
        SGRGlassBackButton(SGRFindByIdentifier(header, @"Components.Header.UI.BackButton", &backKey), NO);
        SGRGlassIdentifiedControls(header, @[@"Components.UI.ShareButton"]);
    });
    if (SGBelowiOS26() && NSClassFromString(@"_TtC28EncoreConsumerMobile_BaseKit16HeaderBackButton")) {
        %init(SGRBackReach);
    }
}

#import "Navbar.h"
#import "Core/SGLocalize.h"
#import "Redesigned/Discover/DiscoverFeed.h"
#import "Redesigned/Radio/RadioPlacement.h"
#import "Shared/Navigation/TabIcons.h"

#define SGRRadioTabID @"retrine.radio"
#define SGRDiscoverTabID @"retrine.discover"

static inline BOOL SGRNavbarPageID(id ident) {
    return [ident isEqual:SGRRadioTabID] || ([ident isEqual:SGRDiscoverTabID] && SGRDiscoverEnabled());
}

static inline NSArray *SGRNavbarWithPages(NSArray *visible, NSDictionary **radio, NSDictionary **discover) {
    if (SGRDiscoverEnabled() && ![[visible[0] valueForKey:SGRNavbarID] containsObject:SGRDiscoverTabID] &&
        ![[visible[1] valueForKey:SGRNavbarID] containsObject:SGRDiscoverTabID]) {
        NSDictionary *entry = @{SGRNavbarID: SGRDiscoverTabID, SGRNavbarTitle: SGL(@"discover.title", @"Discover"),
                                SGRNavbarIcon: @"sparkles", SGRNavbarIconSet: SGTabIconSetSymbols};
        NSMutableArray *main = [visible[0] mutableCopy];
        NSUInteger at = MIN(1, main.count);
        for (NSUInteger i = 0; i < main.count; i++) {
            id ident = main[i][SGRNavbarID];
            if (!main[i][SGRNavbarURI] && [ident isKindOfClass:NSString.class] &&
                SGRNavbarSamePage(SGStockNavbarPage(ident), @"spotify:home")) {
                at = i + 1;
                break;
            }
        }
        [main insertObject:entry atIndex:at];
        if (discover) *discover = entry;
        visible = @[main, visible[1]];
    }
    if (SGRRadioLocation() != SGRRadioTab) return visible;
    NSDictionary *entry = @{SGRNavbarID: SGRRadioTabID, SGRNavbarTitle: SGL(@"radio.title", @"Radio"),
                            SGRNavbarIcon: @"dot.radiowaves.left.and.right", SGRNavbarIconSet: SGTabIconSetSymbols};
    if (radio) *radio = entry;
    return @[[visible[0] arrayByAddingObject:entry], visible[1]];
}

// What the Gradient page offers and what the hooks read back, one entry per setting: the names, the
// key it is stored under and the index it falls back to. HomeGradient.x carries the numbers behind
// the names, in the same order as the names themselves.
#import "Core/SGCore.h"
#import "Home.h"

// The key, the fallback and how many names there are, which the hooks read on every layout pass. The names themselves
// are not kept here: they are read again each time the page asks, so a language change shows in them at once.
static NSDictionary *choiceDef(SGHomeChoice choice) {
    static NSDictionary<NSNumber *, NSDictionary *> *table;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        table = @{
            // Eight rotations of the green the wash was born as, at the same depth and saturation
            // around the wheel, so each of them sits behind white text the way the green does.
            @(SGHomeChoiceTint): @{@"key": @"spotifyglass.homeGradientTint", @"default": @0, @"count": @9},
            @(SGHomeChoiceStrength): @{@"key": @"spotifyglass.homeGradientStrength", @"default": @1, @"count": @3},
            @(SGHomeChoiceHeight): @{@"key": @"spotifyglass.homeGradientHeight", @"default": @1, @"count": @4},
        };
    });
    return table[@(choice)] ?: table[@(SGHomeChoiceTint)];
}

NSArray<NSString *> *SGHomeChoiceNames(SGHomeChoice choice) {
    switch (choice) {
        case SGHomeChoiceStrength:
            return @[SGL(@"settings.home.gradient.strength.subtle", @"Subtle"), SGL(@"settings.home.gradient.strength.medium", @"Medium"),
                     SGL(@"settings.home.gradient.strength.bold", @"Bold")];
        case SGHomeChoiceHeight:
            return @[SGL(@"settings.home.gradient.height.short", @"Short"), SGL(@"settings.home.gradient.height.medium", @"Medium"),
                     SGL(@"settings.home.gradient.height.tall", @"Tall"), SGL(@"settings.home.gradient.height.whole_screen", @"The whole screen")];
        default:
            return @[SGL(@"settings.home.gradient.tint.spotify_green", @"Spotify green"), SGL(@"settings.home.gradient.tint.teal", @"Teal"),
                     SGL(@"settings.home.gradient.tint.blue", @"Blue"), SGL(@"settings.home.gradient.tint.indigo", @"Indigo"),
                     SGL(@"settings.home.gradient.tint.purple", @"Purple"), SGL(@"settings.home.gradient.tint.pink", @"Pink"),
                     SGL(@"settings.home.gradient.tint.red", @"Red"), SGL(@"settings.home.gradient.tint.amber", @"Amber"),
                     SGL(@"menu.custom", @"Custom")];
    }
}

NSString *SGHomeChoiceKey(SGHomeChoice choice) {
    return choiceDef(choice)[@"key"];
}

NSInteger SGHomeChoiceDefault(SGHomeChoice choice) {
    return [choiceDef(choice)[@"default"] integerValue];
}

NSInteger SGHomeChoiceValue(SGHomeChoice choice) {
    NSDictionary *def = choiceDef(choice);
    NSInteger fallback = [def[@"default"] integerValue];
    NSInteger index = SGInt(def[@"key"], fallback);
    return index >= 0 && index < [def[@"count"] integerValue] ? index : fallback;
}

static const uint32_t kTints[] = {0x0B4110, 0x0B4138, 0x0B2B41, 0x160B41, 0x330B41, 0x410B2E, 0x410B10, 0x412A0B};

NSInteger SGHomeCustomTintIndex(void) {
    return sizeof(kTints) / sizeof(kTints[0]);
}

uint32_t SGHomeTint(NSInteger index, BOOL swatch) {
    BOOL custom = index == SGHomeCustomTintIndex();
    NSInteger rgb = custom ? SGInt(SGKeyHomeGradientCustom, -1) : kTints[index];
    if (rgb < 0 || rgb > 0xFFFFFF) rgb = SGHomeTint(0, YES);
    NSInteger strongest = MAX(MAX(rgb >> 16, (rgb >> 8) & 0xFF), rgb & 0xFF);
    // Keep custom hues dark enough for white text, and brighten only the preset swatches.
    if (custom ? (swatch || strongest <= 0x41) : !swatch) return (uint32_t)rgb;
    CGFloat scale = (swatch ? 0xD8 : 0x41) / (CGFloat)strongest;
    uint32_t result = 0;
    for (int shift = 16; shift >= 0; shift -= 8) result |= (uint32_t)round(((rgb >> shift) & 0xFF) * scale) << shift;
    return result;
}

#import <Foundation/Foundation.h>

#define SGKeyPickedQuality @"spotifyglass.player.audioQuality.level"
#define SGKeyPickedCellularQuality @"spotifyglass.player.audioQuality.cellular"
#define SGKeyPickedWifiQuality @"spotifyglass.player.audioQuality.wifi"
#define SGKeyLosslessSavedQuality @"spotifyglass.lossless.savedQuality"

static inline BOOL SGValidPickedQuality(id value) {
    return [value isKindOfClass:NSNumber.class] && CFGetTypeID((__bridge CFTypeRef)value) != CFBooleanGetTypeID() &&
        !CFNumberIsFloatType((__bridge CFNumberRef)value) && [value longLongValue] >= 1 && [value longLongValue] <= 5;
}

void SGPickStreamQuality(NSInteger level);
// Main thread, like lowering and restoring. Returns the level kept, or -1 if unavailable.
NSInteger SGPickConnectionQuality(NSInteger level, BOOL cellular);
NSInteger SGPickedStreamQuality(void);
void SGForgetStreamQualityPick(void);
BOOL SGStreamQualityLowered(void);
BOOL SGHoldStreamQuality(void);
// Whether this thread is currently writing Spotify's streaming quality preferences.
BOOL SGStreamQualityWriting(void);
// Main thread. Forgets any settled persisted pick superseded by an external Spotify setting change.
void SGExternalStreamQualityChanged(NSInteger level, BOOL cellular);

// Spotify's streaming quality settings, cellular (metered) and Wi-Fi (non-metered), as its own levels.
// NO until Spotify has read its user's settings (SGSpotifyPreferences).
BOOL SGStreamQuality(NSInteger *metered, NSInteger *nonMetered);
BOOL SGSetStreamQuality(NSInteger metered, NSInteger nonMetered);
// Main thread. Spotify's lowest quality while `lower` (where low is not offered, Spotify plays its next lowest),
// the user's own otherwise. The user's quality is kept across launches and put back at the next launch, even with
// lossless off. A quality the user picks while it is lowered stands.
void SGLosslessLowerQuality(BOOL lower);
void SGLosslessPreferencesReady(void);

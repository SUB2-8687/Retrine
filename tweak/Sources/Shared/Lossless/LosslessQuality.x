// Spotify's streaming quality, read and set through its own preferences object (Shared/SpotifyPrefs).
#import "Core/SGCore.h"
#import "Shared/SpotifyPrefs/SpotifyPrefs.h"
#import "Shared/WireGuard/SGWGABI.h"
#import "LosslessQuality.h"
#import "SGLossless.h"

static const NSInteger kLowest = 1;
static const NSTimeInterval kPickSettles = 6;
typedef NS_ENUM(NSUInteger, Pick) { Both, Cellular, Wifi, PickCount };
typedef NS_ENUM(NSUInteger, PickState) { PickRestored, PickSettling, PickSettled };
static NSString *const pickKeys[PickCount] = {SGKeyPickedQuality, SGKeyPickedCellularQuality, SGKeyPickedWifiQuality};
static PickState sg_pickState[PickCount];
static NSTimeInterval sg_pickedAt[PickCount];
static BOOL sg_pending, sg_lower;
static _Thread_local BOOL sg_writing;

static BOOL qualityAPI(SPTPreferences *preferences) {
    if (!preferences) return NO;
    static BOOL available;
    // Preference access is main-thread only. A replacement capture can have a different ABI.
    static Class last;
    Class cls = object_getClass(preferences);
    if (last != cls) {
        last = cls;
        available = SGWGMethodMatches(class_getInstanceMethod(cls, @selector(audioPlayBitrate)), @encode(NSInteger), @[]) &&
            SGWGMethodMatches(class_getInstanceMethod(cls, @selector(audioPlayBitrateNonMetered)), @encode(NSInteger), @[]) &&
            SGWGMethodMatches(class_getInstanceMethod(cls, @selector(setAudioPlayBitrate:)), "v", @[@(@encode(NSInteger))]) &&
            SGWGMethodMatches(class_getInstanceMethod(cls, @selector(setAudioPlayBitrateNonMetered:)), "v", @[@(@encode(NSInteger))]);
        if (!available) {
            static dispatch_once_t once;
            dispatch_once(&once, ^{ SGLog(@"lossless: streaming quality API unavailable"); });
        }
    }
    return available;
}

BOOL SGStreamQuality(NSInteger *metered, NSInteger *nonMetered) {
    SPTPreferences *preferences = SGSpotifyPreferences();
    if (!qualityAPI(preferences)) return NO;
    *metered = preferences.audioPlayBitrate;
    *nonMetered = preferences.audioPlayBitrateNonMetered;
    return YES;
}

BOOL SGSetStreamQuality(NSInteger metered, NSInteger nonMetered) {
    SPTPreferences *preferences = SGSpotifyPreferences();
    if (!qualityAPI(preferences)) return NO;
    BOOL wasWriting = sg_writing;
    sg_writing = YES;
    if (preferences.audioPlayBitrate != metered) preferences.audioPlayBitrate = metered;
    if (preferences.audioPlayBitrateNonMetered != nonMetered) preferences.audioPlayBitrateNonMetered = nonMetered;
    sg_writing = wasWriting;
    return preferences.audioPlayBitrate == metered && preferences.audioPlayBitrateNonMetered == nonMetered;
}

BOOL SGStreamQualityWriting(void) { return sg_writing; }

static NSInteger picked(Pick pick) {
    NSNumber *value = [NSUserDefaults.standardUserDefaults objectForKey:pickKeys[pick]];
    return SGValidPickedQuality(value) ? value.integerValue : 0;
}

NSInteger SGPickedStreamQuality(void) { return picked(Both); }

static void forget(Pick pick) {
    sg_pickState[pick] = PickRestored;
    sg_pickedAt[pick] = 0;
    [NSUserDefaults.standardUserDefaults removeObjectForKey:pickKeys[pick]];
}

void SGForgetStreamQualityPick(void) {
    for (Pick pick = Both; pick < PickCount; ++pick) forget(pick);
}

BOOL SGStreamQualityLowered(void) {
    return [NSUserDefaults.standardUserDefaults arrayForKey:SGKeyLosslessSavedQuality].count == 2;
}

static void disableDowngrade(SPTPreferences *preferences) {
    Class cls = object_getClass(preferences);
    if (cls && SGWGMethodMatches(class_getInstanceMethod(cls, @selector(audioAllowDowngrade)), @encode(BOOL), @[]) &&
        SGWGMethodMatches(class_getInstanceMethod(cls, @selector(setAudioAllowDowngrade:)), "v", @[@(@encode(BOOL))]) &&
        preferences.audioAllowDowngrade) preferences.audioAllowDowngrade = NO;
}

static BOOL settlePick(Pick pick, BOOL matches) {
    NSTimeInterval now = NSProcessInfo.processInfo.systemUptime;
    if (matches) {
        if (sg_pickState[pick] == PickRestored ||
            (sg_pickState[pick] == PickSettling && now - sg_pickedAt[pick] >= kPickSettles))
            sg_pickState[pick] = PickSettled;
        return YES;
    }
    if (sg_pickState[pick] == PickRestored) {
        sg_pickState[pick] = PickSettling;
        sg_pickedAt[pick] = now;
        return YES;
    }
    if (sg_pickState[pick] == PickSettled || now - sg_pickedAt[pick] >= kPickSettles) {
        forget(pick);
        return NO;
    }
    return YES;
}

static NSInteger applyLevel(Pick pick, NSInteger level, BOOL settling) {
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    NSArray *saved = [defaults arrayForKey:SGKeyLosslessSavedQuality];
    SPTPreferences *preferences = SGSpotifyPreferences();
    BOOL hasSaved = saved.count == 2;
    BOOL hasAPI = qualityAPI(preferences);
    if (!hasAPI) {
        if (!hasSaved || !settling) return -1;
        NSInteger savedCell = [saved[0] integerValue], savedWifi = [saved[1] integerValue];
        BOOL matches = (pick == Wifi || savedCell == level) && (pick == Cellular || savedWifi == level);
        if (!settlePick(pick, matches)) return -1;
        if (!matches) {
            NSArray *updated = @[pick == Wifi ? saved[0] : @(level), pick == Cellular ? saved[1] : @(level)];
            [defaults setObject:updated forKey:SGKeyLosslessSavedQuality];
        }
        return level;
    }
    NSInteger liveCell = preferences.audioPlayBitrate;
    NSInteger liveWifi = preferences.audioPlayBitrateNonMetered;
    // Restoration only replaces a connection that is still forced to kLowest.
    BOOL cellLowered = hasSaved && liveCell == kLowest;
    BOOL wifiLowered = hasSaved && liveWifi == kLowest;
    NSInteger effectiveCell = cellLowered ? [saved[0] integerValue] : liveCell;
    NSInteger effectiveWifi = wifiLowered ? [saved[1] integerValue] : liveWifi;
    BOOL matches = (pick == Wifi || effectiveCell == level) && (pick == Cellular || effectiveWifi == level);
    if (settling && !settlePick(pick, matches)) return -1;
    NSInteger kept = level;
    if (!matches) {
        NSInteger nextSavedCell = hasSaved ? [saved[0] integerValue] : 0;
        NSInteger nextSavedWifi = hasSaved ? [saved[1] integerValue] : 0;
        BOOL updateSaved = NO;
        BOOL wasWriting = sg_writing;
        sg_writing = YES;
        if (pick == Both) {
            if (!cellLowered && liveCell != level) preferences.audioPlayBitrate = level;
            if (!wifiLowered && liveWifi != level) preferences.audioPlayBitrateNonMetered = level;
            NSInteger afterCell = preferences.audioPlayBitrate;
            NSInteger afterWifi = preferences.audioPlayBitrateNonMetered;
            BOOL ok = (cellLowered || afterCell == level) && (wifiLowered || afterWifi == level);
            if (hasSaved) {
                nextSavedCell = cellLowered ? level : afterCell;
                nextSavedWifi = wifiLowered ? level : afterWifi;
                updateSaved = YES;
            }
            kept = ok ? level : -1;
        } else if (pick == Cellular) {
            if (cellLowered) {
                nextSavedCell = level;
                updateSaved = YES;
            } else {
                preferences.audioPlayBitrate = level;
                kept = preferences.audioPlayBitrate;
                if (hasSaved) {
                    nextSavedCell = kept;
                    updateSaved = YES;
                }
            }
        } else {
            if (wifiLowered) {
                nextSavedWifi = level;
                updateSaved = YES;
            } else {
                preferences.audioPlayBitrateNonMetered = level;
                kept = preferences.audioPlayBitrateNonMetered;
                if (hasSaved) {
                    nextSavedWifi = kept;
                    updateSaved = YES;
                }
            }
        }
        sg_writing = wasWriting;
        if (updateSaved) [defaults setObject:@[@(nextSavedCell), @(nextSavedWifi)] forKey:SGKeyLosslessSavedQuality];
        if (kept < 0) return -1;
    }
    if (level && kept == level) disableDowngrade(preferences);
    return kept;
}

void SGExternalStreamQualityChanged(NSInteger level, BOOL cellular) {
    NSTimeInterval now = NSProcessInfo.processInfo.systemUptime;
    Pick pick = cellular ? Cellular : Wifi;
    NSInteger chosen = picked(pick);
    if (chosen && chosen != level && (sg_pickState[pick] != PickSettling || now - sg_pickedAt[pick] >= kPickSettles))
        forget(pick);
    NSInteger global = picked(Both);
    if (global && global != level && (sg_pickState[Both] != PickSettling || now - sg_pickedAt[Both] >= kPickSettles))
        forget(Both);
}

BOOL SGHoldStreamQuality(void) {
    NSInteger global = SGPickedStreamQuality();
    if (global) return applyLevel(Both, global, YES) == global;
    NSInteger cell = picked(Cellular), wifi = picked(Wifi);
    BOOL cellHeld = !cell || applyLevel(Cellular, cell, YES) == cell;
    BOOL wifiHeld = !wifi || applyLevel(Wifi, wifi, YES) == wifi;
    return (cell || wifi) && cellHeld && wifiHeld;
}

static void remember(Pick pick, NSInteger level) {
    [NSUserDefaults.standardUserDefaults setInteger:level forKey:pickKeys[pick]];
    sg_pickState[pick] = PickSettling;
    NSTimeInterval pickedAt = sg_pickedAt[pick] = NSProcessInfo.processInfo.systemUptime;
    for (NSNumber *wait in @[@0.3, @1, @2.5, @5]) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(wait.doubleValue * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            if (sg_pickState[pick] == PickSettling && sg_pickedAt[pick] == pickedAt && picked(pick) == level)
                applyLevel(pick, level, YES);
        });
    }
}

void SGPickStreamQuality(NSInteger level) {
    SGForgetStreamQualityPick();
    if (!SGValidPickedQuality(@(level))) return;
    remember(Both, level);
    SGHoldStreamQuality();
}

NSInteger SGPickConnectionQuality(NSInteger level, BOOL cellular) {
    if (level && !SGValidPickedQuality(@(level))) return -1;
    Pick pick = cellular ? Cellular : Wifi;
    NSInteger kept = applyLevel(pick, level, NO);
    if (kept == level) {
        forget(Both);
        if (level) remember(pick, level);
        else forget(pick);
    }
    return kept;
}

void SGLosslessLowerQuality(BOOL lower) {
    sg_lower = lower;
    sg_pending = SGSpotifyPreferences() == nil;
    if (sg_pending) return;
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    NSArray<NSNumber *> *saved = [defaults arrayForKey:SGKeyLosslessSavedQuality];
    if (!lower && !saved) return;
    NSInteger metered, nonMetered;
    if (!SGStreamQuality(&metered, &nonMetered)) return;
    if (lower && !saved) {
        [defaults setObject:@[@(metered), @(nonMetered)] forKey:SGKeyLosslessSavedQuality];
        SGSetStreamQuality(kLowest, kLowest);
        SGLog(@"lossless: Spotify's quality lowered for the next track (was %ld, %ld)", (long)metered, (long)nonMetered);
    } else if (!lower && saved.count == 2) {
        NSInteger cell = metered == kLowest ? saved[0].integerValue : metered;
        NSInteger wifi = nonMetered == kLowest ? saved[1].integerValue : nonMetered;
        if ((cell != metered || wifi != nonMetered) && !SGSetStreamQuality(cell, wifi)) return;
        [defaults removeObjectForKey:SGKeyLosslessSavedQuality];
        SGLog(@"lossless: Spotify's quality back to %ld, %ld", (long)cell, (long)wifi);
    }
}

void SGLosslessPreferencesReady(void) {
    if (sg_pending) SGLosslessLowerQuality(sg_lower);
}

// A caller may discover readiness on main before the preferences owner's asynchronous check.
%group LosslessPreferencesReady
%hook _TtC31Preferences_CorePreferencesImpl28SPTPreferencesImplementation
- (NSInteger)playbackSpeed {
    NSInteger speed = %orig;
    if (speed > 0 && NSThread.isMainThread && sg_pending) {
        dispatch_async(dispatch_get_main_queue(), ^{ SGLosslessPreferencesReady(); });
    }
    return speed;
}
%end
%end

%ctor {
    if (!SGHidden(SGKeyLossless)) return;
    Class cls = NSClassFromString(@"_TtC31Preferences_CorePreferencesImpl28SPTPreferencesImplementation");
    if (SGWGMethodMatches(class_getInstanceMethod(cls, @selector(playbackSpeed)), @encode(NSInteger), @[])) {
        %init(LosslessPreferencesReady);
    }
}

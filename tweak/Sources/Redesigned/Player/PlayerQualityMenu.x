// The menu of the streaming quality badge (AudioQuality.x): the levels Spotify's own page has for the connection in use,
// and that page. A level is stored through Spotify's preferences object, as the page does; Spotify takes it up with the
// next song it streams. For a higher level, the song playing is loaded again where it is (PlayerReplay.h).
#import <Network/Network.h>
#import <objc/runtime.h>
#import "Core/SGCore.h"
#import "Settings/SGPageStyle.h"
#import "Shared/AutoMix/AutoMix.h"
#import "Shared/Lossless/LosslessQuality.h"
#import "Shared/Navigation/Links.h"
#import "Shared/Player/AudioQuality.h"
#import "Shared/Player/PlayerState.h"
#import "Shared/SpotifyPrefs/SpotifyPrefs.h"
#import "Player.h"
#import "PlayerQuality.h"
#import "PlayerReplay.h"

@interface SPTDataSaverController : NSObject
- (BOOL)dataSaverIsActive;
@end

// Data Saver lowers the cellular quality and puts back what it found, so the page offers none meanwhile.
static __weak SPTDataSaverController *sg_dataSaver;

static NSInteger sg_next = -1;   // the setting to come, -1 for none
static BOOL sg_nextCellular;     // the connection it is for
static BOOL sg_again;            // the song playing is to be loaded again for it
static BOOL sg_replays;          // it is being loaded again
static NSString *sg_from;        // the playback that was loaded again
static BOOL sg_during;           // the pick came before what that brings, and is for it
static SGRQualityConnection sg_connection;
static NSString *sg_pickedIn;    // the playback it was picked in

static id qualityValue(NSString *key) {
    id state = SGPlayerState();
    id quality = [state respondsToSelector:NSSelectorFromString(@"playbackQuality")] ? [state valueForKey:@"playbackQuality"] : nil;
    return [quality respondsToSelector:NSSelectorFromString(key)] ? [quality valueForKey:key] : nil;
}

static NSString *currentPlayback(void) {
    id state = SGPlayerState();
    id value = [state respondsToSelector:NSSelectorFromString(@"playbackId")] ? [state valueForKey:@"playbackId"] : nil;
    return [value isKindOfClass:NSString.class] ? value : nil;
}

static void setNext(NSInteger setting) {
    sg_next = SGRQualitySettingName(setting) ? setting : -1;
    if (sg_next < 0) sg_again = sg_during = NO;
}

NSString *SGRQualityNextText(void) {
    if (sg_next < 0) return nil;
    NSString *name = SGRQualitySettingName(sg_next);
    return name ? [NSString stringWithFormat:SGL(@"player.audio_quality.menu.next", @"Next: %@"), name] : nil;
}

void SGRQualityPicked(NSInteger setting, BOOL cellular) {
    sg_again = NO;
    sg_nextCellular = cellular;
    sg_pickedIn = currentPlayback();
    sg_during = sg_from && [sg_from isEqualToString:sg_pickedIn];
    setNext(setting);
    SGLog(@"redesign player: this song plays at level %@, from %@", qualityValue(@"bitrateLevel"), qualityValue(@"fileOrigin"));
    SGAudioQualityRefresh();
}

void SGRQualityStored(NSInteger setting, BOOL cellular) {
    if (sg_next < 0 || cellular != sg_nextCellular || setting == sg_next) return;
    setNext(setting);
    SGAudioQualityRefresh();
}

void SGRQualityForgetPick(void) {
    setNext(-1);
    SGAudioQualityRefresh();
}

// Once the song plays: a paused one would start by it.
static void loadAgain(void) {
    SPTPlayerState *state = SGPlayerState();
    if (!sg_again || sg_during || sg_replays || !state.isPlaying || state.isPaused ||
        !SGRQualityUsesConnection(sg_connection, sg_nextCellular)) return;
    sg_again = NO;
    SGAudioTier tier = SGAudioQualityCurrentTier();
    if (tier == SGAudioTierNone || ![currentPlayback() isEqualToString:sg_pickedIn]) return;
    NSInteger now = tier == SGAudioTierLossless24 ? 5 : (NSInteger)tier;
    if (sg_next <= now) return;
    NSString *blocked = SGRReplayBlocked();
    if (blocked) {
        SGLog(@"redesign player: the quality picked waits for the next song: %@", blocked);
        return;
    }
    sg_replays = YES;
    sg_from = sg_pickedIn;
    SGRReplay(^(NSString *why) {
        sg_replays = NO;
        if (why && sg_next > 0 && SGPlayerState().isPaused) sg_again = YES;
        if (why) {
            sg_from = nil;
            sg_during = NO;
        }
        if (why) SGLog(@"redesign player: the quality picked waits for the next song: %@", why);
        else SGLog(@"redesign player: the song is loaded again");
        loadAgain();   // picked meanwhile
    });
}

void SGRQualityTakenUp(NSInteger setting) {
    if (setting != sg_next) return;   // another was picked since
    sg_again = setting > 0;
    loadAgain();
}

// The level of a song is known a moment after it starts.
static void dropNext(void) {
    NSString *now = sg_next >= 0 ? currentPlayback() : nil;
    SGAudioTier tier = SGAudioQualityCurrentTier();
    if (!now || [now isEqualToString:sg_pickedIn] || tier == SGAudioTierNone) return;
    if (sg_during) {
        sg_during = NO;
        sg_pickedIn = now;
        NSInteger playing = tier == SGAudioTierLossless24 ? 5 : (NSInteger)tier;
        if (playing == sg_next) {
            setNext(-1);
            SGAudioQualityRefresh();
        }
        return;
    }
    SGLog(@"redesign player: after a pick of %ld it plays at %.1f s, at level %@, wanted %@, from %@",
          (long)sg_next, SGPlayerState().position, qualityValue(@"bitrateLevel"), qualityValue(@"targetBitrateLevel"), qualityValue(@"fileOrigin"));
    setNext(-1);
    SGAudioQualityRefresh();
}

// Answers on SGSpotifyPreferencesQueue. The first path a monitor reports is the one there is.
static void askConnection(void (^answer)(BOOL cellular, BOOL online)) {
    nw_path_monitor_t monitor = nw_path_monitor_create();
    nw_path_monitor_set_queue(monitor, SGSpotifyPreferencesQueue());
    __block BOOL answered = NO;
    nw_path_monitor_set_update_handler(monitor, ^(nw_path_t path) {
        if (answered) return;
        answered = YES;
        nw_path_monitor_cancel(monitor);
        answer(nw_path_uses_interface_type(path, nw_interface_type_cellular), nw_path_get_status(path) == nw_path_status_satisfied);
    });
    nw_path_monitor_start(monitor);
}

static NSInteger sg_cellularLevel, sg_wifiLevel;
static BOOL sg_reading;

static void setLevels(NSInteger cellular, NSInteger wifi) {
    if (cellular == sg_cellularLevel && wifi == sg_wifiLevel) return;
    sg_cellularLevel = cellular;
    sg_wifiLevel = wifi;
    SGAudioQualityRefresh();
}

static NSInteger unmaskedLevel(NSInteger level, BOOL cellular, NSArray<NSNumber *> *saved) {
    return level == 1 && saved.count == 2 ? saved[cellular ? 0 : 1].integerValue : level;
}

static void readLevels(void) {
    if (sg_reading) return;
    sg_reading = YES;
    dispatch_async(SGSpotifyPreferencesQueue(), ^{
        SPTPreferences *preferences = SGSpotifyPreferences();
        BOOL known = [preferences respondsToSelector:@selector(audioPlayBitrate)] &&
                     [preferences respondsToSelector:@selector(audioPlayBitrateNonMetered)];
        NSInteger cellular = known ? preferences.audioPlayBitrate : 0;
        NSInteger wifi = known ? preferences.audioPlayBitrateNonMetered : 0;
        dispatch_async(dispatch_get_main_queue(), ^{
            sg_reading = NO;
            if (!known) return;
            NSArray *saved = [NSUserDefaults.standardUserDefaults arrayForKey:SGKeyLosslessSavedQuality];
            setLevels(unmaskedLevel(cellular, YES, saved), unmaskedLevel(wifi, NO, saved));
        });
    });
}

static void followConnection(void) {
    static nw_path_monitor_t monitor;
    monitor = nw_path_monitor_create();
    nw_path_monitor_set_queue(monitor, dispatch_get_main_queue());
    nw_path_monitor_set_update_handler(monitor, ^(nw_path_t path) {
        sg_connection = (SGRQualityConnection){YES, nw_path_get_status(path) == nw_path_status_satisfied,
            nw_path_uses_interface_type(path, nw_interface_type_cellular)};
        if (sg_next >= 0 && !SGRQualityUsesConnection(sg_connection, sg_nextCellular)) SGRQualityForgetPick();
        else SGAudioQualityRefresh();
    });
    nw_path_monitor_start(monitor);
}

static void showConfirmation(NSInteger kept, BOOL cellular, BOOL changed) {
    NSString *name = SGRQualitySettingName(kept);
    if (!name) return;
    NSString *format;
    if (changed) {
        format = cellular ? SGL(@"player.audio_quality.toast.changed.cellular", @"Cellular streaming quality in Spotify's settings is now %@.")
                          : SGL(@"player.audio_quality.toast.changed.wifi", @"Wi-Fi streaming quality in Spotify's settings is now %@.");
    } else {
        format = cellular ? SGL(@"player.audio_quality.toast.kept.cellular", @"Cellular streaming stays at %@.")
                          : SGL(@"player.audio_quality.toast.kept.wifi", @"Wi-Fi streaming stays at %@.");
    }
    SGShowToast(changed ? name : SGL(@"player.audio_quality.toast.kept.title", @"Spotify kept its quality"),
                [NSString stringWithFormat:format, name]);
}

static void store(NSInteger setting, NSInteger stored, BOOL cellular) {
    NSInteger kept = SGPickConnectionQuality(setting, cellular);
    if (kept < 0) return;
    SGAudioQualityNotePicked();
    setLevels(cellular ? kept : sg_cellularLevel, cellular ? sg_wifiLevel : kept);
    showConfirmation(kept, cellular, kept == setting);
    if (kept != setting || setting == stored || !SGRQualityUsesConnection(sg_connection, cellular)) return;
    SGRQualityPicked(setting, cellular);
    if (!SGStreamQualityLowered()) SGRQualityTakenUp(setting);
}

static UIMenu *section(NSString *title, NSArray<UIMenuElement *> *rows) {
    return [UIMenu menuWithTitle:title ?: @"" image:nil identifier:nil options:UIMenuOptionsDisplayInline children:rows];
}

static UIMenu *levels(NSInteger stored, BOOL cellular, BOOL online) {
    NSMutableArray<UIAction *> *rows = [NSMutableArray array];
    for (NSNumber *choice in SGRQualityChoices(SGAccountAttribute(@"audio-quality"), stored)) {
        NSInteger setting = choice.integerValue;
        NSString *label = SGRQualitySettingName(setting);
        if (!label) continue;
        UIAction *row = [UIAction actionWithTitle:label image:nil identifier:nil handler:^(__unused UIAction *action) {
            store(setting, stored, cellular);
        }];
        if (setting >= 1 && setting <= 4) row.subtitle = SGAudioTierBitrateText(SGAudioTierForBitrateLevel(setting));
        if (setting == stored) row.state = UIMenuElementStateOn;
        [rows addObject:row];
    }
    NSString *title = cellular ? SGL(@"player.audio_quality.menu.cellular", @"Streaming quality on cellular")
                               : SGL(@"player.audio_quality.menu.wifi", @"Streaming quality on Wi-Fi");
    NSString *when = online && !SGRReplayBlocked()
        ? SGL(@"player.audio_quality.menu.higher_now", @"Higher starts right away, lower with the next song. Downloaded songs stay as they are.")
        : SGL(@"player.audio_quality.menu.next_only", @"Applies from the next song, unless it is downloaded or saved in a higher quality");
    return section([NSString stringWithFormat:@"%@\n%@", title, when], rows);
}

// Spotify's own page, under why there are no levels over it.
static UIMenu *page(NSString *why) {
    UIAction *open = [UIAction actionWithTitle:SGL(@"player.audio_quality.menu.settings", @"Quality Settings")
                                         image:[UIImage systemImageNamed:@"gearshape"] identifier:nil
                                       handler:^(__unused UIAction *action) {
        SGOpenSpotifyURI([NSURL URLWithString:@"spotify:settings:quality"]);
    }];
    return section(why, @[open]);
}

void SGRQualityOffer(void (^answer)(NSArray<UIMenuElement *> *)) {
    if (SGRPlayerPlaysElsewhere()) {
        answer(@[page(SGL(@"player.audio_quality.menu.other_device", @"Playing on another device"))]);
        return;
    }
    SPTDataSaverController *dataSaver = sg_dataSaver;
    BOOL saving = [dataSaver respondsToSelector:@selector(dataSaverIsActive)] && [dataSaver dataSaverIsActive];
    askConnection(^(BOOL cellular, BOOL online) {
        BOOL held = cellular && saving;
        SPTPreferences *preferences = held ? nil : SGSpotifyPreferences();
        SEL getter = cellular ? @selector(audioPlayBitrate) : @selector(audioPlayBitrateNonMetered);
        if (preferences && ![preferences respondsToSelector:getter]) preferences = nil;
        NSInteger stored = preferences ? (cellular ? preferences.audioPlayBitrate : preferences.audioPlayBitrateNonMetered) : 0;
        dispatch_async(dispatch_get_main_queue(), ^{
            NSArray *saved = [NSUserDefaults.standardUserDefaults arrayForKey:SGKeyLosslessSavedQuality];
            if (preferences) answer(@[levels(unmaskedLevel(stored, cellular, saved), cellular, online), page(nil)]);
            else answer(@[page(held ? SGL(@"player.audio_quality.menu.data_saver", @"Data Saver is on") : nil)]);
        });
    });
}

UIMenu *SGRQualityMenu(void) {
    // Read each time it opens: Spotify's page, Data Saver and the connection change it too.
    return [UIMenu menuWithChildren:@[[UIDeferredMenuElement elementWithUncachedProvider:^(void (^done)(NSArray<UIMenuElement *> *)) {
        SGRQualityOffer(^(NSArray<UIMenuElement *> *rows) {
            SGLog(@"redesign player: the quality menu has its rows");
            done(rows);
        });
    }]]];
}

@interface SGRQualityMenuWatcher : NSObject <SGPlayerStateObserver>
@end

@implementation SGRQualityMenuWatcher
- (void)playerStateDidChange:(SPTPlayerState *)state {}
- (void)playerStateDidReport:(SPTPlayerState *)state {
    dropNext();
    loadAgain();
    static NSTimeInterval lastRead;
    static const NSTimeInterval kReadInterval = 2;
    NSTimeInterval now = NSProcessInfo.processInfo.systemUptime;
    if (lastRead && now - lastRead < kReadInterval) return;
    lastRead = now;
    readLevels();
}
@end

%group SGRQualityDataSaverHook
%hook SPTDataSaverController
- (id)initWithPreferences:(id)preferences localSettings:(id)settings automaticDataSaverController:(id)automatic localOverrideEnabled:(BOOL)local dynamicDataSaverStreamQualityEnabled:(BOOL)dynamic {
    id made = %orig;
    sg_dataSaver = made;
    return made;
}
%end
%end

static void storedExternally(NSInteger setting, BOOL cellular) {
    if (SGStreamQualityWriting()) return;
    dispatch_async(dispatch_get_main_queue(), ^{
        SGExternalStreamQualityChanged(setting, cellular);
        NSArray *saved = [NSUserDefaults.standardUserDefaults arrayForKey:SGKeyLosslessSavedQuality];
        SGRQualityStored(unmaskedLevel(setting, cellular, saved), cellular);
        readLevels();
    });
}

%group SGRQualityPrefsHook
%hook _TtC31Preferences_CorePreferencesImpl28SPTPreferencesImplementation
- (void)setAudioPlayBitrate:(NSInteger)level {
    %orig;
    storedExternally(level, YES);
}
- (void)setAudioPlayBitrateNonMetered:(NSInteger)level {
    %orig;
    storedExternally(level, NO);
}
%end
%end

static SGRQualityMenuWatcher *sg_menuWatcher;

%ctor {
    if (!SGRedesignedUI()) return;
    Class dataSaver = NSClassFromString(@"SPTDataSaverController");
    SEL dataSaverInit = @selector(initWithPreferences:localSettings:automaticDataSaverController:localOverrideEnabled:dynamicDataSaverStreamQualityEnabled:);
    if (dataSaver && class_getInstanceMethod(dataSaver, dataSaverInit)) {
        %init(SGRQualityDataSaverHook);
    }
    Class prefs = NSClassFromString(@"_TtC31Preferences_CorePreferencesImpl28SPTPreferencesImplementation");
    if (prefs && class_getInstanceMethod(prefs, @selector(setAudioPlayBitrate:))
        && class_getInstanceMethod(prefs, @selector(setAudioPlayBitrateNonMetered:))) {
        %init(SGRQualityPrefsHook);
    }
    sg_menuWatcher = [SGRQualityMenuWatcher new];
    SGAddPlayerStateObserver(sg_menuWatcher);
    followConnection();
}

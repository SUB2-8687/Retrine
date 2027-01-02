#import "DiscoverPreview.h"
#import "DiscoverPage.h"
#import <AVFoundation/AVFoundation.h>
#import "Redesigned/Radio/RadioPlayer.h"
#import "Shared/Player/PlaybackActivity.h"
#import "Shared/Player/SGPlace.h"
#import "Shared/Navigation/Links.h"

// Replaying a saved context cannot restore hand-queued tracks, shuffle order or Connect ownership.
// Only an explicit full-song handoff may issue a Spotify command. Samples own only their AVPlayerItem.
@interface SGRDiscoverPlayer () <SGPlayerStateObserver>
@end

@implementation SGRDiscoverPlayer {
    SGRDiscoverPlayback _playback;
    AVPlayer *_clip;
    id _end, _failed, _interruption;
    BOOL _inactive, _interrupted;
}

- (instancetype)init {
    if (!(self = [super init])) return nil;
    SGAddPlayerStateObserver(self);
    NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
    for (NSString *name in @[UIApplicationWillResignActiveNotification, UIApplicationDidEnterBackgroundNotification])
        [center addObserver:self selector:@selector(activity:) name:name object:nil];
    [center addObserver:self selector:@selector(activity:) name:UIApplicationDidBecomeActiveNotification object:nil];
    [center addObserver:self selector:@selector(otherPlayer:) name:SGRRadioDidChange object:nil];
    __weak SGRDiscoverPlayer *weakSelf = self;
    _interruption = [center addObserverForName:AVAudioSessionInterruptionNotification object:nil queue:NSOperationQueue.mainQueue
        usingBlock:^(NSNotification *note) {
            SGRDiscoverPlayer *player = weakSelf;
            if (!player) return;
            player->_interrupted = [note.userInfo[AVAudioSessionInterruptionTypeKey] unsignedIntegerValue] == AVAudioSessionInterruptionTypeBegan;
            if (player->_interrupted) [player suspend];
        }];
    return self;
}

- (void)dealloc {
    [self leave];
    [NSNotificationCenter.defaultCenter removeObserver:self];
    [NSNotificationCenter.defaultCenter removeObserver:_interruption];
}

- (void)stopClip {
    if (!_clip) return;
    NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
    [center removeObserver:_end];
    [center removeObserver:_failed];
    _end = _failed = nil;
    [_clip pause];
    [_clip replaceCurrentItemWithPlayerItem:nil];
    _clip = nil;
}

- (void)leave {
    [self stopClip];
    _song = nil;
    _playback = SGRDiscoverIdle;
}

- (void)activity:(NSNotification *)note {
    _inactive = ![note.name isEqual:UIApplicationDidBecomeActiveNotification];
    if (_inactive) [self suspend];
}

- (void)suspend {
    if (!_clip) return;
    [self stopClip];
    _playback = SGRDiscoverPaused;
}

- (void)playerStateDidChange:(SPTPlayerState *)state {
    if (_clip && SGSpotifyActive(state)) {
        [self stopClip];
        _playback = SGRDiscoverBusy;
    }
}

- (void)otherPlayer:(NSNotification *)note {
    if (_clip && SGRRadioPlayer.shared.active) {
        [self stopClip];
        _playback = SGRDiscoverBusy;
    }
}

- (SGRDiscoverPlayback)playback {
    if (_song && !_clip) {
        SPTPlayerState *state = SGPlayerState();
        if ([SGURIString(state.track.URI) isEqual:_song.uri]) return SGRDiscoverWhole;
        if (SGSpotifyActive(state) || SGRRadioPlayer.shared.active) return SGRDiscoverBusy;
        if (_playback == SGRDiscoverBusy) return _song.preview ? SGRDiscoverPaused : SGRDiscoverUnavailable;
    }
    if (_clip && _clip.currentItem.status == AVPlayerItemStatusFailed) {
        [self stopClip];
        _playback = SGRDiscoverUnavailable;
    }
    if (_playback == SGRDiscoverLoading && _clip.timeControlStatus == AVPlayerTimeControlStatusPlaying)
        _playback = SGRDiscoverPlaying;
    return _playback;
}

- (double)progress {
    if (!_clip) return 0;
    double duration = CMTimeGetSeconds(_clip.currentItem.duration), position = CMTimeGetSeconds(_clip.currentTime);
    return duration > 0 && isfinite(position) ? position / duration : 0;
}

- (void)play:(SGRDiscoverSong *)song {
    [self leave];
    if (!song) return;
    _song = song;
    if (_inactive || _interrupted) { _playback = SGRDiscoverPaused; return; }
    if (!song.preview) { _playback = SGRDiscoverUnavailable; return; }
    if (SGSpotifyBusy() || SGRRadioPlayer.shared.active) { _playback = SGRDiscoverBusy; return; }
    _clip = [AVPlayer playerWithURL:song.preview];
    _clip.allowsExternalPlayback = NO;
    _playback = SGRDiscoverLoading;
    NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
    __weak SGRDiscoverPlayer *weakSelf = self;
    void (^ended)(NSNotification *) = ^(NSNotification *note) {
        SGRDiscoverPlayer *player = weakSelf;
        if (!player || player->_clip.currentItem != note.object) return;
        [player stopClip];
        if ([note.name isEqual:AVPlayerItemFailedToPlayToEndTimeNotification]) {
            player->_playback = SGRDiscoverUnavailable;
        } else {
            player->_playback = SGRDiscoverPaused;
            if (player.finished) player.finished();
        }
    };
    _end = [center addObserverForName:AVPlayerItemDidPlayToEndTimeNotification object:_clip.currentItem
                               queue:NSOperationQueue.mainQueue usingBlock:ended];
    _failed = [center addObserverForName:AVPlayerItemFailedToPlayToEndTimeNotification object:_clip.currentItem
                                  queue:NSOperationQueue.mainQueue usingBlock:ended];
    [_clip play];
}

- (void)toggle {
    if (!_song || self.playback == SGRDiscoverWhole) return;
    if (!_clip) { [self play:_song]; return; }
    if (_playback == SGRDiscoverPaused) {
        if (SGSpotifyBusy() || SGRRadioPlayer.shared.active) {
            [self stopClip];
            _playback = SGRDiscoverBusy;
            return;
        }
        _playback = SGRDiscoverLoading;
        [_clip play];
    } else {
        [_clip pause];
        _playback = SGRDiscoverPaused;
    }
}

- (void)playWhole:(SGRDiscoverSong *)song {
    if (!song || _inactive || _interrupted) return;
    [self leave];
    _song = song;
    _playback = song.preview ? SGRDiscoverPaused : SGRDiscoverUnavailable;
    if (!SGPlaySong(song.uri)) {
        _playback = SGRDiscoverUnavailable;
        if (SGRDiscoverLeaveForLink()) SGOpenSpotifyURI([NSURL URLWithString:song.uri]);
    }
}
@end

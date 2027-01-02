#import "DiscoverLine.h"
#import "Shared/Lyrics/Lyrics.h"
#import "Redesigned/Kit/SGRTokens.h"

@implementation SGRDiscoverLine {
    NSString *_track;
    id _reader;
    NSArray<SGKaraokeLine *> *_lines;
    SGKaraokeLine *_line;
}

- (void)followTrack:(NSString *)uri {
    NSString *track = [uri componentsSeparatedByString:@":"].lastObject;
    if ([_track isEqual:track] || (!_track && !track)) return;
    [NSNotificationCenter.defaultCenter removeObserver:self name:SGKaraokeLinesKeptNotification object:nil];
    _track = track;
    _line = nil;
    self.text = nil;
    _lines = track ? SGKaraokeLinesForTrack(track) : nil;
    _reader = track ? SGKaraokeAcquireReader() : nil;
    if (!track) return;
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(updated:) name:SGKaraokeLinesKeptNotification object:nil];
    if (!_lines.count) SGKaraokeRequestLyrics(track);
}

- (void)updated:(NSNotification *)note {
    if ([_track isEqual:note.object]) _lines = SGKaraokeLinesForTrack(_track);
}

- (void)showTime:(double)seconds {
    if (!_lines.count) return;
    const NSInteger tailMs = 700;
    NSInteger ms = lround(seconds * 1000) - SGKaraokeDelayMs();
    NSInteger at = SGKaraokeLeadLine(_lines, ms);
    SGKaraokeLine *line = at >= 0 && at < (NSInteger)_lines.count ? _lines[at] : nil;
    if (line && (ms > SGKaraokeSungEnd(line) + tailMs || SGKaraokeIsBreak(SGKaraokeLineText(line)))) line = nil;
    if (_line == line) return;
    _line = line;
    NSString *text = line ? SGKaraokeLineText(line) : nil;
    if (SGRReduceMotion()) self.text = text;
    else [UIView transitionWithView:self duration:0.2 options:UIViewAnimationOptionTransitionCrossDissolve |
          UIViewAnimationOptionBeginFromCurrentState animations:^{ self.text = text; } completion:nil];
}
@end

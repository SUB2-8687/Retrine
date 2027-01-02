#import <Foundation/Foundation.h>
// Display-only wording for Spicy Lyrics' credits. The stored credit stays English: it is also the key that
// SGLyricsCreditRequired and SGLyricsCreditLinks look it up by.
#import "Core/SGLocalize.h"

static inline NSString *SGLyricsCreditDisplay(NSString *credit) {
    if (!credit) return nil;
    if ([credit isEqualToString:@"Apple Music via Spicy Lyrics"]) return SGL(@"settings.lyrics.credit.apple_music_spicy", @"Apple Music via Spicy Lyrics");
    if ([credit isEqualToString:@"Spotify via Spicy Lyrics"]) return SGL(@"settings.lyrics.credit.spotify_spicy", @"Spotify via Spicy Lyrics");
    if ([credit isEqualToString:@"Spicy Lyrics, source unknown"]) return SGL(@"settings.lyrics.credit.spicy_unknown", @"Spicy Lyrics, source unknown");
    NSString *synced = @"Spicy Lyrics, synced by ", *uploaded = @", uploaded by ";
    if (![credit hasPrefix:synced]) return credit;
    NSString *names = [credit substringFromIndex:synced.length];
    NSRange split = [names rangeOfString:uploaded];
    if (split.location == NSNotFound) {
        return [NSString stringWithFormat:SGL(@"settings.lyrics.credit.spicy_synced", @"Spicy Lyrics, synced by %@"), names];
    }
    return [NSString stringWithFormat:SGL(@"settings.lyrics.credit.spicy_synced_uploaded", @"Spicy Lyrics, synced by %@, uploaded by %@"),
            [names substringToIndex:split.location], [names substringFromIndex:NSMaxRange(split)]];
}

// The titles of a community sync's links, "Uploader: name" and "Maker: name".
static inline NSString *SGLyricsCreditLinkDisplay(NSString *title) {
    if ([title hasPrefix:@"Uploader: "]) {
        return [NSString stringWithFormat:SGL(@"settings.lyrics.credit.link_uploader", @"Uploader: %@"), [title substringFromIndex:10]];
    }
    if ([title hasPrefix:@"Maker: "]) {
        return [NSString stringWithFormat:SGL(@"settings.lyrics.credit.link_maker", @"Maker: %@"), [title substringFromIndex:7]];
    }
    return title;
}

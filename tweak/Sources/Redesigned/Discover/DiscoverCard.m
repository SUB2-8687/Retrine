#import "DiscoverCard.h"
#import "DiscoverLine.h"
#import "Core/SGLocalize.h"
#import "Redesigned/Kit/SGRCoverRead.h"
#import "Redesigned/Player/PlayerMix.h"
#import "Shared/ArtistProfile/SGArtistFollow.h"
#import "Shared/HeadGestures/HeadGestures.h"
#import "Shared/Player/SGPlace.h"

@implementation SGRDiscoverCard {
    CAGradientLayer *_shade;
    UIImageView *_cover;
    UILabel *_title, *_source, *_message;
    SGRDiscoverLine *_line;
    UIProgressView *_progress;
    UIButton *_artist, *_preview, *_whole, *_like, *_save, *_more;
    NSProgress *_request;
    BOOL _liked;
    SGRDiscoverPlayback _playback;
}

- (UILabel *)label:(CGFloat)size weight:(UIFontWeight)weight {
    UILabel *label = [UILabel new];
    label.textColor = UIColor.whiteColor;
    label.font = [UIFont systemFontOfSize:size weight:weight];
    label.adjustsFontSizeToFitWidth = YES;
    label.minimumScaleFactor = 0.75;
    [self.contentView addSubview:label];
    return label;
}

- (UIButton *)button:(NSString *)symbol label:(NSString *)label action:(SEL)selector {
    UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
    button.tintColor = UIColor.whiteColor;
    button.accessibilityLabel = label;
    [button setImage:[UIImage systemImageNamed:symbol withConfiguration:
        [UIImageSymbolConfiguration configurationWithPointSize:22 weight:UIImageSymbolWeightSemibold]] forState:UIControlStateNormal];
    if (selector) [button addTarget:self action:selector forControlEvents:UIControlEventTouchUpInside];
    [self.contentView addSubview:button];
    return button;
}

- (instancetype)initWithFrame:(CGRect)frame {
    if (!(self = [super initWithFrame:frame])) return nil;
    _shade = [CAGradientLayer layer];
    _shade.colors = @[(id)UIColor.clearColor.CGColor, (id)[UIColor.blackColor colorWithAlphaComponent:0.75].CGColor];
    [self.contentView.layer addSublayer:_shade];
    _cover = [UIImageView new];
    _cover.layer.cornerRadius = 18;
    _cover.layer.cornerCurve = kCACornerCurveContinuous;
    _cover.clipsToBounds = YES;
    _cover.contentMode = UIViewContentModeScaleAspectFill;
    _cover.userInteractionEnabled = YES;
    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(ask:)];
    UITapGestureRecognizer *doubleTap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(likeIfNeeded)];
    doubleTap.numberOfTapsRequired = 2;
    [tap requireGestureRecognizerToFail:doubleTap];
    [_cover addGestureRecognizer:tap];
    [_cover addGestureRecognizer:doubleTap];
    [self.contentView addSubview:_cover];
    _line = [SGRDiscoverLine new];
    _line.numberOfLines = 3;
    _line.textColor = UIColor.whiteColor;
    _line.font = [UIFont systemFontOfSize:24 weight:UIFontWeightBold];
    _line.adjustsFontSizeToFitWidth = YES;
    _line.minimumScaleFactor = 0.65;
    _line.textAlignment = NSTextAlignmentCenter;
    [self.contentView addSubview:_line];
    _message = [self label:14 weight:UIFontWeightMedium];
    _message.numberOfLines = 2;
    _message.textAlignment = NSTextAlignmentCenter;
    _source = [self label:13 weight:UIFontWeightSemibold];
    _source.alpha = 0.8;
    _title = [self label:23 weight:UIFontWeightBold];
    _title.accessibilityTraits = UIAccessibilityTraitHeader;
    _artist = [UIButton buttonWithType:UIButtonTypeSystem];
    _artist.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeading;
    _artist.tintColor = [UIColor.whiteColor colorWithAlphaComponent:0.85];
    _artist.titleLabel.lineBreakMode = NSLineBreakByTruncatingTail;
    [_artist addTarget:self action:@selector(ask:) forControlEvents:UIControlEventTouchUpInside];
    [self.contentView addSubview:_artist];
    _preview = [self button:@"play.fill" label:SGL(@"explore.action.play", @"Play") action:@selector(ask:)];
    _preview.backgroundColor = [UIColor.blackColor colorWithAlphaComponent:0.36];
    _preview.layer.cornerRadius = 28;
    _whole = [self button:@"play.fill" label:SGL(@"discover.whole", @"Play full song") action:@selector(ask:)];
    _whole.backgroundColor = UIColor.whiteColor;
    _whole.tintColor = UIColor.blackColor;
    _whole.layer.cornerRadius = 26;
    _like = [self button:@"heart" label:SGL(@"settings.headgestures.action.like", @"Like") action:@selector(like)];
    _save = [self button:@"plus" label:SGL(@"common.add", @"Add") action:@selector(ask:)];
    _more = [self button:@"ellipsis" label:SGL(@"menu.more", @"More") action:nil];
    _more.showsMenuAsPrimaryAction = YES;
    _progress = [UIProgressView new];
    _progress.progressTintColor = UIColor.whiteColor;
    _progress.trackTintColor = [UIColor.whiteColor colorWithAlphaComponent:0.25];
    [self.contentView addSubview:_progress];
    return self;
}

- (void)dealloc { [_request cancel]; }

- (void)prepareForReuse {
    [super prepareForReuse];
    [_request cancel];
    _request = nil;
    _song = nil;
    SGArtistFollowing(_like, nil, NULL, nil);
    self.asked = nil;
    _cover.image = nil;
    [self showPlayer:nil];
}

- (void)setSong:(SGRDiscoverSong *)song {
    _song = song;
    _source.text = song.source;
    _title.text = song.title;
    [_artist setTitle:song.by forState:UIControlStateNormal];
    self.contentView.backgroundColor = UIColor.darkGrayColor;
    __weak SGRDiscoverCard *weakSelf = self;
    _request = SGRLoadTrackCover(song.cover, ^(UIImage *image) {
        SGRDiscoverCard *card = weakSelf;
        if (card.song != song || !image) return;
        card->_cover.image = image;
        SGRCoverRead(image, ^(SGRCoverReading *reading) {
            if (weakSelf.song == song) weakSelf.contentView.backgroundColor = reading.pageColor;
        });
    });
    [self refreshLike];
    _more.menu = [UIMenu menuWithTitle:@"" children:@[[UIDeferredMenuElement elementWithUncachedProvider:^(void (^done)(NSArray *)) {
        done([weakSelf actionsForSong:song] ?: @[]);
    }]]];
}

- (NSArray *)actionsForSong:(SGRDiscoverSong *)song {
    __weak SGRDiscoverCard *weakSelf = self;
    BOOL runs = SGEnabled(SGRKeyDiscoverRuns);
    UIAction *automatic = [UIAction actionWithTitle:SGL(@"discover.auto", @"Auto-scroll")
        image:[UIImage systemImageNamed:@"arrow.down.to.line"] identifier:nil handler:^(UIAction *action) {
            if (weakSelf.song == song && weakSelf.window) SGSetEnabled(SGRKeyDiscoverRuns, !runs);
        }];
    automatic.state = runs ? UIMenuElementStateOn : UIMenuElementStateOff;
    UIAction *drop = [UIAction actionWithTitle:SGL(@"discover.drop", @"Not interested")
        image:[UIImage systemImageNamed:@"hand.thumbsdown"] identifier:nil handler:^(UIAction *action) {
            if (weakSelf.song == song && weakSelf.asked) weakSelf.asked(SGRDiscoverAskDrop);
        }];
    UIAction *exclude = [UIAction actionWithTitle:SGL(@"discover.exclude", @"Don't show this artist")
        image:[UIImage systemImageNamed:@"person.slash"] identifier:nil handler:^(UIAction *action) {
            if (weakSelf.song == song && weakSelf.asked) weakSelf.asked(SGRDiscoverAskExclude);
        }];
    drop.attributes = exclude.attributes = UIMenuElementAttributesDestructive;
    return @[automatic, drop, exclude];
}

- (void)refreshLike {
    __weak SGRDiscoverCard *weakSelf = self;
    BOOL liked = NO;
    SGArtistFollowing(_like, _song.uri, &liked, ^{ [weakSelf refreshLike]; });
    _liked = liked;
    _like.accessibilityTraits = UIAccessibilityTraitButton | (liked ? UIAccessibilityTraitSelected : 0);
    [_like setImage:[UIImage systemImageNamed:liked ? @"heart.fill" : @"heart"
        withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:22 weight:UIImageSymbolWeightSemibold]] forState:UIControlStateNormal];
}

- (void)like {
    if (!_song) return;
    if (_liked) SGRemoveLikedTracks(@[[NSURL URLWithString:_song.uri]], ^(BOOL removed) {});
    else SGLikeTrackURI(_song.uri);
}

- (void)likeIfNeeded {
    if (!_liked) [self like];
}

- (void)ask:(id)button {
    if (!self.asked) return;
    self.asked(button == _whole ? SGRDiscoverAskWhole : button == _save ? SGRDiscoverAskSave :
               button == _artist ? SGRDiscoverAskArtist : SGRDiscoverAskPause);
}

- (void)showPlayer:(SGRDiscoverPlayer *)player {
    SGRDiscoverPlayback state = player.playback;
    if (state != _playback) {
        _playback = state;
        BOOL playing = state == SGRDiscoverPlaying || state == SGRDiscoverLoading;
        _preview.hidden = state == SGRDiscoverWhole || state == SGRDiscoverUnavailable;
        _preview.accessibilityLabel = playing ? SGL(@"explore.action.pause", @"Pause") : SGL(@"explore.action.play", @"Play");
        [_preview setImage:[UIImage systemImageNamed:playing ? @"pause.fill" : @"play.fill"] forState:UIControlStateNormal];
        _message.text = state == SGRDiscoverBusy ? SGL(@"discover.busy", @"Pause playback, then tap the cover to preview.") :
            state == SGRDiscoverUnavailable ? SGL(@"discover.unavailable", @"Preview unavailable") : nil;
    }
    // Spotify's samples have their own clock without a song offset. Never show a guessed lyric.
    SPTPlayerState *whole = state == SGRDiscoverWhole ? SGPlayerState() : nil;
    BOOL matches = whole && [SGURIString(whole.track.URI) isEqual:_song.uri];
    [_line followTrack:matches ? _song.uri : nil];
    _whole.enabled = !matches;
    double seconds = matches ? SGReportedSeconds(whole) : 0;
    if (matches) [_line showTime:seconds];
    _progress.progress = matches && whole.duration > 0 ? seconds / whole.duration : player.progress;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGRect bounds = self.contentView.bounds;
    _shade.frame = bounds;
    CGFloat w = bounds.size.width, h = bounds.size.height, margin = 20;
    BOOL wide = w > h;
    BOOL rtl = self.effectiveUserInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionRightToLeft;
    CGFloat side = MAX(0, MIN(wide ? w * 0.4 : w - 2 * margin, wide ? h - 2 * margin : h - 218));
    CGFloat left = wide ? (rtl ? margin : side + 2 * margin) : margin;
    CGFloat right = wide && rtl ? w - side - 2 * margin : w - margin;
    CGFloat width = MAX(0, right - left);
    _cover.frame = CGRectMake(wide ? (rtl ? w - margin - side : margin) : (w - side) / 2,
                              wide ? (h - side) / 2 : margin, side, side);
    _preview.frame = CGRectMake(CGRectGetMidX(_cover.frame) - 28, CGRectGetMidY(_cover.frame) - 28, 56, 56);
    CGFloat info = h - 116;
    CGFloat words = wide ? 0 : CGRectGetMaxY(_cover.frame);
    _line.frame = _message.frame = CGRectMake(left, words, width, MAX(0, info - words - 48));
    CGFloat text = rtl ? left + 64 : left;
    _source.frame = CGRectMake(text, info, MAX(0, width - 64), 18);
    _title.frame = CGRectMake(text, info + 20, MAX(0, width - 64), 30);
    _artist.frame = CGRectMake(text, info + 47, MAX(0, width - 64), 44);
    _whole.frame = CGRectMake(rtl ? left : right - 52, info + 14, 52, 52);
    _progress.frame = CGRectMake(left, h - 18, width, 4);
    CGFloat x = (left + right) / 2;
    _like.frame = CGRectMake(x - 84, info - 48, 48, 44);
    _save.frame = CGRectMake(x - 24, info - 48, 48, 44);
    _more.frame = CGRectMake(x + 36, info - 48, 48, 44);
}
@end

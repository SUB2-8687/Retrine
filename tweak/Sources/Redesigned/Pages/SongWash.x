#import "SongWash.h"
#import <QuartzCore/QuartzCore.h>
#import "Core/SGCore.h"
#import "Redesigned/Kit/SGRKit.h"
#import "Shared/AppBackground/SGAppBackground.h"

static CGFloat strength;
static NSArray<UIColor *> *colors;
static NSString *coverIdentity;
static NSHashTable<SGRSongWash *> *washes;

CGFloat SGRSongColorStrength(void) {
    NSInteger value = SGInt(SGRKeySongColorStrength, 0);
    return MAX(0, MIN(100, value)) / 100.0;
}

static id light(NSUInteger index, CGFloat share) {
    CGFloat r = 0, g = 0, b = 0;
    [colors[index] getRed:&r green:&g blue:&b alpha:NULL];
    CGFloat top = MAX(r, MAX(g, b));
    const CGFloat leastBright = 0.62, maxLuminance = 0.16;
    if (top > 0.02 && top < leastBright) {
        CGFloat lift = MIN(2.4, leastBright / top);
        r *= lift;
        g *= lift;
        b *= lift;
    }
    CGFloat shown = 0.2126 * pow(r, 2.2) + 0.7152 * pow(g, 2.2) + 0.0722 * pow(b, 2.2);
    share *= strength;
    if (shown > 0) share = MIN(share, pow(maxLuminance / shown, 1 / 2.2));
    return (id)[SGRNonTokenRGB(r, g, b) colorWithAlphaComponent:share].CGColor;
}

@implementation SGRSongWash

+ (Class)layerClass { return CAGradientLayer.class; }

+ (instancetype)washIn:(UIView *)host {
    SGRSongWash *wash = [[self alloc] initWithFrame:host.bounds];
    [host addSubview:wash];
    return wash;
}

- (instancetype)initWithFrame:(CGRect)frame {
    if (!(self = [super initWithFrame:frame])) return nil;
    self.userInteractionEnabled = NO;
    self.accessibilityElementsHidden = YES;
    self.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.opaque = NO;
    if (!washes) washes = [NSHashTable weakObjectsHashTable];
    [washes addObject:self];
    [self recolor:NO];
    return self;
}

- (void)setFoot:(BOOL)foot {
    if (_foot == foot) return;
    _foot = foot;
    [self recolor:NO];
}

- (void)recolor:(BOOL)animated {
    CAGradientLayer *layer = (CAGradientLayer *)self.layer;
    self.hidden = !strength || colors.count < 5;
    if (self.hidden) {
        [layer removeAnimationForKey:@"colors"];
        layer.colors = nil;
        return;
    }
    NSArray *next = _foot ? @[light(4, 0), light(4, 0.23), light(3, 0.43), light(2, 0.60)]
                          : @[light(0, 0.89), light(1, 0.66), light(4, 0.34), light(4, 0)];
    if (animated && layer.superlayer && !SGRReduceMotion()) {
        CABasicAnimation *move = [CABasicAnimation animationWithKeyPath:@"colors"];
        id clear = (id)UIColor.clearColor.CGColor;
        move.fromValue = layer.presentationLayer.colors ?: layer.colors ?: @[clear, clear, clear, clear];
        move.toValue = next;
        move.duration = 0.8;
        move.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut];
        [layer addAnimation:move forKey:@"colors"];
    }
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    layer.locations = _foot ? @[@0, @0.35, @0.7, @1] : @[@0, @0.3, @0.64, @1];
    layer.startPoint = _foot ? CGPointMake(0.5, 0.4) : CGPointMake(0.3, 0);
    layer.endPoint = _foot ? CGPointMake(0.5, 1) : CGPointMake(0.7, 1);
    layer.colors = next;
    [CATransaction commit];
}

@end

static void recolorAll(void) {
    for (SGRSongWash *wash in washes.allObjects) [wash recolor:YES];
}

static void readCover(void) {
    if (!strength) return;
    NSString *identity = nil;
    UIImage *cover = SGRCurrentTrackArtwork(&identity);
    if (!cover) {
        coverIdentity = nil;
        if (colors) {
            colors = nil;
            recolorAll();
        }
        return;
    }
    if ([identity isEqual:coverIdentity]) return;
    coverIdentity = [identity copy];
    [SGRPalette paletteForImage:cover request:(SGRPaletteRequest){.flow = YES} completion:^(SGRPalette *palette) {
        if (!strength || ![identity isEqual:coverIdentity]) return;
        colors = palette.flowColors;
        recolorAll();
    }];
}

@interface SGRSongWashWatcher : NSObject <SGPlayerStateObserver>
@end
@implementation SGRSongWashWatcher
- (void)playerStateDidChange:(SPTPlayerState *)state { readCover(); }
- (void)artworkChanged:(NSNotification *)note { readCover(); }
@end

void SGRSongColorChanged(void) {
    CGFloat next = SGRedesignedUI() && !SGRIncreaseContrast() ? SGRSongColorStrength() : 0;
    if (strength == next) return;
    static SGRSongWashWatcher *watcher;
    strength = next;
    if (!strength) {
        [NSNotificationCenter.defaultCenter removeObserver:watcher];
        watcher = nil;
        coverIdentity = nil;
        colors = nil;
        SGBackgroundMakeBacking = nil;
        SGBackgroundBackingDidChange();
    } else if (!watcher) {
        watcher = [SGRSongWashWatcher new];
        SGAddPlayerStateObserver(watcher);
        [NSNotificationCenter.defaultCenter addObserver:watcher selector:@selector(artworkChanged:)
            name:SGRNowPlayingArtworkDidChangeNotification object:nil];
        SGBackgroundMakeBacking = ^UIView *{ return [[SGRSongWash alloc] initWithFrame:CGRectZero]; };
        SGBackgroundBackingDidChange();
        readCover();
        return;
    }
    recolorAll();
}

%ctor {
    if (!SGRedesignedUI()) return;
    dispatch_async(dispatch_get_main_queue(), ^{
        [NSNotificationCenter.defaultCenter addObserverForName:UIAccessibilityDarkerSystemColorsStatusDidChangeNotification
            object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *note) { SGRSongColorChanged(); }];
        SGRSongColorChanged();
    });
}

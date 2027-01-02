#import "BarFluid.h"
#import "Core/SGCore.h"
#import "Settings/SGMotion.h"
#import "Redesigned/Kit/SGRBridges.h"
#import "Redesigned/Kit/SGRFluid.h"
#import "Redesigned/Kit/SGRMotionBudget.h"
#import "Redesigned/Kit/SGRRestyle.h"
#import "Redesigned/Navbar/BarTint.h"
#import "Redesigned/Player/Player.h"
#import <CoreImage/CoreImage.h>

static BOOL fluidEnabled(void) {
    return SGHidden(SGRKeyBarFluid) && SGInt(SGRKeyMiniTintMode, SGRMiniTintDefault) != SGRMiniTintCustom &&
        !SGRThemeEnabled() && !SGRLookNow() && !SGCurrentVisualMode() && !SGRIncreaseContrast() && !SGRReduceTransparency();
}

@interface SGRBarFluidPicture : NSObject
@property (nonatomic, strong) UIImage *whole, *soft, *turned;
@property (nonatomic) CGFloat veil;
@end
@implementation SGRBarFluidPicture
@end

static const size_t kSide = 64;
static const CGFloat kBlurSigma = 7, kVeilLeast = 0.16, kVeilMost = 0.55;

static UIImage *softened(CGContextRef context, CGImageRef image, BOOL turned) {
    CGContextSaveGState(context);
    if (turned) {
        CGContextTranslateCTM(context, 0, kSide);
        CGContextRotateCTM(context, -M_PI_2);
    }
    CGContextSetBlendMode(context, kCGBlendModeCopy);
    CGContextDrawImage(context, CGRectMake(0, 0, kSide, kSide), image);
    CGContextRestoreGState(context);
    CGContextSetBlendMode(context, kCGBlendModeDestinationIn);
    CGColorSpaceRef gray = CGColorSpaceCreateDeviceGray();
    const CGFloat shades[] = {0, 1, 0, 0.75, 0, 0};
    CGGradientRef gradient = CGGradientCreateWithColorComponents(gray, shades, NULL, 3);
    CGPoint middle = CGPointMake(kSide / 2, kSide / 2);
    CGContextDrawRadialGradient(context, gradient, middle, 0, middle, kSide / 2, kCGGradientDrawsAfterEndLocation);
    CGGradientRelease(gradient);
    CGColorSpaceRelease(gray);
    CGImageRef result = CGBitmapContextCreateImage(context);
    if (!result) return nil;
    UIImage *soft = [UIImage imageWithCGImage:result];
    CGImageRelease(result);
    return soft;
}

static SGRBarFluidPicture *preparePicture(CGImageRef cover, CGFloat saturation) {
    // Only the serial preparation queue accesses this context.
    static CIContext *core;
    if (!core) core = [CIContext contextWithOptions:@{kCIContextCacheIntermediates: @NO, kCIContextUseSoftwareRenderer: @YES}];
    CGColorSpaceRef space = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    CGContextRef context = CGBitmapContextCreate(NULL, kSide, kSide, 8, 0, space,
        (CGBitmapInfo)kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big);
    CGColorSpaceRelease(space);
    if (!context) return nil;
    CGRect square = CGRectMake(0, 0, kSide, kSide);
    CGContextSetInterpolationQuality(context, kCGInterpolationMedium);
    CGContextDrawImage(context, square, cover);
    CGImageRef small = CGBitmapContextCreateImage(context);
    if (!small) {
        CGContextRelease(context);
        return nil;
    }
    CIImage *image = [CIImage imageWithCGImage:small];
    CGImageRelease(small);
    image = [[image imageByClampingToExtent] imageByApplyingFilter:@"CIColorControls" withInputParameters:@{kCIInputSaturationKey: @(saturation)}];
    CGImageRef blurred = [core createCGImage:[image imageByApplyingGaussianBlurWithSigma:kBlurSigma] fromRect:square];
    if (!blurred) {
        CGContextRelease(context);
        return nil;
    }
    CGContextSetBlendMode(context, kCGBlendModeCopy);
    CGContextDrawImage(context, square, blurred);
    const uint8_t *bytes = CGBitmapContextGetData(context);
    size_t row = CGBitmapContextGetBytesPerRow(context);
    double light = 0;
    for (size_t y = 0; y < kSide; y++) for (size_t x = 0; x < kSide; x++) {
        const uint8_t *p = bytes + y * row + x * 4;
        light += 0.2126 * p[0] + 0.7152 * p[1] + 0.0722 * p[2];
    }
    light /= 255.0 * kSide * kSide;
    SGRBarFluidPicture *picture = [SGRBarFluidPicture new];
    picture.veil = kVeilLeast + (kVeilMost - kVeilLeast) * MIN(1, MAX(0, (light - 0.25) / 0.6));
    picture.whole = [UIImage imageWithCGImage:blurred];
    picture.soft = softened(context, blurred, NO);
    picture.turned = softened(context, blurred, YES);
    CGImageRelease(blurred);
    CGContextRelease(context);
    return picture;
}

static void turn(CALayer *layer, NSString *path, NSNumber *from, NSNumber *to, CFTimeInterval seconds, BOOL back) {
    CABasicAnimation *move = [CABasicAnimation animationWithKeyPath:path];
    move.fromValue = from;
    move.toValue = to;
    move.duration = seconds;
    move.beginTime = 0.001;
    move.repeatCount = HUGE_VALF;
    move.autoreverses = back;
    if (back) move.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut];
    [layer addAnimation:move forKey:path];
}

@interface SGRBarFluidView : UIView <SGPlayerStateObserver>
@property (nonatomic, strong) SGRBarFluidPicture *picture;
- (void)take:(UIImage *)cover identity:(NSString *)identity;
- (void)follow;
- (void)copyFrom:(SGRBarFluidView *)source;
@end

@implementation SGRBarFluidView {
    CALayer *_stage, *_whole, *_near, *_far, *_veil;
    NSString *_identity;
    NSInteger _saturation;
    NSUInteger _request;
    CGFloat _width;
}
- (instancetype)initWithFrame:(CGRect)frame {
    if (!(self = [super initWithFrame:frame])) return nil;
    self.userInteractionEnabled = NO;
    self.accessibilityElementsHidden = YES;
    self.clipsToBounds = YES;
    self.layer.cornerCurve = kCACornerCurveContinuous;
    self.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.alpha = SGBelowiOS26() ? 1 : 0.78;
    _stage = [CALayer layer];
    _whole = [CALayer layer];
    _near = [CALayer layer];
    _far = [CALayer layer];
    _veil = [CALayer layer];
    for (CALayer *layer in @[_whole, _far, _near]) [_stage addSublayer:layer];
    [self.layer addSublayer:_stage];
    [self.layer addSublayer:_veil];
    _veil.backgroundColor = UIColor.blackColor.CGColor;
    _veil.opacity = 0;
    __weak SGRBarFluidView *weakSelf = self;
    SGRObserveVisibility(self, ^{ [weakSelf follow]; });
    SGAddPlayerStateObserver(self);
    for (NSString *name in @[NSProcessInfoPowerStateDidChangeNotification, NSProcessInfoThermalStateDidChangeNotification,
                             UIAccessibilityReduceMotionStatusDidChangeNotification, SGOptimizedModeDidChange, SGMotionChangedNotification,
                             UIApplicationWillResignActiveNotification, UIApplicationDidEnterBackgroundNotification, UIApplicationDidBecomeActiveNotification,
                             UISceneWillDeactivateNotification, UISceneDidEnterBackgroundNotification, UISceneDidActivateNotification,
                             SGRPlayerVisibilityDidChangeNotification, SGRFluidSettingsDidChangeNotification]) {
        [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(changed:) name:name object:nil];
    }
    return self;
}
- (void)dealloc {
    [NSNotificationCenter.defaultCenter removeObserver:self];
}
- (void)changed:(NSNotification *)note {
    __weak SGRBarFluidView *weakSelf = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        SGRBarFluidView *view = weakSelf;
        if (!view) return;
        if ([note.name isEqual:SGRFluidSettingsDidChangeNotification] && view->_identity) {
            NSString *identity = nil;
            UIImage *cover = SGRCurrentTrackArtwork(&identity);
            if (cover) [view take:cover identity:identity];
        }
        [view follow];
    });
}
- (void)playerStateDidChange:(SPTPlayerState *)state {
    [self follow];
}
- (void)didMoveToWindow {
    [super didMoveToWindow];
    [self follow];
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CGSize size = self.bounds.size;
    if (size.width <= 0 || size.height <= 0) return;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    _stage.frame = _veil.frame = self.bounds;
    void (^put)(CALayer *, CGFloat, CGFloat, CGFloat) = ^(CALayer *layer, CGFloat x, CGFloat y, CGFloat length) {
        layer.bounds = CGRectMake(0, 0, length, length);
        layer.position = CGPointMake(x * size.width, y * size.height);
    };
    put(_whole, 0.5, 0.5, ceil(hypot(size.width, size.height) * 1.08));
    put(_near, 0.28, 0.7, MAX(size.height * 1.6, size.width * 0.62));
    put(_far, 0.74, 0.25, MAX(size.height * 1.8, size.width * 0.74));
    [CATransaction commit];
    [self follow];
}
- (void)follow {
    UIWindow *window = self.window;
    SPTPlayerState *state = SGPlayerState();
    BOOL active = window && UIApplication.sharedApplication.applicationState == UIApplicationStateActive &&
        (!window.windowScene || window.windowScene.activationState == UISceneActivationStateForegroundActive) &&
        !SGRPlayerLandscapeCovers(window) && SGRViewInViewport(self, SGRSettledPlayerRect(window));
    BOOL moving = active && _picture && state && !state.isPaused && !SGRReduceMotion() && !SGRMotionHeldForPowerOrHeat();
    float speed = moving ? SGRFluidValue(SGRFluidSpeed) / 100.0 : 0;
    if (!moving) [self.layer removeAnimationForKey:kCATransition];
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    if (_stage.speed != speed) {
        CFTimeInterval now = CACurrentMediaTime();
        CFTimeInterval local = [_stage convertTime:now fromLayer:nil];
        _stage.speed = speed;
        _stage.timeOffset = local;
        _stage.beginTime = [self.layer convertTime:now fromLayer:nil];
    }
    CGFloat width = _stage.bounds.size.width;
    if (_picture && width > 0 && (_width != width || ![_whole animationForKey:@"transform.rotation.z"])) {
        _width = width;
        turn(_whole, @"transform.rotation.z", @0, @(2 * M_PI), 46, NO);
        turn(_near, @"transform.rotation.z", @(2 * M_PI), @0, 34, NO);
        turn(_far, @"transform.rotation.z", @0, @(2 * M_PI), 40, NO);
        turn(_near, @"position.x", @(width * 0.12), @(width * 0.62), 13, YES);
        turn(_far, @"position.x", @(width * 0.92), @(width * 0.42), 17, YES);
    }
    [CATransaction commit];
}
- (void)setPicture:(SGRBarFluidPicture *)picture {
    if (_picture && _stage.speed > 0) {
        CATransition *fade = [CATransition animation];
        fade.type = kCATransitionFade;
        fade.duration = 0.7;
        fade.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut];
        [self.layer addAnimation:fade forKey:kCATransition];
    }
    _picture = picture;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    _whole.contents = (id)picture.whole.CGImage;
    _near.contents = (id)picture.turned.CGImage;
    _far.contents = (id)picture.soft.CGImage;
    _veil.opacity = picture.veil;
    [CATransaction commit];
    [self follow];
}
- (void)take:(UIImage *)cover identity:(NSString *)identity {
    NSInteger saturation = SGRFluidValue(SGRFluidSaturation);
    if ([_identity isEqual:identity] && _saturation == saturation) return;
    _identity = [identity copy];
    _saturation = saturation;
    NSUInteger request = ++_request;
    CGFloat factor = 1.5 * saturation / SGRFluidLimitsOf(SGRFluidSaturation).standard;
    static dispatch_queue_t queue;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        queue = dispatch_queue_create("app.retrine.bar.fluid", dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL, QOS_CLASS_UTILITY, 0));
    });
    __weak SGRBarFluidView *weakSelf = self;
    dispatch_async(queue, ^{
        SGRBarFluidPicture *picture = preparePicture(cover.CGImage, factor);
        dispatch_async(dispatch_get_main_queue(), ^{
            SGRBarFluidView *view = weakSelf;
            if (!view || view->_request != request) return;
            if (picture) view.picture = picture;
            else view->_identity = nil;
        });
    });
}
- (void)copyFrom:(SGRBarFluidView *)source {
    self.picture = source.picture;
    _stage.timeOffset = [source->_stage convertTime:CACurrentMediaTime() fromLayer:nil];
}
@end

static char kFluid;

static SGRBarFluidView *placeIn(UIView *pane, CGFloat radius) {
    SGRBarFluidView *fluid = objc_getAssociatedObject(pane, &kFluid);
    if (!fluid) {
        UIView *host = pane;
        if ([pane isKindOfClass:UIVisualEffectView.class]) host = ((UIVisualEffectView *)pane).contentView;
        else if ([pane isKindOfClass:SGLegacyGlassView.class]) host = ((SGLegacyGlassView *)pane).contentView;
        fluid = [[SGRBarFluidView alloc] initWithFrame:pane.bounds];
        [host insertSubview:fluid atIndex:0];
        objc_setAssociatedObject(pane, &kFluid, fluid, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    SGRShapeBarFluid(pane, radius);
    return fluid;
}

BOOL SGRPlaceBarFluid(UIView *pane, CGFloat radius) {
    NSString *identity = nil;
    UIImage *cover = fluidEnabled() ? SGRCurrentTrackArtwork(&identity) : nil;
    if (!cover.CGImage) {
        SGRBarFluidView *fluid = objc_getAssociatedObject(pane, &kFluid);
        if (fluid) {
            [fluid removeFromSuperview];
            objc_setAssociatedObject(pane, &kFluid, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        return NO;
    }
    SGRBarFluidView *fluid = placeIn(pane, radius);
    [fluid take:cover identity:identity];
    [fluid follow];
    return YES;
}

void SGRCopyBarFluid(UIView *pane, UIView *copy) {
    SGRBarFluidView *fluid = objc_getAssociatedObject(pane, &kFluid);
    if (fluid.picture && fluidEnabled()) [placeIn(copy, fluid.layer.cornerRadius) copyFrom:fluid];
}

void SGRShapeBarFluid(UIView *copy, CGFloat radius) {
    SGRBarFluidView *fluid = objc_getAssociatedObject(copy, &kFluid);
    if (!fluid) return;
    fluid.layer.cornerRadius = radius;
    if (!CGRectEqualToRect(fluid.frame, copy.bounds)) fluid.frame = copy.bounds;
}

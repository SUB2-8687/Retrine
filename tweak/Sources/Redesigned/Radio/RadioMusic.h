#import <UIKit/UIKit.h>
#import "RadioCatalog.h"

typedef NS_ENUM(NSInteger, SGRStationStyle) {
    SGRStationTile, SGRStationLive, SGRStationRow, SGRStationCover
};

@interface SGRStationItem : UIControl
@property (nonatomic, readonly) SGRStation *station;
@property (nonatomic) BOOL last;
- (instancetype)initWithStyle:(SGRStationStyle)style;
- (void)configure:(SGRStation *)station stations:(NSArray<SGRStation *> *)stations;
- (void)loadImage;
- (void)unloadImage;
+ (CGFloat)heightOf:(SGRStationStyle)style width:(CGFloat)width;
@end

@interface SGRRadioScroll : UIScrollView
@end

@interface SGRRadioButtonRow : UIView
@end

@interface SGRRadioMusicPage : SGRRadioScroll
@property (nonatomic, copy) void (^open)(SGRRadioFilter filter);
- (void)show:(NSArray<SGRStation *> *)stations;
- (CGFloat)layoutShelvesAt:(CGFloat)y;
- (void)loadImages;
@end

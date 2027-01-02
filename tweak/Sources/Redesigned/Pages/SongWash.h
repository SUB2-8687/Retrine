#import <UIKit/UIKit.h>

@interface SGRSongWash : UIView
+ (instancetype)washIn:(UIView *)host;
@property (nonatomic) BOOL foot;
@end

#define SGRKeySongColorStrength @"spotifyglass.redesign.song.strength"
CGFloat SGRSongColorStrength(void);
void SGRSongColorChanged(void);

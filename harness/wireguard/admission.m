#import <Foundation/Foundation.h>
#import <mach-o/dyld.h>
#import <mach-o/loader.h>
#import "../../tweak/Sources/Shared/WireGuard/SGWGCore.h"

static NSString *version, *build;
static id recorded;
static const char *mainName = "Spotify", *sharedName = "SpotifyShared";
static struct {
    struct mach_header_64 header;
    struct uuid_command uuid;
} images[2];

@interface AdmissionBundle : NSObject
+ (instancetype)mainBundle;
- (id)objectForInfoDictionaryKey:(NSString *)key;
@end
@implementation AdmissionBundle
+ (instancetype)mainBundle { return [self new]; }
- (id)objectForInfoDictionaryKey:(NSString *)key {
    NSMutableDictionary *plist = [@{@"CFBundleVersion": build, @"CFBundleExecutable": @"RenamedSpotify"} mutableCopy];
    plist[SGWGBuildTargetEntry] = recorded;
    return plist[key];
}
@end

NSString *SGWGAppVersion(void) { return version; }
static uint32_t imageCount(void) { return 2; }
static const char *imageName(uint32_t index) { return index ? sharedName : mainName; }
static const struct mach_header *imageHeader(uint32_t index) { return (void *)&images[index]; }

// Exercise production admission, not its SGWG_TESTING shortcut; only bundle/dyld inputs are fixtures.
#define NSBundle AdmissionBundle
#define _dyld_image_count imageCount
#define _dyld_get_image_name imageName
#define _dyld_get_image_header imageHeader
#include "../../tweak/Sources/Shared/WireGuard/SGWGAdmission.m"
#undef NSBundle
#undef _dyld_image_count
#undef _dyld_get_image_name
#undef _dyld_get_image_header

static void imageUUID(NSUInteger index, NSString *uuid) {
    images[index].header = (struct mach_header_64){
        .magic = MH_MAGIC_64, .ncmds = 1, .sizeofcmds = sizeof(struct uuid_command)
    };
    images[index].uuid.cmd = LC_UUID;
    images[index].uuid.cmdsize = sizeof(struct uuid_command);
    [[[NSUUID alloc] initWithUUIDString:uuid] getUUIDBytes:images[index].uuid.uuid];
}

static BOOL expect(BOOL admitted, NSString *label) {
    if (SGWGAdmissionReady() == admitted) return YES;
    fprintf(stderr, "FAIL: %s should be %s\n", label.UTF8String, admitted ? "admitted" : "rejected");
    return NO;
}

int main(void) {
    @autoreleasepool {
        BOOL passed = YES;
        // Builds with no hand-kept entry are admitted by the identity their IPA build recorded.
        for (NSArray<NSString *> *target in @[
            @[@"9.2.2", @"920202587", @"BEDF0071-845D-39BB-B2D0-96F9A8095E66", @"527CCB30-A88F-3DAD-B1B9-85336D3BCAD6"],
            @[@"9.2.6", @"920602785", @"E6A02AC3-6848-3798-9354-259CB0F381E9", @"FD45C813-211D-3E86-A880-C9DF77CE0D28"]
        ]) {
            version = target[0]; build = target[1];
            imageUUID(0, target[2]); imageUUID(1, target[3]);
            NSString *(^hex)(NSString *) = ^(NSString *uuid) {
                return [[uuid stringByReplacingOccurrencesOfString:@"-" withString:@""] lowercaseString];
            };
            NSDictionary *identity = @{@"version": version, @"build": build, @"main": hex(target[2]), @"shared": hex(target[3])};
            recorded = nil;
            passed &= expect(NO, [version stringByAppendingString:@" without a recorded identity"]);
            recorded = @[identity];
            passed &= expect(NO, [version stringByAppendingString:@" malformed recorded identity"]);
            recorded = identity;
            passed &= expect(YES, version);
            for (NSString *field in identity) {
                NSMutableDictionary *other = [identity mutableCopy];
                other[field] = [identity[field] stringByAppendingString:@"0"];
                recorded = other;
                passed &= expect(NO, [NSString stringWithFormat:@"%@ recorded %@ differs", version, field]);
            }
            recorded = identity;
            build = [target[1] stringByAppendingString:@"0"];
            passed &= expect(NO, [version stringByAppendingString:@" wrong build"]);
            build = target[1];
            images[0].uuid.uuid[0] ^= 1;
            passed &= expect(NO, [version stringByAppendingString:@" wrong main UUID"]);
            images[0].uuid.uuid[0] ^= 1;
            images[1].uuid.uuid[0] ^= 1;
            passed &= expect(NO, [version stringByAppendingString:@" wrong shared UUID"]);
        }
        images[1].uuid.uuid[0] ^= 1; // restore the final admitted fixture
        mainName = "/Applications/Test.app/RenamedSpotify";
        sharedName = "/Frameworks/SpotifyShared.framework/SpotifyShared";
        passed &= expect(YES, @"bundle executable alias and shared basename");
        mainName = "/RenamedSpotify/notSpotify";
        passed &= expect(NO, @"non-target basename");
        mainName = NULL;
        passed &= expect(NO, @"missing dyld name");
        if (!passed) return 1;
        puts("PASS: build-recorded Spotify transport admission and wrong-build/main/shared UUID rejection");
        return 0;
    }
}

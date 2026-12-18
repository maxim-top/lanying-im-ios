#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, MAXRTCVideoProfile) {
    MAXRTCVideoProfile240x180 = 0,
    MAXRTCVideoProfile320x180,
    MAXRTCVideoProfile320x240,
    MAXRTCVideoProfile480x360,
    MAXRTCVideoProfile640x360,
    MAXRTCVideoProfile640x480,
    MAXRTCVideoProfile960x720,
    MAXRTCVideoProfile1280x720,
    MAXRTCVideoProfile1920x1080,
};

@interface RTCSettingsStorage : NSObject

+ (NSArray<NSNumber *> *)supportedVideoProfiles;
+ (MAXRTCVideoProfile)videoProfile;
+ (void)setVideoProfile:(MAXRTCVideoProfile)profile;
+ (NSString *)videoProfileDisplayText;
+ (CGSize)rtcVideoConfigSize;
+ (BOOL)adaptiveVideoEnabled;
+ (void)setAdaptiveVideoEnabled:(BOOL)enabled;
+ (CGSize)startupRTCVideoConfigSize;
+ (BOOL)speakerEnabled;
+ (void)setSpeakerEnabled:(BOOL)enabled;
+ (void)resetToDefaults;

@end

NS_ASSUME_NONNULL_END

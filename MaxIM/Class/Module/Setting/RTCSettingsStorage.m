#import "RTCSettingsStorage.h"

static NSString * const kRTCSettingsVideoProfileKey = @"rtc.settings.videoProfile";
static NSString * const kRTCSettingsAdaptiveVideoEnabledKey = @"rtc.settings.adaptiveVideoEnabled";
static NSString * const kRTCSettingsSpeakerEnabledKey = @"rtc.settings.speakerEnabled";

@interface RTCSettingsStorage ()

+ (MAXRTCVideoProfile)defaultVideoProfile;
+ (NSString *)displayTextForProfile:(MAXRTCVideoProfile)profile;
+ (CGSize)configSizeForProfile:(MAXRTCVideoProfile)profile;

@end

@implementation RTCSettingsStorage

+ (NSArray<NSNumber *> *)supportedVideoProfiles {
    return @[
        @(MAXRTCVideoProfile240x180),
        @(MAXRTCVideoProfile320x180),
        @(MAXRTCVideoProfile320x240),
        @(MAXRTCVideoProfile480x360),
        @(MAXRTCVideoProfile640x360),
        @(MAXRTCVideoProfile640x480),
        @(MAXRTCVideoProfile960x720),
        @(MAXRTCVideoProfile1280x720),
        @(MAXRTCVideoProfile1920x1080)
    ];
}

+ (MAXRTCVideoProfile)defaultVideoProfile {
    return MAXRTCVideoProfile480x360;
}

+ (BOOL)defaultAdaptiveVideoEnabled {
    return YES;
}

+ (MAXRTCVideoProfile)videoProfile {
    NSNumber *storedValue = [[NSUserDefaults standardUserDefaults] objectForKey:kRTCSettingsVideoProfileKey];
    if (storedValue == nil) {
        return [self defaultVideoProfile];
    }
    MAXRTCVideoProfile profile = (MAXRTCVideoProfile)storedValue.integerValue;
    if (![[self supportedVideoProfiles] containsObject:@(profile)]) {
        return [self defaultVideoProfile];
    }
    return profile;
}

+ (void)setVideoProfile:(MAXRTCVideoProfile)profile {
    if (![[self supportedVideoProfiles] containsObject:@(profile)]) {
        profile = [self defaultVideoProfile];
    }
    [[NSUserDefaults standardUserDefaults] setInteger:profile forKey:kRTCSettingsVideoProfileKey];
    [[NSUserDefaults standardUserDefaults] synchronize];
}

+ (NSString *)videoProfileDisplayText {
    return [self displayTextForProfile:[self videoProfile]];
}

+ (CGSize)rtcVideoConfigSize {
    return [self configSizeForProfile:[self videoProfile]];
}

+ (CGSize)startupRTCVideoConfigSize {
    return [self rtcVideoConfigSize];
}

+ (BOOL)adaptiveVideoEnabled {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    if ([defaults objectForKey:kRTCSettingsAdaptiveVideoEnabledKey] == nil) {
        return [self defaultAdaptiveVideoEnabled];
    }
    return [defaults boolForKey:kRTCSettingsAdaptiveVideoEnabledKey];
}

+ (void)setAdaptiveVideoEnabled:(BOOL)enabled {
    [[NSUserDefaults standardUserDefaults] setBool:enabled forKey:kRTCSettingsAdaptiveVideoEnabledKey];
    [[NSUserDefaults standardUserDefaults] synchronize];
}

+ (BOOL)speakerEnabled {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    if ([defaults objectForKey:kRTCSettingsSpeakerEnabledKey] == nil) {
        return NO;
    }
    return [defaults boolForKey:kRTCSettingsSpeakerEnabledKey];
}

+ (void)setSpeakerEnabled:(BOOL)enabled {
    [[NSUserDefaults standardUserDefaults] setBool:enabled forKey:kRTCSettingsSpeakerEnabledKey];
    [[NSUserDefaults standardUserDefaults] synchronize];
}

+ (void)resetToDefaults {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    [defaults removeObjectForKey:kRTCSettingsVideoProfileKey];
    [defaults removeObjectForKey:kRTCSettingsAdaptiveVideoEnabledKey];
    [defaults removeObjectForKey:kRTCSettingsSpeakerEnabledKey];
    [defaults synchronize];
}

+ (NSString *)displayTextForProfile:(MAXRTCVideoProfile)profile {
    switch (profile) {
        case MAXRTCVideoProfile240x180:
            return @"240_180";
        case MAXRTCVideoProfile320x180:
            return @"320_180";
        case MAXRTCVideoProfile320x240:
            return @"320_240";
        case MAXRTCVideoProfile480x360:
            return @"480_360";
        case MAXRTCVideoProfile640x360:
            return @"640_360";
        case MAXRTCVideoProfile640x480:
            return @"640_480";
        case MAXRTCVideoProfile960x720:
            return @"960_720";
        case MAXRTCVideoProfile1280x720:
            return @"1280_720";
        case MAXRTCVideoProfile1920x1080:
            return @"1920_1080";
    }
    return @"480_360";
}

+ (CGSize)configSizeForProfile:(MAXRTCVideoProfile)profile {
    switch (profile) {
        case MAXRTCVideoProfile240x180:
            return CGSizeMake(180, 240);
        case MAXRTCVideoProfile320x180:
            return CGSizeMake(180, 320);
        case MAXRTCVideoProfile320x240:
            return CGSizeMake(240, 320);
        case MAXRTCVideoProfile480x360:
            return CGSizeMake(360, 480);
        case MAXRTCVideoProfile640x360:
            return CGSizeMake(360, 640);
        case MAXRTCVideoProfile640x480:
            return CGSizeMake(480, 640);
        case MAXRTCVideoProfile960x720:
            return CGSizeMake(720, 960);
        case MAXRTCVideoProfile1280x720:
            return CGSizeMake(720, 1280);
        case MAXRTCVideoProfile1920x1080:
            return CGSizeMake(1080, 1920);
    }
    return CGSizeMake(360, 480);
}

@end

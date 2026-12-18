#import <Foundation/Foundation.h>

/// The expiration and current time must use the same unit; -1000 is the legacy permanent-mute sentinel.
static inline BOOL MAXMuteExpirationIsActive(long long expirationTime, long long currentTime) {
    return expirationTime == -1000 || expirationTime > currentTime;
}

/// Member mute expiration is milliseconds; negative values indicate a non-expiring ban.
static inline BOOL MAXMemberMuteExpirationIsActive(long long expirationTime, long long currentTimeMilliseconds) {
    return expirationTime < 0 || expirationTime > currentTimeMilliseconds;
}

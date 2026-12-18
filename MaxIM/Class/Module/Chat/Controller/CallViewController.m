#import "CallViewController.h"

#import <floo-rtc-ios/RTCEngineManager.h>
#import "CallView.h"
#import "NSString+Extention.h"
#import "AppDelegate.h"
#import "RTCSettingsStorage.h"
#import "AVFoundation/AVFoundation.h"
#import <WebRTC/RTCDispatcher.h>
#import <WebRTC/RTCAudioSession.h>
#import <WebRTC/RTCLogging.h>
#import <WebRTC/RTCMTLVideoView.h>

static NSInteger const MAXRTCErrorCodeTotalDurationLimitExceeded = 1001;
static NSString * const MAXRTCReasonTotalDurationLimitExceeded = @"rtc total duration limit exceeded";
static NSString * const MAXRTCActiveCallStorageKey = @"MAXRTCActiveCallState.v1";
static NSString * const MAXRTCEndedCallsStorageKeyPrefix = @"MAXRTCEndedCalls.v1";

@interface CallViewController () <
    CallViewDelegate,
    BMXRTCEngineProtocol,
    BMXRTCServiceProtocol,
    BMXChatServiceProtocol>
@property(nonatomic, readonly) CallView *videoCallView;
@property(nonatomic, strong) BMXRosterItem *currentRoster;
@property(nonatomic, strong, nullable) dispatch_source_t vibrationTimer;//振动计时器
@property(nonatomic, assign) int ringTimes;//剩余振动次数
@property(nonatomic, assign) NSTimeInterval pickupTimestamp;//接听时间
@property(nonatomic, assign) bool micOn;//麦克风打开
@property(nonatomic, assign) bool cameraOn;//摄像头打开
@property(nonatomic, assign) bool speakerOn;//扬声器打开
@property(nonatomic, assign) bool hasSentCall;//已发送呼叫
@property(nonatomic, assign) bool hasLocalPublished;//已发布本地流
@property(nonatomic, assign) bool isSwitchingCamera;//防止快速连点切换前后摄像头
@property(nonatomic, assign) bool isTogglingCamera;//防止快速连点开关摄像头
@property(nonatomic, assign) bool isSwitchingSpeaker;//防止快速连点切换扬声器
@property(nonatomic, assign) bool isAnswering;//防止快速连点接听
@property(nonatomic, assign) bool hasEnded;//通话已结束，防止异步回调重复清理
@property(nonatomic, assign) BOOL answeredOnAnotherDevice;
@property(nonatomic, assign) BOOL managesIdleTimer;
@property(nonatomic, assign) BOOL previousIdleTimerDisabled;

- (void)persistActiveCallState:(NSString *)state;
- (void)clearPersistedActiveCall;
- (void)markPersistedCallEnded;
@end

@implementation CallViewController 

- (instancetype)initForRoom:(long long)roomId
                     callId:(NSString*)callId
                       myId:(long long)myId
                     peerId:(long long)peerId
                  messageId:(long long)messageId
                        pin:(NSString*)pin
                   isCaller:(BOOL)isCaller
                   hasVideo:(BOOL)hasVideo
              currentRoster:(BMXRosterItem *)roster{
  if (self = [super init]) {
      _roomId = roomId;
      _callId = callId;
      _myId = myId;
      _peerId = peerId;
      _messageId = messageId;
      _pin = pin;
      _isCaller = isCaller;
      _hasVideo = hasVideo;
      _currentRoster = roster;
      _ringTimes = 20;
      _micOn = true;
      _speakerOn = [RTCSettingsStorage speakerEnabled];
      _cameraOn = _hasVideo;
      [[RTCEngineManager engineWithType:kMaxEngine] addDelegate:self delegateQueue:dispatch_get_main_queue()];
      BMXChatService *chatService = [[BMXClient sharedClient] chatService];
      if (chatService) {
          [chatService addDelegate:self delegateQueue:dispatch_get_main_queue()];
      }
      BMXRTCService *rtcService = [[BMXClient sharedClient] rtcService];
      if (rtcService) {
          [rtcService addDelegate:self delegateQueue:dispatch_get_main_queue()];
      }
      [self configureVideoBeforePreview];
      if (_isCaller){
          NSUUID *uuid = [NSUUID UUID];
          NSString *pin = [uuid UUIDString];
          _pin = pin;
          [self joinRoomWithUserId:_myId pin:pin];
      } else {
          [self persistActiveCallState:@"ringing"];
      }
      [self ring];
  }
  return self;
}

- (void)configureVideoBeforePreview {
    if (!_hasVideo) {
        return;
    }
    BOOL adaptiveVideoEnabled = [RTCSettingsStorage adaptiveVideoEnabled];
    if (adaptiveVideoEnabled) {
        BMXVideoProfile initialProfile;
        switch ([RTCSettingsStorage videoProfile]) {
            case MAXRTCVideoProfile240x180: initialProfile = BMXVideoProfile_Profile_240_180; break;
            case MAXRTCVideoProfile320x180: initialProfile = BMXVideoProfile_Profile_320_180; break;
            case MAXRTCVideoProfile320x240: initialProfile = BMXVideoProfile_Profile_320_240; break;
            case MAXRTCVideoProfile480x360: initialProfile = BMXVideoProfile_Profile_480_360; break;
            case MAXRTCVideoProfile640x360: initialProfile = BMXVideoProfile_Profile_640_360; break;
            case MAXRTCVideoProfile640x480: initialProfile = BMXVideoProfile_Profile_640_480; break;
            case MAXRTCVideoProfile960x720: initialProfile = BMXVideoProfile_Profile_960_720; break;
            case MAXRTCVideoProfile1280x720: initialProfile = BMXVideoProfile_Profile_1280_720; break;
            case MAXRTCVideoProfile1920x1080: initialProfile = BMXVideoProfile_Profile_1920_1080; break;
            default: initialProfile = BMXVideoProfile_Profile_480_360; break;
        }
        NSMutableArray<NSNumber *> *ladder = [@[
            @(BMXVideoProfile_Profile_320_240), @(BMXVideoProfile_Profile_480_360),
            @(BMXVideoProfile_Profile_640_480), @(BMXVideoProfile_Profile_1280_720),
            @(BMXVideoProfile_Profile_1920_1080)
        ] mutableCopy];
        if (![ladder containsObject:@(initialProfile)]) {
            [ladder addObject:@(initialProfile)];
            [ladder sortUsingSelector:@selector(compare:)];
        }
        AdaptiveVideoConfig *adaptiveConfig = [[AdaptiveVideoConfig alloc]
            initWithEnabled:YES initialProfile:initialProfile profileLadder:ladder
            degradeEventCount:2 upgradeStableMs:20000 switchCooldownMs:30000 failureCooldownMs:30000];
        [RTCEngineManager setAdaptiveVideoConfig:adaptiveConfig type:kMaxEngine];
        return;
    }
    [RTCEngineManager setAdaptiveVideoEnabled:NO type:kMaxEngine];
    CGSize configSize = [RTCSettingsStorage startupRTCVideoConfigSize];
    BMXVideoConfig *videoConfig = [[BMXVideoConfig alloc] init];
    [videoConfig setWidth:(NSInteger)configSize.width];
    [videoConfig setHeight:(NSInteger)configSize.height];
    [[RTCEngineManager engineWithType:kMaxEngine] setVideoProfile:videoConfig];
}

- (BMXErrorCode)joinRoomWithUserId:(long long) userId pin:(NSString*) pin{
    [self applySpeakerOutput];
    BMXRoomAuth *auth = [[BMXRoomAuth alloc] init];
    [auth setMUserId:userId];
    [auth setMToken:pin];
    return [[RTCEngineManager engineWithType:kMaxEngine] joinRoomWithAuth:auth];
}

- (BMXErrorCode)joinRoomWithUserId:(long long) userId pin:(NSString*) pin roomId:(long long) roomId{
    [self applySpeakerOutput];
    BMXRoomAuth *auth = [[BMXRoomAuth alloc] init];
    [auth setMUserId:userId];
    [auth setMToken:pin];
    [auth setMRoomId:roomId];
    return [[RTCEngineManager engineWithType:kMaxEngine] joinRoomWithAuth:auth];
}

- (void)ring{
    SystemSoundID soundID;
    NSString *path = [[NSBundle mainBundle] pathForResource:@"bell.mp3" ofType:nil];
    AudioServicesCreateSystemSoundID((__bridge CFURLRef)[NSURL fileURLWithPath:path], &soundID);

    dispatch_queue_t queue = dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0);
    if (self.vibrationTimer) {
        dispatch_cancel(self.vibrationTimer);
        self.vibrationTimer = nil;
    }
    self.vibrationTimer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, queue);
    dispatch_time_t start = dispatch_time(DISPATCH_TIME_NOW, 0 * NSEC_PER_SEC);
    uint64_t interval = 2 * NSEC_PER_SEC;
    dispatch_source_set_timer(self.vibrationTimer, start, interval, 0);
    __weak typeof(self) weakSelf = self;
    dispatch_source_set_event_handler(self.vibrationTimer, ^{
        typeof(self) strongSelf = weakSelf;
        if(strongSelf.ringTimes <= 0){
            dispatch_cancel(strongSelf.vibrationTimer);
            if (strongSelf.ringTimes == 0) {
                [self hangupByMe:YES peerDrop:NO];
                return;
            }
        }
        AudioServicesPlaySystemSound(soundID);

        strongSelf.ringTimes--;
    });
    dispatch_resume(self.vibrationTimer);
}

- (void)sendCallMessage{
    BMXMessageConfig *config = [BMXMessageConfig createMessageConfigWithMentionAll: NO];
    [config setRTCCallInfo:_hasVideo?BMXMessageConfig_RTCCallType_VideoCall:BMXMessageConfig_RTCCallType_AudioCall roomId:_roomId initiator:_myId roomType:BMXMessageConfig_RTCRoomType_Broadcast pin:_pin];
    _callId = config.getRTCCallId;
    [self persistActiveCallState:@"ringing"];
    NSString *iosConfig = [NSString stringWithFormat:@"{\"mutable_content\":true}"];
    [config setIOSConfig:iosConfig];
    [config setPushMessageLocKey:@"call_in"];
    BMXMessage *msg = [BMXMessage createRTCMessageWithFrom:_myId to:_peerId type:BMXMessage_MessageType_Single conversationId:_peerId content:@"call"];
    msg.config = config;
    [msg setExtension:@"{\"rtc\":\"call\"}"];
    [[[BMXClient sharedClient] rtcService] sendRTCMessageWithMsg:msg completion:^(BMXError *aError) {
    }];
}

- (void)sendPickupMessage{
    BMXMessageConfig *config = [BMXMessageConfig createMessageConfigWithMentionAll: NO];
    [config setRTCPickupInfo:_callId];
    NSString *pushMessageLocKey = @"call_picked_up";
    [config setPushMessageLocKey:pushMessageLocKey];
    BMXMessage *msg = [BMXMessage createRTCMessageWithFrom:_myId to:_peerId type:BMXMessage_MessageType_Single conversationId:_peerId content:@"pickup"];
    msg.config = config;
    [[[BMXClient sharedClient] rtcService] sendRTCMessageWithMsg:msg completion:^(BMXError *aError) {
    }];
    [self ackMessageWithMessageId:_messageId];
}

- (void)sendHangupMessageWithPeerDrop:(BOOL)peerDrop{
    BMXMessageConfig *config = [BMXMessageConfig createMessageConfigWithMentionAll: NO];
    if (_callId) {
        [config setRTCHangupInfo:_callId peerDrop:peerDrop];
        _callId = nil;
    }
    NSTimeInterval duration = 0.0;
    NSString *content = @"canceled"; //Caller canceled
    NSString *pushMessageLocKey = @"call_canceled_by_caller";
    NSString *pushMessageLocArgs = @"";
    if (!_isCaller) {
        content = @"rejected"; //Callee rejected
        pushMessageLocKey = @"call_rejected_by_callee";
    }else{
        if (_ringTimes == 0) { //Callee not responding
            content = @"timeout";
            pushMessageLocKey = @"callee_not_responding}";
        }
    }
    if (_pickupTimestamp > 1.0) {
        duration = [self getTimeStamp] - _pickupTimestamp;
    }
    if (duration > 1.0) {
        content = [NSString stringWithFormat:@"%.0f", duration];
        long long sec = [content longLongValue]/1000;
        // APNs substitutes string arguments into %@, not printf integer specifiers.
        pushMessageLocKey = peerDrop? @"call_ended_push" : @"call_duration_push";
        pushMessageLocArgs = [NSString stringWithFormat:@"[\"%02lld:%02lld\"]", sec/60, sec%60];
        [config setPushMessageLocArgs:pushMessageLocArgs];
    }
    
    [config setPushMessageLocKey:pushMessageLocKey];
    BMXMessage *msg = [BMXMessage createRTCMessageWithFrom:_myId to:_peerId type:BMXMessage_MessageType_Single conversationId:_peerId content:content];
    msg.config = config;
    [[[BMXClient sharedClient] rtcService] sendRTCMessageWithMsg:msg completion:^(BMXError *aError) {
        NSNotification *noti = [NSNotification notificationWithName:@"call" object:self userInfo:@{@"event":@"hangup"}];
        //发送通知
        [[NSNotificationCenter defaultCenter]postNotification:noti];
    }];
}

-(NSTimeInterval)getTimeStamp
{
    NSDate* timeStamp = [NSDate dateWithTimeIntervalSinceNow:0];
    return [timeStamp timeIntervalSince1970]*1000;
}

- (void)hangupByMe:(BOOL)byMe peerDrop:(BOOL)peerDrop{
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [self hangupByMe:byMe peerDrop:peerDrop];
        });
        return;
    }
    if (_hasEnded) {
        return;
    }
    _hasEnded = true;
    [self restoreIdleTimer];
    _ringTimes = -1;
    if (self.vibrationTimer) {
        dispatch_source_cancel(self.vibrationTimer);
        self.vibrationTimer = nil;
    }
    [self markPersistedCallEnded];
    [self clearPersistedActiveCall];
    if (byMe) {
        [self sendHangupMessageWithPeerDrop:peerDrop];
    }
    [[RTCEngineManager engineWithType:kMaxEngine] leaveRoom];
    [[RTCEngineManager engineWithType:kMaxEngine] removeDelegate:self];
    BMXRTCService *rtcService = [[BMXClient sharedClient] rtcService];
    if (rtcService) {
        [rtcService removeDelegate:self];
    }
    BMXChatService *chatService = [[BMXClient sharedClient] chatService];
    if (chatService) {
        [chatService removeDelegate:self];
    }

    __weak typeof(self) weakSelf = self;
    BOOL answeredOnAnotherDevice = self.answeredOnAnotherDevice;
    dispatch_async(dispatch_get_main_queue(), ^{
        NSString *callId = weakSelf.callId;
        [weakSelf dismissViewControllerAnimated:YES completion:^{
            MAXLog(@"[RTC][IdleTimer] dismissed callId=%@ disabled=%d",
                   callId, UIApplication.sharedApplication.idleTimerDisabled);
            if (answeredOnAnotherDevice) {
                [HQCustomToast showDialog:NSLocalizedString(@"call_answered_on_another_device", @"已在其他设备接听") time:3.0f];
            }
        }];
    });
}

- (void)persistActiveCallState:(NSString *)state {
    if (_callId.length == 0 || _myId <= 0 || _peerId <= 0 || state.length == 0) {
        return;
    }
    NSDictionary *existing = [[NSUserDefaults standardUserDefaults] dictionaryForKey:MAXRTCActiveCallStorageKey];
    NSString *appId = [[BMXClient sharedClient] getSDKConfig].getAppID ?: @"";
    BOOL sameCall = [existing[@"callId"] isEqualToString:_callId] &&
                    [existing[@"appId"] isEqualToString:appId] &&
                    [existing[@"myId"] longLongValue] == _myId;
    NSNumber *startedAt = sameCall ? existing[@"startedAt"] : nil;
    if (!startedAt) {
        startedAt = @([self getTimeStamp]);
    }
    NSMutableDictionary *activeCall = [@{
        @"callId": _callId,
        @"appId": appId,
        @"myId": @(_myId),
        @"peerId": @(_peerId),
        @"roomId": @(_roomId),
        @"state": state,
        @"startedAt": startedAt
    } mutableCopy];
    if ([state isEqualToString:@"connected"]) {
        activeCall[@"connectedAt"] = @([self getTimeStamp]);
    } else if (sameCall && existing[@"connectedAt"]) {
        activeCall[@"connectedAt"] = existing[@"connectedAt"];
    }
    [[NSUserDefaults standardUserDefaults] setObject:activeCall forKey:MAXRTCActiveCallStorageKey];
    [[NSUserDefaults standardUserDefaults] synchronize];
}

- (void)clearPersistedActiveCall {
    NSDictionary *activeCall = [[NSUserDefaults standardUserDefaults] dictionaryForKey:MAXRTCActiveCallStorageKey];
    NSString *appId = [[BMXClient sharedClient] getSDKConfig].getAppID ?: @"";
    if ([activeCall[@"callId"] isEqualToString:_callId] &&
        [activeCall[@"appId"] isEqualToString:appId] &&
        [activeCall[@"myId"] longLongValue] == _myId) {
        [[NSUserDefaults standardUserDefaults] removeObjectForKey:MAXRTCActiveCallStorageKey];
        [[NSUserDefaults standardUserDefaults] synchronize];
    }
}

- (void)markPersistedCallEnded {
    if (_callId.length == 0 || _myId <= 0) {
        return;
    }
    NSString *appId = [[BMXClient sharedClient] getSDKConfig].getAppID ?: @"";
    NSString *storageKey = [NSString stringWithFormat:@"%@.%@.%lld", MAXRTCEndedCallsStorageKeyPrefix, appId, _myId];
    NSMutableDictionary<NSString *, NSNumber *> *endedCalls = [[[NSUserDefaults standardUserDefaults] dictionaryForKey:storageKey] mutableCopy];
    if (!endedCalls) {
        endedCalls = [NSMutableDictionary dictionary];
    }
    endedCalls[_callId] = @([self getTimeStamp]);
    [[NSUserDefaults standardUserDefaults] setObject:endedCalls forKey:storageKey];
    [[NSUserDefaults standardUserDefaults] synchronize];
}

- (void)ackMessageWithMessageId:(long long)messageId{
    BMXMessage *msg = [[[BMXClient sharedClient] chatService] getMessage:messageId];
    if (msg) {
        [[[BMXClient sharedClient] chatService] ackMessageWithMsg:msg];
    }
}

- (void)dealWithMessage:(BMXMessage *)message {
    if (_hasEnded) {
        return;
    }
    if (message.fromId  != _peerId || message.type != BMXMessage_MessageType_Single) {
        return;
    }
    NSString * ext = message.extension;
    if (message.contentType == BMXMessage_ContentType_RTC && ext.length>0 ) {
        NSDictionary *dic = [NSString dictionaryWithJsonString:ext];
        NSString *cmd = dic[@"rtc_cmd"];
        if ([cmd isEqualToString:@"switch_audio"]){
            if (message.fromId == _peerId) {
                [self muteVideo:YES];
            }
        }
    }
}

- (void)muteVideo:(BOOL)mute {
    [[RTCEngineManager engineWithType:kMaxEngine] muteLocalVideoWithType:BMXVideoMediaType_Camera mute:mute];
}

- (void)muteAudio:(BOOL)mute{
    [[RTCEngineManager engineWithType:kMaxEngine] muteLocalAudioWithMute:mute];
}

#pragma mark - BMXRTCServiceProtocol
- (void)onRTCHangupMessageReceiveWithMsg:(BMXMessage*)msg {
    if (_hasEnded) {
        return;
    }
    long long otherId = [[RTCEngineManager engineWithType:kMaxEngine] otherId];
    if ([msg.config.getRTCCallId isEqualToString: _callId] &&
        (msg.fromId == otherId || [msg.content isEqualToString:@"busy"]
         || [msg.content isEqualToString:@"rejected"] || ![[RTCEngineManager engineWithType:kMaxEngine] isOnCall])) {
        [self hangupByMe:NO peerDrop:NO];
        _ringTimes = -1;
        [self ackMessageWithMessageId:msg.msgId];
    }
}

- (void)onRTCPickupMessageReceiveWithMsg:(BMXMessage*)msg{
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [self onRTCPickupMessageReceiveWithMsg:msg];
        });
        return;
    }
    if (_hasEnded) {
        return;
    }
    if (!_isCaller && [msg.config.getRTCCallId isEqualToString: _callId] && msg.fromId == _myId) {
        self.answeredOnAnotherDevice = YES;
        [self hangupByMe:NO peerDrop:NO];
        _ringTimes = -1;
        [self ackMessageWithMessageId:msg.msgId];
    }
}

#pragma mark - BMXChatServiceProtocol
// 收到消息
- (void)receivedMessages:(NSArray<BMXMessage*> *)messages {
    if (messages.count > 0) {
        for (BMXMessage *message in messages) {
            [self dealWithMessage:message];
        }
    }
}

- (void)loadView {
    _videoCallView = [[CallView alloc] initWithFrame:CGRectZero isCaller:_isCaller hasVideo:_hasVideo currentRoster:_currentRoster];
    _videoCallView.delegate = self;
    [_videoCallView setSpeakerEnabled:_speakerOn];
    self.view = _videoCallView;
}

- (bool)switchCamera{
    _cameraOn = !_cameraOn;
    [self muteVideo:!_cameraOn];
    [[RTCEngineManager engineWithType:kMaxEngine] publishWithType:BMXVideoMediaType_Camera hasVideo:_cameraOn hasAudio:_micOn];
    return _cameraOn;
}

- (UIInterfaceOrientationMask)supportedInterfaceOrientations {
  return UIInterfaceOrientationMaskAll;
}

#pragma mark - BMXRTCEngineProtocol
- (void)onJoinRoomWithInfo:(NSString*)info roomId:(long long)roomId error:(BMXErrorCode)error{
    if (_hasEnded) {
        return;
    }
    if (_hasLocalPublished) {
        return;
    }
    _roomId = roomId;
    if (error == BMXErrorCode_NoError) {
        [[RTCEngineManager engineWithType:kMaxEngine] publishWithType:BMXVideoMediaType_Camera hasVideo:_hasVideo hasAudio:YES];
        _hasLocalPublished = true;
        if (_isCaller && !_hasSentCall) {
            [self sendCallMessage];
            _hasSentCall = true;
        }
    } else if (error == MAXRTCErrorCodeTotalDurationLimitExceeded &&
               [info isEqualToString:MAXRTCReasonTotalDurationLimitExceeded]) {
        [HQCustomToast showDialog:NSLocalizedString(@"RTC_total_duration_limit_exceeded", @"系统剩余通话时长不足，请联系管理员")];
        [self hangupByMe:NO peerDrop:NO];
    } else if (error == BMXErrorCode_ServerRtcNotOpen) {
        [HQCustomToast showDialog:NSLocalizedString(@"BMXErrorCode_ServerRtcNotOpen", @"RTC服务未打开。")];
        [self hangupByMe:NO peerDrop:NO];
    }
}

- (void)onRemotePublishWithStream:(BMXStream*)stream info:(NSString*)info error:(BMXErrorCode)error{
    NSLog(@"RTC_CAMERA_DIAG app-remote-publish user=%lld video=%d error=%ld main=%d",
          [stream getMUserId],
          [stream getMEnableVideo],
          (long)error,
          [NSThread isMainThread]);
    if (_hasEnded) {
        return;
    }
    if (error == BMXErrorCode_NoError) {
        BOOL hasVideo = [stream getMEnableVideo];
        [_videoCallView showVideo:hasVideo];
        RTCMTLVideoView *remoteVideoView = (RTCMTLVideoView *)_videoCallView.remoteVideoView;
        if (!hasVideo) {
            [remoteVideoView renderFrame:nil];
            return;
        }

        BMXVideoCanvas *canvas = [[BMXVideoCanvas alloc] init];
        [canvas setMUserId:[stream getMUserId]];
        [canvas setMView:(void *)remoteVideoView];
        [canvas setMRenderMode:BMXRenderMode_Fit];
        [[RTCEngineManager engineWithType:kMaxEngine] startRemoteViewWithCanvas:canvas];
    }
}

- (void)onSubscribeWithStream:(BMXStream*)stream info:(NSString*)info error:(BMXErrorCode)error{
    if (_hasEnded) {
        return;
    }
    if (error != BMXErrorCode_NoError) {
        return;
    }
    BOOL hasVideo = [stream getMEnableVideo];
    if (hasVideo) {
        BMXVideoCanvas *canvas = [[BMXVideoCanvas alloc] init];
        [canvas setMUserId:[stream getMUserId]];
        [canvas setMView:(void*)_videoCallView.remoteVideoView];
        [canvas setMRenderMode:BMXRenderMode_Fit];
        [[RTCEngineManager engineWithType:kMaxEngine] startRemoteViewWithCanvas:canvas];
    }
    [_videoCallView setConnected:YES];
    [_videoCallView layoutSubviews];
    _ringTimes = -1;
    _pickupTimestamp = [self getTimeStamp];
    [self persistActiveCallState:@"connected"];
    [self applySpeakerOutput];
}

- (void)onLeaveRoomWithInfo:(NSString*)info roomId:(long long)roomId error:(BMXErrorCode)error reason:(NSString*)reason{
    if (_hasEnded) {
        return;
    }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (self->_hasEnded) {
            return;
        }
        if([[RTCEngineManager engineWithType:kMaxEngine] isOnCall]){
            [self hangupByMe:YES peerDrop:YES];
            self->_ringTimes = -1;
        }
    });
}

#pragma mark - CallViewDelegate

- (void)videoCallViewDidHangup:(CallView *)view {
    if (_hasEnded) {
        return;
    }
    _ringTimes = -1;
    [self hangupByMe:YES peerDrop:NO];
    if (_pickupTimestamp < 1.0) {
        [self ackMessageWithMessageId:_messageId];
    }
}

- (void)videoCallViewDidAnswer:(CallView *)view {
    if (_hasEnded || _isAnswering || _isCaller) {
        return;
    }
    _isAnswering = true;
    [self persistActiveCallState:@"ringing"];
    [self joinRoomWithUserId:_myId pin:_pin roomId:_roomId];
    [self sendPickupMessage];
}

- (void)videoCallViewDidSwitchCameras:(CallView *)view {
    if (_isSwitchingCamera) return;
    _isSwitchingCamera = YES;
    [[RTCEngineManager engineWithType:kMaxEngine] switchCamera];
    // CaptureHelper 的 stop+start 是异步的，延迟后解锁
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        self->_isSwitchingCamera = NO;
    });
}

- (bool)videoCallViewDidSwitchCamera:(CallView *)view {
    if (_isTogglingCamera) return _cameraOn;
    _isTogglingCamera = YES;
    bool result = [self switchCamera];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        self->_isTogglingCamera = NO;
    });
    return result;
}

- (bool)videoCallViewDidSwitchSoundOutputDevice:(CallView *)view {
    if (_isSwitchingSpeaker) return _speakerOn;
    return [self switchSoundOutputDevice];
}

- (bool)videoCallViewDidSwitchMic:(CallView *)view {
    _micOn = !_micOn;
    [self muteAudio:!_micOn];
    return _micOn;
}

- (bool)switchSoundOutputDevice{
    if (_isSwitchingSpeaker) return _speakerOn;
    _isSwitchingSpeaker = YES;
    _speakerOn = !_speakerOn;
    [RTCSettingsStorage setSpeakerEnabled:_speakerOn];
    __weak typeof(self) weakSelf = self;
    [self applySpeakerOutputWithCompletion:^{
        weakSelf.isSwitchingSpeaker = NO;
    }];
    return _speakerOn;
}

- (void)applySpeakerOutput {
    [self applySpeakerOutputWithCompletion:nil];
}

- (void)applySpeakerOutputWithCompletion:(void(^)(void))completion {
    AVAudioSessionPortOverride override = _speakerOn ? AVAudioSessionPortOverrideSpeaker : AVAudioSessionPortOverrideNone;
    __weak typeof(self) weakSelf = self;
    [RTCDispatcher dispatchAsyncOnType:RTCDispatcherTypeAudioSession
                                 block:^{
      typeof(self) strongSelf = weakSelf;
      RTCAudioSession *session = [RTCAudioSession sharedInstance];
      [session lockForConfiguration];
      NSError *error = nil;
      if (![session overrideOutputAudioPort:override error:&error]) {
        strongSelf.speakerOn = !strongSelf.speakerOn;
        RTCLogError(@"Error overriding output port: %@",
                    error.localizedDescription);
      }
      [session unlockForConfiguration];
      if (completion) {
          dispatch_async(dispatch_get_main_queue(), ^{
              completion();
          });
      }
    }];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    if (!self.hasEnded && !self.managesIdleTimer) {
        self.previousIdleTimerDisabled = UIApplication.sharedApplication.idleTimerDisabled;
        self.managesIdleTimer = YES;
        UIApplication.sharedApplication.idleTimerDisabled = YES;
        MAXLog(@"[RTC][IdleTimer] acquire callId=%@ previous=%d current=%d",
               self.callId, self.previousIdleTimerDisabled, UIApplication.sharedApplication.idleTimerDisabled);
    }
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    MAXLog(@"[RTC][IdleTimer] disappearing callId=%@ ended=%d managed=%d dismissing=%d moving=%d disabled=%d",
           self.callId, self.hasEnded, self.managesIdleTimer, self.isBeingDismissed,
           self.isMovingFromParentViewController, UIApplication.sharedApplication.idleTimerDisabled);
    if (self.isBeingDismissed || self.isMovingFromParentViewController || self.navigationController.isBeingDismissed) {
        [self restoreIdleTimer];
    }
}

- (void)restoreIdleTimer {
    if (!self.managesIdleTimer) {
        MAXLog(@"[RTC][IdleTimer] restore skipped callId=%@ ended=%d disabled=%d",
               self.callId, self.hasEnded, UIApplication.sharedApplication.idleTimerDisabled);
        return;
    }
    BOOL before = UIApplication.sharedApplication.idleTimerDisabled;
    UIApplication.sharedApplication.idleTimerDisabled = self.previousIdleTimerDisabled;
    self.managesIdleTimer = NO;
    MAXLog(@"[RTC][IdleTimer] restored callId=%@ ended=%d before=%d expected=%d after=%d",
           self.callId, self.hasEnded, before, self.previousIdleTimerDisabled,
           UIApplication.sharedApplication.idleTimerDisabled);
}

- (void)dealloc {
    if (_managesIdleTimer) {
        BOOL previousValue = _previousIdleTimerDisabled;
        if (NSThread.isMainThread) {
            UIApplication.sharedApplication.idleTimerDisabled = previousValue;
        } else {
            dispatch_async(dispatch_get_main_queue(), ^{
                UIApplication.sharedApplication.idleTimerDisabled = previousValue;
            });
        }
    }
}

- (void)viewDidLoad {
    [super viewDidLoad];
    if (_hasVideo) {
        BMXVideoCanvas *canvas = [[BMXVideoCanvas alloc] init];
        [canvas setMView:(void*)_videoCallView.localVideoView];
        [canvas setMRenderMode:BMXRenderMode_Fill];
        [[RTCEngineManager engineWithType:kMaxEngine] startPreviewWithCanvas:canvas];
    }
}
@end

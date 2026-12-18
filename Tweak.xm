// DYYYApiDownload - 接口解析下载（单独提取版）
// 长按面板逻辑与解析接口字段处理提取自 huami1314/DYYY 3.0（MIT，见 LICENSE）
// https://github.com/huami1314/DYYY
#import <UIKit/UIKit.h>
#import <Photos/Photos.h>
#import <objc/runtime.h>

static NSString *const kApiKey = @"DYYYInterfaceDownload";
static NSString *const kDefaultApi = @"https://parse.lxin.us.ci/?quality=origin&url=";

@interface AWELongPressPanelBaseViewModel : NSObject
@property(nonatomic, copy) NSString *describeString;
@property(nonatomic, assign) NSInteger actionType;
@property(nonatomic, copy) NSString *duxIconName;
@property(nonatomic, copy) void (^action)(void);
@property(nonatomic, strong) id awemeModel;
@end

@interface AWELongPressPanelViewGroupModel : NSObject
@property(nonatomic) unsigned long long groupType;
@property(nonatomic) NSArray *groupArr;
@property(nonatomic) BOOL isModern;
@property(nonatomic) BOOL isDYYYCustomGroup;
@end

@interface AWELongPressPanelManager : NSObject
+ (instancetype)shareInstance;
- (void)dismissWithAnimation:(BOOL)animated completion:(void (^)(void))completion;
@end

@interface AWELongPressPanelTableViewController : UIViewController
@property(nonatomic, strong) id awemeModel;
@end

@interface AWEModernLongPressPanelTableViewController : UIViewController
@property(nonatomic, strong) id awemeModel;
@end

@interface AWEModernLongPressHorizontalSettingCell : UITableViewCell
@property(nonatomic, strong) UICollectionView *collectionView;
@property(nonatomic, strong) NSArray *dataArray;
@property(nonatomic, strong) AWELongPressPanelViewGroupModel *longPressViewGroupModel;
@end

@interface AWEModernLongPressInteractiveCell : UITableViewCell
@property(nonatomic, strong) UICollectionView *collectionView;
@property(nonatomic, strong) NSArray *dataArray;
@property(nonatomic, strong) AWELongPressPanelViewGroupModel *longPressViewGroupModel;
@end

static NSString *DYYYApiURL(void) {
    NSString *api = [[NSUserDefaults standardUserDefaults] stringForKey:kApiKey];
    return api.length > 0 ? api : kDefaultApi;
}

static UIViewController *DYYYTopVC(void) {
    UIWindow *win = nil;
    for (UIWindowScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (scene.activationState == UISceneActivationStateForegroundActive) {
            for (UIWindow *w in scene.windows) if (w.isKeyWindow) win = w;
        }
    }
    if (!win) win = UIApplication.sharedApplication.windows.firstObject;
    UIViewController *vc = win.rootViewController;
    while (vc.presentedViewController) vc = vc.presentedViewController;
    return vc;
}

// 顶部卡片提示样式参考 HierarchThurs/DYKiller 的 DKMediaSaveHUD/DKPrompt（MIT，见 LICENSE）
@interface DYYYHUD : UIView
@property(nonatomic, copy) dispatch_block_t cancelBlock;
@property(nonatomic, assign) BOOL finished;
@property(nonatomic, assign) BOOL suppressResult;
+ (instancetype)showProgress:(NSString *)title cancel:(dispatch_block_t)cancel;
+ (void)showResultSuccess:(NSString *)title;
+ (void)showResultFailure:(NSString *)title;
- (void)updateTitle:(NSString *)title fraction:(double)fraction;
- (void)finishSuccess:(NSString *)title;
- (void)finishFailure:(NSString *)title;
- (void)finishCancelled;
- (void)dismissSilently;
@end

typedef NS_ENUM(NSInteger, DYYYHUDTone) { DYYYHUDToneProcessing, DYYYHUDToneSuccess, DYYYHUDToneFailure, DYYYHUDToneCancelled };
static UIColor *DYYYHex(uint32_t hex, CGFloat a){return [UIColor colorWithRed:((hex>>16)&255)/255.0 green:((hex>>8)&255)/255.0 blue:(hex&255)/255.0 alpha:a];}
@implementation DYYYHUD {
    UIVisualEffectView *_material;
    DYYYHUDTone _tone;
    UIView *_iconBg;
    UIImageView *_iconView;
    UILabel *_titleLabel;
    UILabel *_subtitleLabel;
    UIView *_track;
    UIView *_fill;
}
+ (UIWindow *)keyWin {
    for (UIWindowScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (scene.activationState == UISceneActivationStateForegroundActive) {
            for (UIWindow *w in scene.windows) if (w.isKeyWindow) return w;
        }
    }
    return UIApplication.sharedApplication.windows.firstObject;
}
- (instancetype)init {
    UIWindow *win = [DYYYHUD keyWin];
    // 尺寸严格照抄 DYKiller DKPromptView：宽 desired=208（文字宽+32，最大288），圆角21，
    // 图标井27x27 圆角13.5，glyph 13pt semibold，标题13 semibold 行高18，副标题11 行高15，
    // 上内边距12 下11 间距5，进度条宽 min(128,文字宽) 高3 圆角1.5，距顶为窗口高16.5%
    CGFloat cardW = 208;
    CGFloat top = round(win.bounds.size.height * 0.165);
    if ((self = [super initWithFrame:CGRectMake(round((win.bounds.size.width - cardW) / 2), top, cardW, 96)])) {
        // 深浅自适应照 DYKiller DKPromptView：systemThickMaterial 毛玻璃 + overrideUserInterfaceStyle，
        // 样式取 windowScene.traitCollection，未指定取 window.traitCollection，再未指定默认 Light
        _material = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemThickMaterial]];
        _material.frame = self.bounds;
        _material.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        _material.layer.cornerRadius = 21;
        _material.layer.cornerCurve = kCACornerCurveContinuous;
        _material.clipsToBounds = YES;
        _material.userInteractionEnabled = NO;
        [self addSubview:_material];
        self.layer.cornerRadius = 21;
        self.layer.shadowColor = UIColor.blackColor.CGColor;
        self.layer.shadowRadius = 14;
        self.layer.shadowOffset = CGSizeMake(0, 12);
        _iconBg = [[UIView alloc] initWithFrame:CGRectMake(round((cardW - 27) / 2), 12, 27, 27)];
        _iconBg.layer.cornerRadius = 13.5;
        [self addSubview:_iconBg];
        _iconView = [[UIImageView alloc] initWithFrame:_iconBg.bounds];
        _iconView.contentMode = UIViewContentModeCenter;
        [_iconBg addSubview:_iconView];
        _titleLabel = [[UILabel alloc] initWithFrame:CGRectMake(16, 44, cardW - 32, 18)];
        _titleLabel.font = [UIFont systemFontOfSize:13 weight:UIFontWeightSemibold];
        _titleLabel.textAlignment = NSTextAlignmentCenter;
        [self addSubview:_titleLabel];
        _subtitleLabel = [[UILabel alloc] initWithFrame:CGRectMake(16, 62, cardW - 32, 15)];
        _subtitleLabel.font = [UIFont systemFontOfSize:11];
        _subtitleLabel.textAlignment = NSTextAlignmentCenter;
        [self addSubview:_subtitleLabel];
        CGFloat trackW = MIN(128, cardW - 32);
        _track = [[UIView alloc] initWithFrame:CGRectMake(round((cardW - trackW) / 2), 82, trackW, 3)];
        _track.layer.cornerRadius = 1.5;
        _track.clipsToBounds = YES;
        [self addSubview:_track];
        _fill = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 0, 3)];
        _fill.backgroundColor = DYYYHex(0x0A84FF, 1);
        _fill.layer.cornerRadius = 1.5;
        [_track addSubview:_fill];
        [self addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(tapped)]];
    }
    return self;
}
- (UIUserInterfaceStyle)currentStyle {
    UIWindow *win = [DYYYHUD keyWin];
    UIUserInterfaceStyle style = win.windowScene.traitCollection.userInterfaceStyle;
    if (style == UIUserInterfaceStyleUnspecified) style = win.traitCollection.userInterfaceStyle;
    if (style == UIUserInterfaceStyleUnspecified) style = UIUserInterfaceStyleLight;
    return style;
}
// 配色原样照抄 DYKiller DKPromptView dk_applyColors（light+dark 两套）
- (void)applyColors {
    UIUserInterfaceStyle style = [self currentStyle];
    _material.overrideUserInterfaceStyle = style;
    BOOL lightInk = style == UIUserInterfaceStyleDark;
    uint32_t well = 0x0A84FF, glyph = lightInk ? 0x62B5FF : 0x087BEA;
    CGFloat wellAlpha = lightInk ? 0.22 : 0.14;
    switch (_tone) {
        case DYYYHUDToneSuccess: well = 0x30D158; glyph = lightInk ? 0x63E58B : 0x1DAD4D; wellAlpha = lightInk ? 0.22 : 0.16; break;
        case DYYYHUDToneFailure: well = 0xFF453A; glyph = lightInk ? 0xFF8A83 : 0xD92D25; break;
        case DYYYHUDToneCancelled: well = 0x787880; glyph = lightInk ? 0xB8B9C1 : 0x686A73; wellAlpha = lightInk ? 0.25 : 0.16; break;
        case DYYYHUDToneProcessing: break;
    }
    _iconBg.backgroundColor = DYYYHex(well, wellAlpha);
    _iconView.tintColor = DYYYHex(glyph, 1);
    _titleLabel.textColor = lightInk ? [UIColor colorWithWhite:1 alpha:0.94] : DYYYHex(0x17181D, 1);
    _subtitleLabel.textColor = lightInk ? [UIColor colorWithWhite:1 alpha:0.56] : DYYYHex(0x161823, 0.58);
    _track.backgroundColor = lightInk ? [UIColor colorWithWhite:1 alpha:0.16] : DYYYHex(0x161823, 0.14);
    self.layer.shadowOpacity = style == UIUserInterfaceStyleDark ? 0.34 : 0.16;
}
- (void)traitCollectionDidChange:(UITraitCollection *)previous {
    [super traitCollectionDidChange:previous];
    if (previous.userInterfaceStyle != self.traitCollection.userInterfaceStyle) [self applyColors];
}
- (void)relayoutForTitle:(NSString *)title subtitle:(NSString *)subtitle hasTrack:(BOOL)hasTrack {
    UIWindow *win = [DYYYHUD keyWin];
    CGFloat desired = 208;
    UIFont *tf = [UIFont systemFontOfSize:13 weight:UIFontWeightSemibold];
    UIFont *sf = [UIFont systemFontOfSize:11];
    if (title.length) desired = MAX(desired, ceil([title sizeWithAttributes:@{NSFontAttributeName: tf}].width) + 32);
    if (subtitle.length) desired = MAX(desired, ceil([subtitle sizeWithAttributes:@{NSFontAttributeName: sf}].width) + 32);
    CGFloat avail = MAX(1, win.bounds.size.width - win.safeAreaInsets.left - win.safeAreaInsets.right - 56);
    CGFloat cardW = MIN(avail, MIN(288, desired));
    CGFloat y = 12 + 27 + 5;
    _iconBg.frame = CGRectMake(round((cardW - 27) / 2), 12, 27, 27);
    _titleLabel.frame = CGRectMake(16, y, cardW - 32, 18); y += 18;
    _subtitleLabel.hidden = subtitle.length == 0;
    if (subtitle.length) { _subtitleLabel.frame = CGRectMake(16, y, cardW - 32, 15); y += 15; }
    _track.hidden = !hasTrack;
    if (hasTrack) {
        y += 5;
        CGFloat trackW = MIN(128, cardW - 32);
        CGFloat frac = _track.bounds.size.width > 0 ? _fill.frame.size.width / _track.bounds.size.width : 0;
        _track.frame = CGRectMake(round((cardW - trackW) / 2), y, trackW, 3);
        CGRect fr = _fill.frame; fr.size.width = trackW * frac; _fill.frame = fr;
        y += 3;
    }
    CGFloat h = y + 11;
    CGFloat top = round(win.bounds.size.height * 0.165);
    self.frame = CGRectMake(round((win.bounds.size.width - cardW) / 2), top, cardW, h);
}
- (void)tapped { if (!self.finished && self.cancelBlock) self.cancelBlock(); }
// 不确定进度：照 DYKiller DKPromptView，fill 宽为 track 的 32%，1 秒从 -fillW 滑到 trackW 无限循环
- (void)startIndeterminate {
    dispatch_async(dispatch_get_main_queue(), ^{
      if (self.finished) return;
      CGFloat trackW = self->_track.bounds.size.width;
      CGRect fr = self->_fill.frame; fr.origin.x = 0; fr.size.width = trackW * 0.32; self->_fill.frame = fr;
      [self->_fill.layer removeAnimationForKey:@"DYYYIndeterminate"];
      CABasicAnimation *anim = [CABasicAnimation animationWithKeyPath:@"transform.translation.x"];
      anim.fromValue = @(-fr.size.width);
      anim.toValue = @(trackW);
      anim.duration = 1.0;
      anim.repeatCount = HUGE_VALF;
      [self->_fill.layer addAnimation:anim forKey:@"DYYYIndeterminate"];
    });
}
- (void)stopIndeterminate {
    [self->_fill.layer removeAnimationForKey:@"DYYYIndeterminate"];
    self->_fill.layer.transform = CATransform3DIdentity;
}
- (void)setIcon:(NSString *)name tone:(DYYYHUDTone)tone {
    _tone = tone;
    _iconView.image = [UIImage systemImageNamed:name
        withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:13 weight:UIImageSymbolWeightSemibold]];
    [self applyColors];
}
- (void)present {
    UIWindow *win = [DYYYHUD keyWin];
    if (!win) return;
    self.alpha = 0;
    self.transform = CGAffineTransformMakeTranslation(0, -16);
    [self applyColors];
    [win addSubview:self];
    [UIView animateWithDuration:0.32 delay:0 usingSpringWithDamping:0.85 initialSpringVelocity:0.4 options:0
        animations:^{ self.alpha = 1; self.transform = CGAffineTransformIdentity; } completion:nil];
}
- (void)autoDismiss {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
      [UIView animateWithDuration:0.3 animations:^{ self.alpha = 0; self.transform = CGAffineTransformMakeTranslation(0, -12); }
          completion:^(BOOL f) { [self removeFromSuperview]; }];
    });
}
+ (instancetype)showProgress:(NSString *)title cancel:(dispatch_block_t)cancel {
    __block DYYYHUD *hud = nil;
    dispatch_block_t make = ^{
      hud = [[DYYYHUD alloc] init];
      hud.cancelBlock = cancel;
      [hud setIcon:@"arrow.down.to.line" tone:DYYYHUDToneProcessing];
      hud->_titleLabel.text = title;
      hud->_subtitleLabel.text = @"点击取消";
      [hud relayoutForTitle:title subtitle:@"点击取消" hasTrack:YES];
      [hud present];
      [hud startIndeterminate];
    };
    if (NSThread.isMainThread) make(); else dispatch_sync(dispatch_get_main_queue(), make);
    return hud;
}
- (void)updateTitle:(NSString *)title fraction:(double)fraction {
    dispatch_async(dispatch_get_main_queue(), ^{
      if (self.finished) return;
      [self stopIndeterminate];
      if (title) self->_titleLabel.text = title;
      double f = MAX(0.02, MIN(1.0, fraction));
      [UIView animateWithDuration:0.2 animations:^{
        CGRect r = self->_fill.frame;
        r.size.width = self->_track.bounds.size.width * f;
        self->_fill.frame = r;
      }];
    });
}
- (void)finishWithIcon:(NSString *)icon tone:(DYYYHUDTone)tone title:(NSString *)title {
    dispatch_async(dispatch_get_main_queue(), ^{
      if (self.finished) return;
      self.finished = YES;
      self.cancelBlock = nil;
      [self stopIndeterminate];
      [self setIcon:icon tone:tone];
      self->_titleLabel.text = title;
      self->_subtitleLabel.text = nil;
      [UIView animateWithDuration:0.25 animations:^{ [self relayoutForTitle:title subtitle:nil hasTrack:NO]; }];
      if (!self.superview) [self present];
      [self autoDismiss];
    });
}
- (void)finishSuccess:(NSString *)title {
    if (self.suppressResult) return;
    dispatch_async(dispatch_get_main_queue(), ^{
      [[UINotificationFeedbackGenerator new] notificationOccurred:UINotificationFeedbackTypeSuccess];
    });
    [self finishWithIcon:@"checkmark" tone:DYYYHUDToneSuccess title:title];
}
- (void)finishFailure:(NSString *)title {
    dispatch_async(dispatch_get_main_queue(), ^{
      [[UINotificationFeedbackGenerator new] notificationOccurred:UINotificationFeedbackTypeError];
    });
    [self finishWithIcon:@"exclamationmark" tone:DYYYHUDToneFailure title:title];
}
- (void)finishCancelled {
    [self finishWithIcon:@"xmark" tone:DYYYHUDToneCancelled title:@"已取消"];
}
- (void)dismissSilently {
    dispatch_async(dispatch_get_main_queue(), ^{
      self.finished = YES;
      [self removeFromSuperview];
    });
}
+ (void)showResultSuccess:(NSString *)title {
    DYYYHUD *hud = [[DYYYHUD alloc] init];
    dispatch_async(dispatch_get_main_queue(), ^{ [hud present]; [hud finishSuccess:title]; });
}
+ (void)showResultFailure:(NSString *)title {
    DYYYHUD *hud = [[DYYYHUD alloc] init];
    dispatch_async(dispatch_get_main_queue(), ^{ [hud present]; [hud finishFailure:title]; });
}
@end

@interface DYYYDownloader : NSObject <NSURLSessionDownloadDelegate>
@property(nonatomic, strong) NSURLSession *session;
@property(nonatomic, strong) NSURLSessionDownloadTask *task;
@property(nonatomic, strong) DYYYHUD *hud;
@property(nonatomic, strong) NSURL *url;
@property(nonatomic, assign) BOOL isVideo;
@property(nonatomic, copy) NSString *title;
@property(nonatomic, copy) void (^completion)(BOOL success);
@end

static NSMutableSet *DYYYActiveDownloaders(void) {
    static NSMutableSet *set;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ set = [NSMutableSet set]; });
    return set;
}

@implementation DYYYDownloader
- (void)start {
    [DYYYActiveDownloaders() addObject:self];
    __weak typeof(self) weak = self;
    self.hud.cancelBlock = ^{ [weak.task cancel]; };
    NSURLSessionConfiguration *cfg = [NSURLSessionConfiguration defaultSessionConfiguration];
    self.session = [NSURLSession sessionWithConfiguration:cfg delegate:self delegateQueue:nil];
    self.task = [self.session downloadTaskWithURL:self.url];
    [self.task resume];
}
- (void)done:(BOOL)success {
    [self.session finishTasksAndInvalidate];
    if (self.completion) self.completion(success);
    [DYYYActiveDownloaders() removeObject:self];
}
- (void)URLSession:(NSURLSession *)session downloadTask:(NSURLSessionDownloadTask *)task
    didWriteData:(int64_t)bytesWritten totalBytesWritten:(int64_t)total
    totalBytesExpectedToWrite:(int64_t)expected {
    double f = expected > 0 ? (double)total / (double)expected : 0.05;
    [self.hud updateTitle:self.title fraction:f];
}
- (void)URLSession:(NSURLSession *)session downloadTask:(NSURLSessionDownloadTask *)task
    didFinishDownloadingToURL:(NSURL *)location {
    NSString *ext = self.isVideo ? @"mp4" : (self.url.pathExtension.length ? self.url.pathExtension : @"jpg");
    NSURL *dest = [NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:
        [NSString stringWithFormat:@"dyyy_%@.%@", NSUUID.UUID.UUIDString, ext]]];
    [[NSFileManager defaultManager] moveItemAtURL:location toURL:dest error:nil];
    BOOL isVideo = self.isVideo;
    [PHPhotoLibrary requestAuthorizationForAccessLevel:PHAccessLevelAddOnly handler:^(PHAuthorizationStatus status) {
      if (status != PHAuthorizationStatusAuthorized && status != PHAuthorizationStatusLimited) {
          [self.hud finishFailure:@"没有相册权限"];
          [self done:NO];
          return;
      }
      [[PHPhotoLibrary sharedPhotoLibrary] performChanges:^{
        if (isVideo) [PHAssetChangeRequest creationRequestForAssetFromVideoAtFileURL:dest];
        else [PHAssetChangeRequest creationRequestForAssetFromImageAtFileURL:dest];
      } completionHandler:^(BOOL success, NSError *err) {
        if (success) [self.hud finishSuccess:@"已保存到相册"];
        else [self.hud finishFailure:@"保存失败"];
        [self done:success];
      }];
    }];
}
- (void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task didCompleteWithError:(NSError *)error {
    if (!error) return;
    if (error.code == NSURLErrorCancelled) [self.hud finishCancelled];
    else [self.hud finishFailure:@"下载失败"];
    [self done:NO];
}
@end

static void DYYYSaveToPhotos(NSURL *url, BOOL isVideo, DYYYHUD *hud, NSString *title, void (^completion)(BOOL)) {
    if (!hud) hud = [DYYYHUD showProgress:@"正在保存" cancel:nil];
    [hud updateTitle:title ?: @"正在保存" fraction:0.02];
    DYYYDownloader *dl = [[DYYYDownloader alloc] init];
    dl.hud = hud;
    dl.url = url;
    dl.isVideo = isVideo;
    dl.title = title ?: @"正在保存";
    dl.completion = completion;
    [dl start];
}

static void DYYYSaveImages(NSArray<NSString *> *urls, NSUInteger idx, DYYYHUD *hud) {
    if (idx >= urls.count) return;
    NSString *title = urls.count > 1
        ? [NSString stringWithFormat:@"正在保存 %lu/%lu", (unsigned long)idx + 1, (unsigned long)urls.count]
        : @"正在保存";
    hud.suppressResult = (idx + 1 < urls.count);
    DYYYSaveToPhotos([NSURL URLWithString:urls[idx]], NO, hud, title, ^(BOOL success) {
      if (success && idx + 1 < urls.count) DYYYSaveImages(urls, idx + 1, hud);
    });
}

static void DYYYHandleData(NSDictionary *data, DYYYHUD *hud) {
    // 字段处理同 huami DYYYManager handleVideoData:
    NSArray *videoList = data[@"video_list"];
    if ([videoList isKindOfClass:NSArray.class] && videoList.count > 0) {
        NSMutableArray *opts = [NSMutableArray array];
        for (NSDictionary *v in videoList) if ([v isKindOfClass:NSDictionary.class] && [v[@"url"] length]) [opts addObject:v];
        if (opts.count == 1) { DYYYSaveToPhotos([NSURL URLWithString:opts[0][@"url"]], YES, hud, @"正在保存", nil); return; }
        if (opts.count > 1) {
            [hud dismissSilently];
            dispatch_async(dispatch_get_main_queue(), ^{
              UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"选择清晰度" message:nil preferredStyle:UIAlertControllerStyleActionSheet];
              for (NSDictionary *v in opts) {
                  NSString *title = [v[@"level"] length] ? v[@"level"] : @"下载视频";
                  NSString *u = v[@"url"];
                  [sheet addAction:[UIAlertAction actionWithTitle:title style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
                    DYYYSaveToPhotos([NSURL URLWithString:u], YES, nil, @"正在保存", nil);
                  }]];
              }
              [sheet addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
              UIViewController *vc = DYYYTopVC();
              sheet.popoverPresentationController.sourceView = vc.view;
              sheet.popoverPresentationController.sourceRect = CGRectMake(vc.view.bounds.size.width/2, vc.view.bounds.size.height/2, 1, 1);
              [vc presentViewController:sheet animated:YES completion:nil];
            });
            return;
        }
    }
    NSString *videoURL = nil;
    for (NSString *k in @[@"url", @"video", @"video_url"]) if ([data[k] isKindOfClass:NSString.class] && [data[k] length]) { videoURL = data[k]; break; }
    if (!videoURL && [data[@"videos"] isKindOfClass:NSArray.class] && [data[@"videos"] count]) {
        id first = data[@"videos"][0];
        if ([first isKindOfClass:NSString.class]) videoURL = first;
        else if ([first isKindOfClass:NSDictionary.class]) videoURL = first[@"url"];
    }
    if (videoURL.length) { DYYYSaveToPhotos([NSURL URLWithString:videoURL], YES, hud, @"正在保存", nil); return; }
    NSMutableArray *images = [NSMutableArray array];
    if ([data[@"images"] isKindOfClass:NSArray.class]) [images addObjectsFromArray:data[@"images"]];
    if ([data[@"img"] isKindOfClass:NSArray.class]) [images addObjectsFromArray:data[@"img"]];
    NSMutableArray<NSString *> *urls = [NSMutableArray array];
    for (id img in images) {
        NSString *u = [img isKindOfClass:NSString.class] ? img : ([img isKindOfClass:NSDictionary.class] ? img[@"url"] : nil);
        if (u.length) [urls addObject:u];
    }
    if (urls.count == 0) { [hud finishFailure:@"没有可下载的资源"]; return; }
    DYYYSaveImages(urls, 0, hud);
}

static void DYYYParseAndDownload(NSString *shareLink) {
    if (shareLink.length == 0) { [DYYYHUD showResultFailure:@"无法获取分享链接"]; return; }
    NSString *api = DYYYApiURL();
    NSString *full = [api stringByAppendingString:[shareLink stringByAddingPercentEncodingWithAllowedCharacters:NSCharacterSet.URLQueryAllowedCharacterSet]];
    NSURL *url = [NSURL URLWithString:full];
    if (!url) { [DYYYHUD showResultFailure:@"接口地址无效"]; return; }
    __block NSURLSessionDataTask *task = nil;
    DYYYHUD *hud = [DYYYHUD showProgress:@"正在解析" cancel:^{ [task cancel]; }];
    task = [[NSURLSession sharedSession] dataTaskWithURL:url completionHandler:^(NSData *data, NSURLResponse *resp, NSError *error) {
      dispatch_async(dispatch_get_main_queue(), ^{
        if (error) {
            if (error.code == NSURLErrorCancelled) [hud finishCancelled];
            else [hud finishFailure:@"接口请求失败"];
            return;
        }
        NSError *je;
        NSDictionary *json = [NSJSONSerialization JSONObjectWithData:data options:0 error:&je];
        if (je || ![json isKindOfClass:NSDictionary.class]) { [hud finishFailure:@"解析返回数据失败"]; return; }
        NSInteger code = [json[@"code"] integerValue];
        if (code != 0 && code != 200) { [hud finishFailure:@"接口返回错误"]; return; }
        NSDictionary *d = json[@"data"];
        if (![d isKindOfClass:NSDictionary.class]) { [hud finishFailure:@"接口返回数据为空"]; return; }
        DYYYHandleData(d, hud);
      });
    }];
    [task resume];
}

static void DYYYShowApiSettings(void) {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.45 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
      UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"解析接口设置"
          message:@"填入解析接口地址，以 url= 结尾，分享链接会自动拼在后面。清空保存则恢复默认接口。"
          preferredStyle:UIAlertControllerStyleAlert];
      [alert addTextFieldWithConfigurationHandler:^(UITextField *tf) {
        tf.text = DYYYApiURL();
        tf.placeholder = kDefaultApi;
        tf.keyboardType = UIKeyboardTypeURL;
        tf.autocapitalizationType = UITextAutocapitalizationTypeNone;
        tf.autocorrectionType = UITextAutocorrectionTypeNo;
        tf.clearButtonMode = UITextFieldViewModeWhileEditing;
      }];
      [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
      [alert addAction:[UIAlertAction actionWithTitle:@"恢复默认" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *a) {
        [[NSUserDefaults standardUserDefaults] removeObjectForKey:kApiKey];
        [DYYYHUD showResultSuccess:@"已恢复默认接口"];
      }]];
      [alert addAction:[UIAlertAction actionWithTitle:@"保存" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        NSString *text = [alert.textFields.firstObject.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        if (text.length == 0) [[NSUserDefaults standardUserDefaults] removeObjectForKey:kApiKey];
        else [[NSUserDefaults standardUserDefaults] setObject:text forKey:kApiKey];
        [[NSUserDefaults standardUserDefaults] synchronize];
        [DYYYHUD showResultSuccess:@"接口已保存"];
      }]];
      [DYYYTopVC() presentViewController:alert animated:YES completion:nil];
    });
}

static NSArray *DYYYCustomItems(id awemeModel) {
    NSMutableArray *items = [NSMutableArray array];
    Class vmClass = NSClassFromString(@"AWELongPressPanelBaseViewModel");
    if (!vmClass) return items;

    AWELongPressPanelBaseViewModel *download = [[vmClass alloc] init];
    download.awemeModel = awemeModel;
    download.actionType = 673;
    download.duxIconName = @"ic_cloudarrowdown_outlined_20";
    download.describeString = @"接口解析下载";
    download.action = ^{
      NSString *shareLink = nil;
      @try { shareLink = [awemeModel valueForKey:@"shareURL"]; } @catch (NSException *e) {}
      [[NSClassFromString(@"AWELongPressPanelManager") shareInstance] dismissWithAnimation:YES completion:nil];
      DYYYParseAndDownload(shareLink);
    };
    [items addObject:download];

    AWELongPressPanelBaseViewModel *settings = [[vmClass alloc] init];
    settings.awemeModel = awemeModel;
    settings.actionType = 674;
    settings.duxIconName = @"ic_gear_outlined_20";
    settings.describeString = @"解析接口设置";
    settings.action = ^{
      [[NSClassFromString(@"AWELongPressPanelManager") shareInstance] dismissWithAnimation:YES completion:nil];
      DYYYShowApiSettings();
    };
    [items addObject:settings];
    return items;
}

%hook AWELongPressPanelViewGroupModel
%property(nonatomic, assign) BOOL isDYYYCustomGroup;
%end

// Modern 风格长按面板（新版 UI，同 huami DYYYLongPressPanel.xm）
%hook AWEModernLongPressPanelTableViewController
- (NSArray *)dataArray {
    NSArray *original = %orig ?: @[];
    NSArray *items = DYYYCustomItems(self.awemeModel);
    if (items.count == 0) return original;
    AWELongPressPanelViewGroupModel *group = [[NSClassFromString(@"AWELongPressPanelViewGroupModel") alloc] init];
    group.isDYYYCustomGroup = YES;
    group.groupType = 11;
    group.isModern = YES;
    group.groupArr = items;
    return [@[group] arrayByAddingObjectsFromArray:original];
}
%end

%hook AWEModernLongPressHorizontalSettingCell
- (CGSize)collectionView:(UICollectionView *)collectionView layout:(UICollectionViewLayout *)layout sizeForItemAtIndexPath:(NSIndexPath *)indexPath {
    if (self.longPressViewGroupModel && self.longPressViewGroupModel.isDYYYCustomGroup && self.dataArray.count > 0) {
        return CGSizeMake(collectionView.bounds.size.width / self.dataArray.count, 73);
    }
    return %orig;
}
%end

%hook AWEModernLongPressInteractiveCell
- (CGSize)collectionView:(UICollectionView *)collectionView layout:(UICollectionViewLayout *)layout sizeForItemAtIndexPath:(NSIndexPath *)indexPath {
    if (self.longPressViewGroupModel && self.longPressViewGroupModel.isDYYYCustomGroup && self.dataArray.count > 0) {
        CGFloat w = collectionView.bounds.size.width - 12 * (self.dataArray.count - 1);
        return CGSizeMake(w / self.dataArray.count, 73);
    }
    return %orig;
}
%end

// 经典风格长按面板
%hook AWELongPressPanelTableViewController
- (NSArray *)dataArray {
    NSArray *original = %orig ?: @[];
    NSArray *items = DYYYCustomItems(self.awemeModel);
    if (items.count == 0) return original;
    AWELongPressPanelViewGroupModel *group = [[NSClassFromString(@"AWELongPressPanelViewGroupModel") alloc] init];
    group.groupType = 0;
    group.groupArr = items;
    NSMutableArray *result = [original mutableCopy];
    [result insertObject:group atIndex:0];
    return [result copy];
}
%end

// DYYYApiDownload - 接口解析下载（单独提取版）
// 长按面板逻辑与解析接口字段处理提取自 huami1314/DYYY 3.0（MIT，见 LICENSE）
// https://github.com/huami1314/DYYY
#import <UIKit/UIKit.h>
#import <Photos/Photos.h>
#import <AVFoundation/AVFoundation.h>
#import <objc/runtime.h>

static NSString *const kApiKey = @"DYYYInterfaceDownload";
static NSString *const kDefaultApi = @"https://parse.lxin.us.ci/?quality=origin&url=";
// 提示面板材质三档照 DYKiller DKMakeGlassChoice：开关键+清透键两个 BOOL，默认清透玻璃
static NSString *const kGlassKey = @"DYYYApiDownloadGlass";
static NSString *const kGlassClearKey = @"DYYYApiDownloadGlassClear";
typedef NS_ENUM(NSInteger, DYYYMaterial) { DYYYMaterialBlur, DYYYMaterialRegular, DYYYMaterialClear };
static BOOL DYYYGlassOSAvailable(void) {
    if (@available(iOS 26.0, *)) return NSClassFromString(@"UIGlassEffect") != nil;
    return NO;
}
static DYYYMaterial DYYYCurrentMaterial(void) {
    NSUserDefaults *d = NSUserDefaults.standardUserDefaults;
    if (!DYYYGlassOSAvailable()) return DYYYMaterialBlur;
    if (![d objectForKey:kGlassKey]) return DYYYMaterialClear; // 未设置默认清透玻璃
    if (![d boolForKey:kGlassKey]) return DYYYMaterialBlur;
    return [d boolForKey:kGlassClearKey] ? DYYYMaterialClear : DYYYMaterialRegular;
}
static NSString *DYYYMaterialName(DYYYMaterial m) {
    return m == DYYYMaterialClear ? @"清透玻璃" : (m == DYYYMaterialRegular ? @"模糊玻璃" : @"关闭");
}
// 玻璃视图照 DYKiller DKGlassFlexView：flex 触摸源指向真正接收触摸的卡片
@interface UIView (DYYYFlexPrivate)
- (UIView *)_flexInteractionGestureView;
@end
@interface DYYYGlassFlexView : UIVisualEffectView
@property(nonatomic, weak) UIView *flexSourceView;
@end
@implementation DYYYGlassFlexView
- (UIView *)_flexInteractionGestureView {
    UIView *source = self.flexSourceView;
    if (source && source.window) return source;
    return [super _flexInteractionGestureView];
}
@end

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

// 视频大小/分辨率显示：接口 data 的 width/height 是预览尺寸（如 540 宽）不是原画实际分辨率，不能用；
// 分辨率以 AVURLAsset 视频轨 naturalSize 为准（直链并行探测，下载完本地文件再校正）。
// 大小用十进制 MB 与 iOS 相册一致；接口 size 仅作下载前预估，之后以 Content-Length/本地实际字节为准
static NSString *DYYYFormatBytes(int64_t bytes) {
    if (bytes <= 0) return nil;
    if (bytes < 1000000) return [NSString stringWithFormat:@"%.0f KB", bytes / 1000.0];
    return [NSString stringWithFormat:@"%.1f MB", bytes / 1000000.0];
}
static NSString *DYYYResolutionLabel(NSInteger w, NSInteger h) {
    if (w <= 0 || h <= 0) return nil;
    NSInteger shortEdge = MIN(w, h);
    if (shortEdge >= 2160) return @"4K";
    if (shortEdge >= 1440) return @"2K";
    if (shortEdge >= 1080) return @"1080p";
    if (shortEdge >= 720) return @"720p";
    if (shortEdge >= 540) return @"540p";
    if (shortEdge >= 480) return @"480p";
    return [NSString stringWithFormat:@"%ld×%ld", (long)w, (long)h];
}
static int64_t DYYYIntValue(id v) {
    if ([v isKindOfClass:NSNumber.class]) return [v longLongValue];
    if ([v isKindOfClass:NSString.class]) return [v longLongValue];
    return 0;
}
// 从解析结果字典只取大小预估（字节）；width/height 是预览尺寸，不取
static void DYYYMetaFromDict(NSDictionary *d, NSString **resOut, int64_t *sizeOut) {
    (void)resOut;
    if (![d isKindOfClass:NSDictionary.class]) return;
    if (sizeOut && *sizeOut <= 0) *sizeOut = DYYYIntValue(d[@"size"]);
}
// 从 AVURLAsset 视频轨读实际分辨率标注，读不到返回 nil
static NSString *DYYYResLabelFromAsset(AVURLAsset *asset) {
    AVAssetTrack *track = [asset tracksWithMediaType:AVMediaTypeVideo].firstObject;
    if (!track) return nil;
    CGSize s = CGSizeApplyAffineTransform(track.naturalSize, track.preferredTransform);
    return DYYYResolutionLabel((NSInteger)llround(fabs(s.width)), (NSInteger)llround(fabs(s.height)));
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
- (void)updateTitle:(NSString *)title subtitle:(NSString *)subtitle fraction:(double)fraction;
- (void)finishSuccess:(NSString *)title;
- (void)finishSuccess:(NSString *)title subtitle:(NSString *)subtitle;
- (void)finishFailure:(NSString *)title;
- (void)finishCancelled;
- (void)dismissSilently;
@end

typedef NS_ENUM(NSInteger, DYYYHUDTone) { DYYYHUDToneProcessing, DYYYHUDToneSuccess, DYYYHUDToneFailure, DYYYHUDToneCancelled };
static UIColor *DYYYHex(uint32_t hex, CGFloat a){return [UIColor colorWithRed:((hex>>16)&255)/255.0 green:((hex>>8)&255)/255.0 blue:(hex&255)/255.0 alpha:a];}
@implementation DYYYHUD {
    DYYYGlassFlexView *_material;
    UIView *_shadowView;
    DYYYMaterial _materialKind;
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
        // 材质照 DYKiller DKPromptView：shadowView 独立阴影（仅毛玻璃档显示），
        // material 为 DKGlassFlexView 等价实现，flex 触摸源指向卡片本身
        _shadowView = [[UIView alloc] initWithFrame:self.bounds];
        _shadowView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        _shadowView.userInteractionEnabled = NO;
        _shadowView.layer.shadowColor = UIColor.blackColor.CGColor;
        _shadowView.layer.shadowOffset = CGSizeMake(0, 12);
        _shadowView.layer.shadowRadius = 14;
        [self addSubview:_shadowView];
        _material = [[DYYYGlassFlexView alloc] initWithEffect:nil];
        _material.flexSourceView = self;
        _material.frame = self.bounds;
        _material.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        _material.userInteractionEnabled = NO;
        [self addSubview:_material];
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
// 材质配置照 DYKiller DKPromptView dk_configureMaterial / dk_targetEffect
- (void)configureMaterial {
    _materialKind = DYYYCurrentMaterial();
    UIUserInterfaceStyle style = [self currentStyle];
    BOOL blur = _materialKind == DYYYMaterialBlur;
    _material.overrideUserInterfaceStyle = _materialKind == DYYYMaterialClear ? UIUserInterfaceStyleUnspecified : style;
    _material.layer.cornerRadius = blur ? 21 : 0;
    _material.layer.cornerCurve = kCACornerCurveContinuous;
    _material.clipsToBounds = blur;
    if (@available(iOS 26.0, *)) {
        Class cc = NSClassFromString(@"UICornerConfiguration");
        Class cr = NSClassFromString(@"UICornerRadius");
        if (cc && cr && [_material respondsToSelector:@selector(setCornerConfiguration:)]) {
            // fixedRadius: 参数是 CGFloat，用 NSInvocation 传
            NSInvocation *inv = [NSInvocation invocationWithMethodSignature:[cr methodSignatureForSelector:@selector(fixedRadius:)]];
            inv.target = cr; inv.selector = @selector(fixedRadius:);
            CGFloat r = 21.0; [inv setArgument:&r atIndex:2]; [inv invoke];
            __unsafe_unretained id radius = nil; [inv getReturnValue:&radius];
            id config = [cc performSelector:@selector(configurationWithUniformRadius:) withObject:radius];
            [_material performSelector:@selector(setCornerConfiguration:) withObject:config];
        }
    }
    _material.effect = [self targetEffect];
}
- (UIVisualEffect *)targetEffect {
    if (_materialKind != DYYYMaterialBlur && DYYYGlassOSAvailable()) {
        BOOL clear = _materialKind == DYYYMaterialClear;
        Class cls = NSClassFromString(@"UIGlassEffect");
        // UIGlassEffectStyle: Regular=0, Clear=1；动态调用避免旧 SDK 编译失败
        NSInvocation *inv = [NSInvocation invocationWithMethodSignature:[cls methodSignatureForSelector:@selector(effectWithStyle:)]];
        inv.target = cls; inv.selector = @selector(effectWithStyle:);
        NSInteger styleArg = clear ? 1 : 0; [inv setArgument:&styleArg atIndex:2]; [inv invoke];
        __unsafe_unretained id effect = nil; [inv getReturnValue:&effect];
        if (effect) {
            // tintColor 照 DYKiller DKGlassTintForStyle：清透+深色 black 0.30，其余 nil
            UIColor *tint = (clear && [self currentStyle] == UIUserInterfaceStyleDark)
                ? [UIColor colorWithWhite:0 alpha:0.30] : nil;
            [effect setValue:tint forKey:@"tintColor"];
            [effect setValue:@YES forKey:@"interactive"];
            return effect;
        }
    }
    return [UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemThickMaterial];
}
// 配色原样照抄 DYKiller DKPromptView dk_applyColors：清透玻璃恒白字（lightInk），
// 模糊玻璃/毛玻璃按深浅模式
- (void)applyColors {
    UIUserInterfaceStyle style = [self currentStyle];
    BOOL lightInk = _materialKind == DYYYMaterialClear || style == UIUserInterfaceStyleDark;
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
    _shadowView.hidden = _materialKind != DYYYMaterialBlur;
    _shadowView.layer.shadowOpacity = style == UIUserInterfaceStyleDark ? 0.34 : 0.16;
    _shadowView.layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:self.bounds cornerRadius:21].CGPath;
}
- (void)traitCollectionDidChange:(UITraitCollection *)previous {
    [super traitCollectionDidChange:previous];
    if (previous.userInterfaceStyle != self.traitCollection.userInterfaceStyle) { [self configureMaterial]; [self applyColors]; }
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
    _shadowView.layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(0, 0, cardW, h) cornerRadius:21].CGPath;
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
    _materialKind = DYYYCurrentMaterial();
    _iconView.image = [UIImage systemImageNamed:name
        withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:13 weight:UIImageSymbolWeightSemibold]];
    [self applyColors];
}
- (void)present {
    UIWindow *win = [DYYYHUD keyWin];
    if (!win) return;
    self.alpha = 0;
    self.transform = CGAffineTransformMakeTranslation(0, -16);
    [self configureMaterial];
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
    [self updateTitle:title subtitle:nil fraction:fraction];
}
- (void)updateTitle:(NSString *)title subtitle:(NSString *)subtitle fraction:(double)fraction {
    dispatch_async(dispatch_get_main_queue(), ^{
      if (self.finished) return;
      [self stopIndeterminate];
      if (title) self->_titleLabel.text = title;
      if (subtitle && ![subtitle isEqualToString:self->_subtitleLabel.text]) {
          self->_subtitleLabel.text = subtitle;
          [UIView animateWithDuration:0.25 animations:^{
            [self relayoutForTitle:self->_titleLabel.text subtitle:subtitle hasTrack:YES];
          }];
      }
      double f = MAX(0.02, MIN(1.0, fraction));
      [UIView animateWithDuration:0.2 animations:^{
        CGRect r = self->_fill.frame;
        r.size.width = self->_track.bounds.size.width * f;
        self->_fill.frame = r;
      }];
    });
}
- (void)finishWithIcon:(NSString *)icon tone:(DYYYHUDTone)tone title:(NSString *)title {
    [self finishWithIcon:icon tone:tone title:title subtitle:nil];
}
- (void)finishWithIcon:(NSString *)icon tone:(DYYYHUDTone)tone title:(NSString *)title subtitle:(NSString *)subtitle {
    dispatch_async(dispatch_get_main_queue(), ^{
      if (self.finished) return;
      self.finished = YES;
      self.cancelBlock = nil;
      [self stopIndeterminate];
      [self setIcon:icon tone:tone];
      self->_titleLabel.text = title;
      self->_subtitleLabel.text = subtitle;
      [UIView animateWithDuration:0.25 animations:^{ [self relayoutForTitle:title subtitle:subtitle hasTrack:NO]; }];
      if (!self.superview) [self present];
      [self autoDismiss];
    });
}
- (void)finishSuccess:(NSString *)title { [self finishSuccess:title subtitle:nil]; }
- (void)finishSuccess:(NSString *)title subtitle:(NSString *)subtitle {
    if (self.suppressResult) return;
    dispatch_async(dispatch_get_main_queue(), ^{
      [[UINotificationFeedbackGenerator new] notificationOccurred:UINotificationFeedbackTypeSuccess];
    });
    [self finishWithIcon:@"checkmark" tone:DYYYHUDToneSuccess title:title subtitle:subtitle];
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
@property(nonatomic, copy) NSString *resLabel;
@property(nonatomic, assign) int64_t sizeBytes;
@property(nonatomic, strong) NSMutableDictionary *imageState; // 图集: @{total: 累计字节, count: 张数}
@property(nonatomic, strong) AVURLAsset *probeAsset; // 直链分辨率探测，加载完释放
@property(nonatomic, assign) double lastFraction;
@property(nonatomic, assign) BOOL localResResolved; // 已用本地文件校正，远程探测结果不再覆盖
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
    [self probeRemoteResolution];
}
// 解析拿到直链后并行探测实际分辨率：异步加载视频轨 naturalSize，加载到就更新卡片副标题
- (void)probeRemoteResolution {
    if (!self.isVideo || self.imageState || !self.url) return;
    AVURLAsset *asset = [AVURLAsset URLAssetWithURL:self.url options:nil];
    self.probeAsset = asset;
    __weak typeof(self) weak = self;
    [asset loadValuesAsynchronouslyForKeys:@[@"tracks"] completionHandler:^{
      if ([asset statusOfValueForKey:@"tracks" error:nil] != AVKeyValueStatusLoaded) { weak.probeAsset = nil; return; }
      AVAssetTrack *track = [asset tracksWithMediaType:AVMediaTypeVideo].firstObject;
      if (!track) { weak.probeAsset = nil; return; }
      [track loadValuesAsynchronouslyForKeys:@[@"naturalSize", @"preferredTransform"] completionHandler:^{
        NSString *label = DYYYResLabelFromAsset(asset);
        dispatch_async(dispatch_get_main_queue(), ^{
          __strong typeof(weak) self = weak;
          if (!self) return;
          self.probeAsset = nil;
          if (!label.length || self.localResResolved || self.hud.finished) return;
          self.resLabel = label;
          [self.hud updateTitle:self.title subtitle:[self infoSubtitle:YES]
                       fraction:self.lastFraction > 0 ? self.lastFraction : 0.02];
        });
      }];
    }];
}
- (void)done:(BOOL)success {
    [self.probeAsset cancelLoading];
    self.probeAsset = nil;
    [self.session finishTasksAndInvalidate];
    if (self.completion) self.completion(success);
    [DYYYActiveDownloaders() removeObject:self];
}
- (NSString *)infoSubtitle:(BOOL)withCancel {
    NSMutableArray *parts = [NSMutableArray array];
    if (self.imageState) [parts addObject:[NSString stringWithFormat:@"共%@张", self.imageState[@"count"]]];
    if (self.resLabel.length) [parts addObject:self.resLabel];
    int64_t bytes = self.imageState ? [self.imageState[@"total"] longLongValue] : self.sizeBytes;
    NSString *size = DYYYFormatBytes(bytes);
    if (size) [parts addObject:size];
    if (withCancel) [parts addObject:@"点击取消"];
    return parts.count ? [parts componentsJoinedByString:@" · "] : nil;
}
- (void)URLSession:(NSURLSession *)session downloadTask:(NSURLSessionDownloadTask *)task
    didWriteData:(int64_t)bytesWritten totalBytesWritten:(int64_t)total
    totalBytesExpectedToWrite:(int64_t)expected {
    double f = expected > 0 ? (double)total / (double)expected : 0.05;
    self.lastFraction = f;
    // 大小以 Content-Length 为准，覆盖接口预估（图集单张大小不代表总大小，不覆盖）
    if (expected > 0 && !self.imageState) self.sizeBytes = expected;
    [self.hud updateTitle:self.title subtitle:[self infoSubtitle:YES] fraction:f];
}
- (void)URLSession:(NSURLSession *)session downloadTask:(NSURLSessionDownloadTask *)task
    didFinishDownloadingToURL:(NSURL *)location {
    NSString *ext = self.isVideo ? @"mp4" : (self.url.pathExtension.length ? self.url.pathExtension : @"jpg");
    NSURL *dest = [NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:
        [NSString stringWithFormat:@"dyyy_%@.%@", NSUUID.UUID.UUIDString, ext]]];
    [[NSFileManager defaultManager] moveItemAtURL:location toURL:dest error:nil];
    BOOL isVideo = self.isVideo;
    int64_t fileBytes = [[[NSFileManager defaultManager] attributesOfItemAtPath:dest.path error:nil] fileSize];
    if (self.imageState) {
        self.imageState[@"total"] = @([self.imageState[@"total"] longLongValue] + fileBytes);
    } else if (fileBytes > 0) {
        self.sizeBytes = fileBytes; // 以本地实际字节为准
    }
    if (isVideo) {
        // 下载完成后以本地文件视频轨为准校正分辨率；读不到保留远程探测结果，都没有就不显示
        NSString *label = DYYYResLabelFromAsset([AVURLAsset URLAssetWithURL:dest options:nil]);
        if (label.length) { self.resLabel = label; self.localResResolved = YES; }
    }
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
        if (success) [self.hud finishSuccess:@"已保存到相册" subtitle:[self infoSubtitle:NO]];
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

static void DYYYSaveToPhotos(NSURL *url, BOOL isVideo, DYYYHUD *hud, NSString *title,
                             NSString *resLabel, int64_t sizeBytes, NSMutableDictionary *imageState,
                             void (^completion)(BOOL)) {
    if (!hud) hud = [DYYYHUD showProgress:@"正在保存" cancel:nil];
    DYYYDownloader *dl = [[DYYYDownloader alloc] init];
    dl.hud = hud;
    dl.url = url;
    dl.isVideo = isVideo;
    dl.title = title ?: @"正在保存";
    dl.resLabel = resLabel;
    dl.sizeBytes = sizeBytes;
    dl.imageState = imageState;
    dl.completion = completion;
    [hud updateTitle:dl.title subtitle:[dl infoSubtitle:YES] fraction:0.02];
    [dl start];
}

static void DYYYSaveImages(NSArray<NSString *> *urls, NSUInteger idx, DYYYHUD *hud, NSMutableDictionary *state) {
    if (idx >= urls.count) return;
    if (!state) state = [@{@"total": @0, @"count": @(urls.count)} mutableCopy];
    NSString *title = urls.count > 1
        ? [NSString stringWithFormat:@"正在保存 %lu/%lu", (unsigned long)idx + 1, (unsigned long)urls.count]
        : @"正在保存";
    hud.suppressResult = (idx + 1 < urls.count);
    DYYYSaveToPhotos([NSURL URLWithString:urls[idx]], NO, hud, title, nil, 0, state, ^(BOOL success) {
      if (success && idx + 1 < urls.count) DYYYSaveImages(urls, idx + 1, hud, state);
    });
}

static void DYYYHandleData(NSDictionary *data, DYYYHUD *hud) {
    NSString *resLabel = nil;
    int64_t sizeBytes = 0;
    DYYYMetaFromDict(data, &resLabel, &sizeBytes);
    // 字段处理同 huami DYYYManager handleVideoData:
    NSArray *videoList = data[@"video_list"];
    if ([videoList isKindOfClass:NSArray.class] && videoList.count > 0) {
        NSMutableArray *opts = [NSMutableArray array];
        for (NSDictionary *v in videoList) if ([v isKindOfClass:NSDictionary.class] && [v[@"url"] length]) [opts addObject:v];
        if (opts.count == 1) {
            NSString *r = resLabel; int64_t sz = sizeBytes;
            DYYYMetaFromDict(opts[0], &r, &sz);
            DYYYSaveToPhotos([NSURL URLWithString:opts[0][@"url"]], YES, hud, @"正在保存", r, sz, nil, nil);
            return;
        }
        if (opts.count > 1) {
            [hud dismissSilently];
            dispatch_async(dispatch_get_main_queue(), ^{
              UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"选择清晰度" message:nil preferredStyle:UIAlertControllerStyleActionSheet];
              for (NSDictionary *v in opts) {
                  NSString *title = [v[@"level"] length] ? v[@"level"] : @"下载视频";
                  NSString *u = v[@"url"];
                  NSString *r = resLabel; int64_t sz = sizeBytes;
                  DYYYMetaFromDict(v, &r, &sz);
                  [sheet addAction:[UIAlertAction actionWithTitle:title style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
                    DYYYSaveToPhotos([NSURL URLWithString:u], YES, nil, @"正在保存", r, sz, nil, nil);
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
    if (videoURL.length) { DYYYSaveToPhotos([NSURL URLWithString:videoURL], YES, hud, @"正在保存", resLabel, sizeBytes, nil, nil); return; }
    NSMutableArray *images = [NSMutableArray array];
    if ([data[@"images"] isKindOfClass:NSArray.class]) [images addObjectsFromArray:data[@"images"]];
    if ([data[@"img"] isKindOfClass:NSArray.class]) [images addObjectsFromArray:data[@"img"]];
    NSMutableArray<NSString *> *urls = [NSMutableArray array];
    for (id img in images) {
        NSString *u = [img isKindOfClass:NSString.class] ? img : ([img isKindOfClass:NSDictionary.class] ? img[@"url"] : nil);
        if (u.length) [urls addObject:u];
    }
    if (urls.count == 0) { [hud finishFailure:@"没有可下载的资源"]; return; }
    DYYYSaveImages(urls, 0, hud, nil);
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
      NSString *matTitle = [NSString stringWithFormat:@"提示面板材质：%@", DYYYMaterialName(DYYYCurrentMaterial())];
      [alert addAction:[UIAlertAction actionWithTitle:matTitle style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"提示面板材质"
            message:@"关闭仅关闭玻璃效果，面板仍使用系统模糊；模糊玻璃使用 iOS 26 Regular；清透玻璃显示更多背后画面细节。"
            preferredStyle:UIAlertControllerStyleActionSheet];
        NSArray<NSString *> *opts = @[@"关闭", @"模糊玻璃", @"清透玻璃"];
        for (NSInteger i = 0; i < 3; i++) {
            [sheet addAction:[UIAlertAction actionWithTitle:opts[i] style:UIAlertActionStyleDefault handler:^(UIAlertAction *act) {
              NSUserDefaults *d = NSUserDefaults.standardUserDefaults;
              [d setBool:i > 0 forKey:kGlassKey];
              [d setBool:i == 2 forKey:kGlassClearKey];
              [d synchronize];
              [DYYYHUD showResultSuccess:[NSString stringWithFormat:@"已切换为%@", opts[i]]];
            }]];
        }
        [sheet addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
        UIViewController *vc = DYYYTopVC();
        sheet.popoverPresentationController.sourceView = vc.view;
        sheet.popoverPresentationController.sourceRect = CGRectMake(vc.view.bounds.size.width/2, vc.view.bounds.size.height/2, 1, 1);
        [vc presentViewController:sheet animated:YES completion:nil];
      }]];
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

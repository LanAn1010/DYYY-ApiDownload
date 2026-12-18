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

static void DYYYToast(NSString *msg) {
    dispatch_async(dispatch_get_main_queue(), ^{
      UIWindow *win = UIApplication.sharedApplication.windows.firstObject;
      if (!win) return;
      UILabel *label = [[UILabel alloc] init];
      label.text = msg;
      label.textColor = UIColor.whiteColor;
      label.backgroundColor = [UIColor.blackColor colorWithAlphaComponent:0.75];
      label.font = [UIFont systemFontOfSize:14];
      label.textAlignment = NSTextAlignmentCenter;
      label.numberOfLines = 0;
      label.layer.cornerRadius = 10;
      label.clipsToBounds = YES;
      CGFloat w = MIN(win.bounds.size.width - 60, 340);
      CGSize size = [msg boundingRectWithSize:CGSizeMake(w - 24, 200)
                                      options:NSStringDrawingUsesLineFragmentOrigin
                                   attributes:@{NSFontAttributeName : label.font}
                                      context:nil].size;
      label.frame = CGRectMake((win.bounds.size.width - w) / 2, win.bounds.size.height * 0.72, w, size.height + 24);
      [win addSubview:label];
      [UIView animateWithDuration:0.3 delay:2.2 options:UIViewAnimationOptionCurveEaseOut animations:^{ label.alpha = 0; } completion:^(BOOL f) { [label removeFromSuperview]; }];
    });
}

static void DYYYSaveToPhotos(NSURL *url, BOOL isVideo) {
    DYYYToast(isVideo ? @"正在下载视频…" : @"正在下载图片…");
    NSURLSessionDownloadTask *task = [[NSURLSession sharedSession] downloadTaskWithURL:url
        completionHandler:^(NSURL *location, NSURLResponse *response, NSError *error) {
          if (error || !location) { DYYYToast([NSString stringWithFormat:@"下载失败: %@", error.localizedDescription ?: @"未知错误"]); return; }
          NSString *ext = isVideo ? @"mp4" : (url.pathExtension.length ? url.pathExtension : @"jpg");
          NSURL *dest = [NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:[NSString stringWithFormat:@"dyyy_%@.%@", NSUUID.UUID.UUIDString, ext]]];
          [[NSFileManager defaultManager] moveItemAtURL:location toURL:dest error:nil];
          [PHPhotoLibrary requestAuthorizationForAccessLevel:PHAccessLevelAddOnly handler:^(PHAuthorizationStatus status) {
            if (status != PHAuthorizationStatusAuthorized && status != PHAuthorizationStatusLimited) { DYYYToast(@"没有相册权限"); return; }
            [[PHPhotoLibrary sharedPhotoLibrary] performChanges:^{
              if (isVideo) [PHAssetChangeRequest creationRequestForAssetFromVideoAtFileURL:dest];
              else [PHAssetChangeRequest creationRequestForAssetFromImageAtFileURL:dest];
            } completionHandler:^(BOOL success, NSError *err) {
              DYYYToast(success ? @"已保存到相册" : [NSString stringWithFormat:@"保存失败: %@", err.localizedDescription ?: @"未知错误"]);
            }];
          }];
        }];
    [task resume];
}

static void DYYYHandleData(NSDictionary *data) {
    // 字段处理同 huami DYYYManager handleVideoData:
    NSArray *videoList = data[@"video_list"];
    if ([videoList isKindOfClass:NSArray.class] && videoList.count > 0) {
        NSMutableArray *opts = [NSMutableArray array];
        for (NSDictionary *v in videoList) if ([v isKindOfClass:NSDictionary.class] && [v[@"url"] length]) [opts addObject:v];
        if (opts.count == 1) { DYYYSaveToPhotos([NSURL URLWithString:opts[0][@"url"]], YES); return; }
        if (opts.count > 1) {
            dispatch_async(dispatch_get_main_queue(), ^{
              UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"选择清晰度" message:nil preferredStyle:UIAlertControllerStyleActionSheet];
              for (NSDictionary *v in opts) {
                  NSString *title = [v[@"level"] length] ? v[@"level"] : @"下载视频";
                  NSString *u = v[@"url"];
                  [sheet addAction:[UIAlertAction actionWithTitle:title style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
                    DYYYSaveToPhotos([NSURL URLWithString:u], YES);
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
    if (videoURL.length) { DYYYSaveToPhotos([NSURL URLWithString:videoURL], YES); return; }
    NSMutableArray *images = [NSMutableArray array];
    if ([data[@"images"] isKindOfClass:NSArray.class]) [images addObjectsFromArray:data[@"images"]];
    if ([data[@"img"] isKindOfClass:NSArray.class]) [images addObjectsFromArray:data[@"img"]];
    BOOL any = NO;
    for (id img in images) {
        NSString *u = [img isKindOfClass:NSString.class] ? img : ([img isKindOfClass:NSDictionary.class] ? img[@"url"] : nil);
        if (u.length) { DYYYSaveToPhotos([NSURL URLWithString:u], NO); any = YES; }
    }
    if (!any) DYYYToast(@"没有找到可下载的资源");
}

static void DYYYParseAndDownload(NSString *shareLink) {
    if (shareLink.length == 0) { DYYYToast(@"无法获取分享链接"); return; }
    NSString *api = DYYYApiURL();
    NSString *full = [api stringByAppendingString:[shareLink stringByAddingPercentEncodingWithAllowedCharacters:NSCharacterSet.URLQueryAllowedCharacterSet]];
    NSURL *url = [NSURL URLWithString:full];
    if (!url) { DYYYToast(@"接口地址无效"); return; }
    DYYYToast(@"正在解析…");
    [[[NSURLSession sharedSession] dataTaskWithURL:url completionHandler:^(NSData *data, NSURLResponse *resp, NSError *error) {
      dispatch_async(dispatch_get_main_queue(), ^{
        if (error) { DYYYToast([NSString stringWithFormat:@"接口请求失败: %@", error.localizedDescription]); return; }
        NSError *je;
        NSDictionary *json = [NSJSONSerialization JSONObjectWithData:data options:0 error:&je];
        if (je || ![json isKindOfClass:NSDictionary.class]) { DYYYToast(@"解析接口返回数据失败"); return; }
        NSInteger code = [json[@"code"] integerValue];
        if (code != 0 && code != 200) { DYYYToast([NSString stringWithFormat:@"接口返回错误: %@", json[@"msg"] ?: @"未知错误"]); return; }
        NSDictionary *d = json[@"data"];
        if (![d isKindOfClass:NSDictionary.class]) { DYYYToast(@"接口返回数据为空"); return; }
        DYYYHandleData(d);
      });
    }] resume];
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
        DYYYToast(@"已恢复默认接口");
      }]];
      [alert addAction:[UIAlertAction actionWithTitle:@"保存" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        NSString *text = [alert.textFields.firstObject.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        if (text.length == 0) [[NSUserDefaults standardUserDefaults] removeObjectForKey:kApiKey];
        else [[NSUserDefaults standardUserDefaults] setObject:text forKey:kApiKey];
        [[NSUserDefaults standardUserDefaults] synchronize];
        DYYYToast(@"接口已保存");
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

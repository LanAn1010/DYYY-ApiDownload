# DYYYApiDownload

抖音长按面板「接口解析下载」单独提取版，逻辑提取自 [huami1314/DYYY](https://github.com/huami1314/DYYY) 3.0（MIT，见 LICENSE），适配抖音 41.2.0 长按面板。

## 功能
- 长按视频 →「接口解析下载」：用解析接口 + 分享链接解析，视频/图片直接保存到相册；多清晰度时弹窗选择。
- 长按视频 →「解析接口设置」：自己填接口地址（以 `url=` 结尾），保存在本地 `DYYYInterfaceDownload`，清空或点「恢复默认」回到默认接口。
- 默认接口：`https://parse.lxin.us.ci/?quality=origin&url=`

## 使用
把 Release 里的 `DYYYApiDownload.dylib` 注入抖音（证书签名/注入工具均可）。

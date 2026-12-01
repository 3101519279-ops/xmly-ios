# 喜马播放器 iOS（SwiftUI + IPA）

把桌面版 `xmly`（喜马拉雅播放器）重写成原生 iOS App：SwiftUI + AVPlayer + WKWebView 会员音源解析。仓库里是**完整可编译的 Xcode 工程源码**，不含二进制。

> 宿主是 Windows，没有 Xcode，所以 IPA 由 GitHub Actions 的 macOS runner 出（未签名），再用 AltStore / SideStore / Sideloadly / TrollStore 侧载。

## 一、功能

- 发现：热门搜索词、有声书 / 儿童 / 相声评书 / 知识 四个分类横滑卡片
- 搜索：`search.ximalaya.com/suggest` + 专辑详情补齐封面/主播（WAF 挡住 `revision/search/main`，故走这条）
- 专辑页：封面、主播、播放量、完结/会员标记、简介展开、曲目分页、播放全部 / 随机 / 收藏
- 播放：AVPlayer、队列、上一首/下一首、±15 秒、进度拖动、0.75–2 倍速、顺序/单曲/随机、定时关闭
- 系统集成：锁屏 / 控制中心「正在播放」、耳机线控、后台播放（`UIBackgroundModes: audio`）
- 我的：收藏专辑、收藏声音、最近播放（本地 JSON 持久化）
- 登录：手机喜马拉雅 App 扫码（`level=L` 二维码 + 1.5 秒轮询），或手动粘贴 Cookie
- 会员内容：先用官方 `revision/play/tracks` 拿免费直链；拿不到时用隐藏 WKWebView 打开声音页，钩住 `HTMLMediaElement` 取真实播放地址（等价桌面版 `resolver.mjs`）

## 二、目录

```
xmly-ios/
├─ project.yml                 # XcodeGen 工程描述（iOS 16+）
├─ Sources/
│  ├─ App.swift                # 入口 + AppModel + 主题
│  ├─ Models.swift             # Album / Track / JSON 解析辅助
│  ├─ API.swift                # 上游接口封装（发现/搜索/专辑/播放/登录）
│  ├─ Cookies.swift            # 登录态（UserDefaults）
│  ├─ Player.swift             # AVPlayer 队列播放器 + 锁屏 + 定时
│  ├─ Resolver.swift           # WKWebView 会员音源解析
│  ├─ Library.swift            # 收藏 / 历史持久化
│  ├─ RootView.swift           # TabView + MiniPlayer + Toast
│  ├─ HomeView.swift / SearchView.swift / AlbumView.swift
│  ├─ PlayerView.swift / LibraryView.swift / SettingsView.swift / LoginView.swift
│  └─ Components.swift         # 封面、卡片、曲目行、MiniPlayer
├─ Resources/
│  ├─ Info.plist               # 后台音频、ATS、竖屏
│  └─ Assets.xcassets/AppIcon  # 1024 图标
├─ .github/workflows/build-ipa.yml
├─ build-ipa.sh                # macOS 本地出包
└─ README.md
```

## 三、出 IPA

### 方式 A：GitHub Actions（无需 Mac，推荐）

1. 新建一个 GitHub 仓库，把 **本目录的内容**（不是外层目录）推到仓库根：
   ```bash
   cd xmly-ios
   git init && git add . && git commit -m "xmly ios"
   git branch -M main
   git remote add origin https://github.com/<你>/xmly-ios.git
   git push -u origin main
   ```
2. 打开仓库 Actions → `build-ipa` → 等 5–10 分钟（首次会装 xcodegen）。
3. 在运行记录的 Artifacts 里下载 `Xmly-unsigned-ipa` → `Xmly-unsigned.ipa`。

> 私有仓库同样能用：Actions 对私有仓库的 macOS 分钟数会计费（每月有免费额度），公开仓库免费。

### 方式 B：任意 Mac

```bash
brew install xcodegen
./build-ipa.sh          # 产物：Xmly-unsigned.ipa
```

### 方式 C：有 Mac + 开发者账号

用 Xcode 打开 `xcodegen generate` 生成的 `Xmly.xcodeproj`，选真机 → 自动签名 → Run；`Product > Archive` 可导出 ad-hoc/development IPA。

## 四、侧载（未签名 IPA）

| 工具 | 需要 | 说明 |
| --- | --- | --- |
| AltStore / SideStore | Windows/Mac + Apple ID | 免费证书 7 天，AltServer 自动续签 |
| Sideloadly | Windows/Mac + Apple ID | 拖入 IPA，输 Apple ID 即可 |
| TrollStore | 仅特定系统版本（14.0–17.0 部分） | 永久签名，不需要 Apple ID |
| Xcode Devices | Mac + 免费 Apple ID | `Window > Devices` 拖入 .ipa |

Sideloadly 步骤：连手机 → 拖 `Xmly-unsigned.ipa` → 填 Apple ID → Start → 手机上「设置 > 通用 > VPN 与设备管理」信任开发者。

## 五、常见问题

- **打不开 / 闪退**：先确认已信任证书；免费证书 7 天后失效，重签即可。
- **图标空白**：`Assets.xcassets` 只放了 1024 单尺寸，Xcode 14+ 会自动切图；Xcode 13 需补全尺寸。
- **登录二维码一直转**：`passport.ximalaya.com` 偶发超时，点「刷新二维码」重试。
- **播放会员集没声音**：解析依赖 WKWebView 打开官方声音页，若页面改版或账号无权益会失败；提示「会员音源解析失败」时先在设置里重新登录。
- **想改 Bundle ID**：改 `project.yml` 里 `PRODUCT_BUNDLE_IDENTIFIER` 再重新出包（侧载冲突时用得上）。

## 六、接口备注（与桌面版一致）

| 用途 | 接口 |
| --- | --- |
| 热词 | `GET www.ximalaya.com/revision/search/hotWord?size=10` |
| 分类 | `GET www.ximalaya.com/revision/category/v2/albums?pageNum=&pageSize=50&categoryId=` |
| 专辑信息 | `GET www.ximalaya.com/revision/album/v1/simple?albumId=` |
| 曲目列表 | `GET mobile.ximalaya.com/mobile/v1/album/track?albumId=&pageId=&pageSize=30&isAsc=true&device=android` |
| 播放直链 | `GET www.ximalaya.com/revision/play/tracks?trackIds=` |
| 搜索建议 | `GET search.ximalaya.com/suggest?kw=&scope=all&size=20` |
| 二维码 | `GET passport.ximalaya.com/web/qrCode/gen?target=www&level=L&useHeader=false` |
| 扫码状态 | `GET passport.ximalaya.com/web/qrCode/check/<qrId>/<毫秒时间戳>` |

已知不可用：`revision/search/main`（WAF 400）、`revision/album/v1/getTracksList`（`webtk缺失`）、`revision/play/v1/audio`（404/403）。

## 七、说明

第三方客户端，内容与接口均来自喜马拉雅公开 Web 接口；登录态只存在本机，不上传。仅个人自用与学习，不要分发或商用。
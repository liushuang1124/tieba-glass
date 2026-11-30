# TiebaGlass（S001-T）

原生 SwiftUI 贴吧客户端骨架：**iOS 26 · 全量液态玻璃 · 图片比例对齐原版**。

只读、匿名、无第三方依赖。协议层移植自本机验证过的 Python 原型
（`tools/tiebakit.py`，同一份代码，可直接跑），不是拍脑袋写的。

---

## 一、两条硬要求怎么落地

### 1. 全量液态玻璃

| 位置 | 实现 |
|---|---|
| 帖子卡片 / 帖子行 / 设置分组 | `.glassEffect(.regular, in: RoundedRectangle(...))` |
| 搜索框 | 同上，圆角 18 |
| 分类胶囊 | 同上，圆角 14 |
| 图片查看器关闭键 | `.glassEffect(.regular, in: Circle())` |
| 底部 Tab 栏 | 系统 `TabView`（iOS 26 自带玻璃）+ `.tabBarMinimizeBehavior(.onScrollDown)` |
| 页面转场 | `.matchedTransitionSource(id:in:)` + `.navigationTransition(.zoom(sourceID:in:))` |
| 背景 | 深色渐变 + 两团 `blur` 光晕，给玻璃提供折射内容 |

玻璃不是贴上去就完事：`TiebaBackdrop` 必须一直垫在下面，卡片才有东西可"透"。
所有卡片统一走 `glassCard()` / `glassPill()`，避免每处手写圆角和材质。

### 2. 图片比例对齐原版

规则集中在 `TiebaMediaGrid` + `TiebaImage.aspectRatio`：

| 数量 | 布局 | 比例 |
|---|---|---|
| 1 张 | 单图，靠左 | 保留原图比例，宽度上限 268pt；超长图收进 0.62、超宽图收进 1.9 |
| 2 张 | 两列 | 1:1 |
| 3~9 张 | 三列九宫格 | 1:1 |
| 超过 9 张 | 前 9 张 + 第 9 张盖 `+N` | 1:1 |
| 吧页列表缩略图 | 一行 3 张 | 62pt，1:1 |

正文里的图片是 `text / image` 交替的 block，`PostCard` 会把**连续的图片合并成一组**再交给
`TiebaMediaGrid`，否则每张图单独一张卡片，比例再对也和原版排版不像。

想微调只需要改两个地方：`TiebaImage.aspectRatio` 的收口区间、`TiebaMediaGrid.single` 的
`maxWidth`。

---

## 二、目录

```
tieba-ios/
├─ project.yml                  XcodeGen 工程描述（iOS 26，未签名）
├─ Packages/TiebaKit/          协议层（SwiftPM，可单独 swift test）
│  ├─ ProtoWire.swift          最小 protobuf 编解码
│  ├─ PbPageCodec.swift        PbPageRequest / PbPageResponse
│  ├─ TiebaSigner.swift        MD5 + "tiebaclient!!!"
│  ├─ TiebaTransport.swift     三条通道：JSON / multipart-protobuf / form
│  ├─ TiebaClient.swift        吧页列表、帖子正文
│  └─ TiebaModels.swift        Thread / Post / Image / Error
├─ App/
│  ├─ RootTabView.swift        贴吧 / 发现 / 我的
│  ├─ ForumHomeView.swift      搜索 + 常去
│  ├─ ForumView.swift          吧页帖子列表（分页 / 下拉刷新 / zoom 转场）
│  ├─ ThreadView.swift         正文 + 图片九宫格 + 楼中楼计数
│  ├─ MediaGrid.swift          图片排版（原版比例）
│  ├─ MediaViewerView.swift    全屏查看，双指缩放 / 双击
│  ├─ Theme.swift              玻璃卡片、胶囊、头像、背景
│  ├─ Models.swift             @Observable 视图模型
│  └─ DiscoverView.swift / MeView.swift
├─ scripts/package-unsigned-ipa.sh
├─ tools/tiebakit.py            已验证的 Python 协议原型（对照用）
└─ .github/workflows/build.yml
```

---

## 三、协议层（已验证部分）

Python 原型在线上验证过：

- `tbs` 匿名可拿；`/c/f/frs/page` + MD5 sign 返回 JSON 吧页列表
- `/c/f/pb/page?cmd=302001&format=protobuf` 匿名可读正文（form 通道已关）
- 楼层作者昵称要去 `user_list` 里 join

Swift 层把这些结论固化成两个测试：

- `testSignerMatchesGoldenVector`：签名黄金值 `82686D73…`
- `testPbPageRequestMatchesGoldenBytes`：请求字节和 Python 原型逐字节一致（265 字节 hex）

这两条过了，说明 Swift 的签名、字段号、varint/double 编码没有跑偏；剩下的就是网络和 UI。

---

## 四、构建

没有 Mac 也能构建：把仓库传到 GitHub，用 Actions 的 macOS runner 出 unsigned IPA，
再在 Windows/iPhone 上签名。完整步骤见 [BUILD-WITHOUT-MAC.md](BUILD-WITHOUT-MAC.md)。

有 Mac 或云 Mac 的话，一条命令：

```bash
bash scripts/build.sh
# dist/TiebaGlass-unsigned.ipa
```

手动步骤：

```bash
brew install xcodegen
xcodegen generate
open TiebaGlass.xcodeproj
```

命令行构建 + 打未签名 IPA：

```bash
xcodebuild -project TiebaGlass.xcodeproj -scheme TiebaGlass \
  -configuration Release -sdk iphoneos \
  -destination 'generic/platform=iOS' \
  -derivedDataPath build CODE_SIGNING_ALLOWED=NO build

bash scripts/package-unsigned-ipa.sh
# dist/TiebaGlass-unsigned.ipa
```

协议层单测（macOS 上就能跑）：

```bash
cd Packages/TiebaKit && swift test
```

CI：推 `main` 或手动触发 `.github/workflows/build.yml`，macos-26 上跑测试、
编译、出 unsigned IPA。

---

## 五、当前实现 / 待办

已实现：

- 吧页帖子列表（分页、下拉刷新、置顶/精品标记、摘要、三图预览）
- 帖子正文（protobuf 通道、楼层号、作者、时间、连续图片合并、九宫格）
- 全屏图片查看（翻页、缩放、双击）
- 液态玻璃设计系统、zoom 转场、Tab 栏滚动收起
- 签名 / 请求编码黄金测试

待办（按优先级）：

1. 楼中楼（`/c/f/pb/floor`，cmd 302002）
2. 用户主页（`/c/u/user/profile`，cmd 303012）
3. 搜索（`/mo/q/search/thread`）
4. 登录（WebView 抓 BDUSS / `c/s/login`）+ Keychain
5. 图片缓存（现在用的是 `AsyncImage`，没有磁盘缓存）
6. AppIcon、启动图、iPad 分栏
7. 发帖 / 回复 / 点赞（写操作，风控最重，最后做）

---

## 六、说明

- 当前用 Swift 5 语言模式编译（`SWIFT_VERSION 5.0` + package `swiftLanguageModes: [.v5]`），
  避免严格并发检查在第一次编译就刷屏。代码本身是 `async/await` + `@Observable`；
  想切 Swift 6 模式，改 `project.yml` 的 `SWIFT_VERSION` 和 `Package.swift` 的
  `swiftLanguageModes` 即可。
- 只读、匿名、不写入。请控制请求频率，别拿去分发或商用。
- 贴吧接口随时可能变；协议层单独成包就是为了改起来只动一个地方。

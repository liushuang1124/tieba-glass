# 没有 Mac 怎么构建和安装

先说结论：**编译 iOS App 必须有 macOS + Xcode**（需要 iOS SDK 和 codesign），
Windows 上没有任何替代品。但"必须有 Mac"不等于"你必须买一台 Mac"——
借 GitHub 的 macOS runner 就行，产物是未签名 IPA，再在 Windows/iPhone 上签名安装。

---

## 路线 A：GitHub Actions（推荐，零成本）

### 1. 准备

- GitHub 账号（能登录即可）
- 仓库设为 **Public**：macOS runner 对公开仓库免费且不限分钟；Private 每月只有
  2000 分钟额度，macOS 按 10 倍计费，大约只够 200 分钟（一次构建约 3~5 分钟）。
- 网络：Actions 在 GitHub 服务器上跑，跟你本地网络无关；只有 `git push` / 网页上传
  受网络影响，必要时挂代理。

### 2. 建仓库并上传代码

网页操作，不用装 git：

1. GitHub → New repository → 名字随意（比如 `tieba-glass`）→ Public → Create。
2. 进入仓库 → **Add file → Upload files**。
3. 把 `tieba-ios/` **里面的内容**拖进去，注意仓库根目录应该直接是：
   ```
   project.yml
   App/
   Packages/
   scripts/
   .github/
   tools/
   README.md
   ```
   不要变成 `tieba-ios/tieba-ios/project.yml`。
4. Commit。

> `.github/workflows/build.yml` 必须一起上传，否则 Actions 里看不到 workflow。
> 网页上传会保留目录结构，`.github` 这种点开头的文件夹也能传。

### 3. 跑构建

仓库页面 → **Actions** → 左侧 `build` → 右侧 **Run workflow** → 绿色按钮。

等待约 3~5 分钟，流程是：

```
Select newest Xcode → brew install xcodegen → xcodegen generate
→ swift test（协议层单测）→ xcodebuild → 打 unsigned IPA → 上传 artifact
```

### 4. 下载 IPA

构建完成后，进入这次 run 的页面 → 底部 **Artifacts** → 下载
`TiebaGlass-unsigned` → 解压得到：

```
TiebaGlass-unsigned.ipa
TiebaGlass-unsigned.ipa.sha256
```

这个 IPA 是**未签名**的，不能直接装。

### 5. 签名安装

你 Downloads 里已经有「全能签」，直接用它最省事：

| 工具 | 平台 | 需要什么 | 说明 |
|---|---|---|---|
| 全能签 / ESign / Feather | iPhone | 证书（p12 + 描述文件） | 导入 IPA → 签名 → 安装；共享证书随时可能掉签 |
| Sideloadly | Windows | Apple ID + Apple Devices/iTunes | 免费 ID 签 7 天，最多 3 个 App |
| AltStore / SideStore | iPhone + Windows | Apple ID | 同样 7 天，需要电脑端 AltServer 或配对 |
| TrollStore | iPhone | 无 | **不支持 iOS 26**，别指望这个 |

免费 Apple ID 的现实：7 天到期要重签，最多同时 3 个自签 App，掉签后 App 数据还在但打不开。
企业证书/共享证书能撑久一点，但随时可能被吊销，不建议买"永久证书"。

装完第一次打开如果提示"未受信任的开发者"：
设置 → 通用 → VPN 与设备管理 → 信任对应证书。

---

## 路线 B：租云 Mac（按小时）

适合想改 UI、需要 Xcode Previews 的情况：

1. 租一台云 Mac（MacinCloud、Scaleway、AWS EC2 mac，国内也有按小时计费的云 Mac）。
2. 装 Xcode 26（App Store 或 developer.apple.com 下载）。
3. 把仓库拉下来，跑：
   ```bash
   bash scripts/build.sh
   ```
   这个脚本会自动 `xcodegen generate` → `swift test` → `xcodebuild` → 打 IPA，
   产物在 `dist/`。
4. 把 `dist/*.ipa` 传回 Windows，用全能签安装。

成本一般几元到几十元一小时，编译一次几分钟就够。

---

## 路线 C：借一台 Mac 十分钟

只需要装 Xcode 26 + XcodeGen，跑一次 `scripts/build.sh`，拿到 unsigned IPA 就行。
之后签名、安装、使用都在 Windows/iPhone 上完成，不需要再用 Mac。

---

## 常见报错

| 现象 | 原因 / 处理 |
|---|---|
| Actions 里没有 `build` | `.github/workflows/build.yml` 没上传，或仓库根目录套了一层 |
| `The job was not started` / 账单提示 | 私有仓库额度用完了，改成 Public |
| `iOS 26.0 is not supported` | runner 的 Xcode 太旧；把 `runs-on` 改成 `macos-26`，或手动选 Xcode 26 |
| `No such module 'TiebaKit'` | `xcodegen generate` 没跑，或 `Packages/TiebaKit` 路径不对 |
| `Code signing is required` | 构建命令里的 `CODE_SIGNING_ALLOWED=NO` 丢了 |
| Artifact 是空的 | 构建失败了，点开 log 看 `xcodebuild` 的报错 |
| 装的时候提示 `Invalid IPA` | 用签名工具重新签，不要直接装未签名包 |

---

## 一个前置问题：你的手机是什么系统？

这个工程的最低版本是 **iOS 26.0**（要用 `glassEffect`、`tabBarMinimizeBehavior` 这些
iOS 26 API）。如果你的设备是 iOS 18/17，装不上，需要二选一：

1. 换一台 iOS 26 设备；
2. 我把 deployment target 降到 iOS 18，液态玻璃用 `.ultraThinMaterial` 降级模拟，
   zoom 转场保留（iOS 18 支持），但"真玻璃"效果会打折。

先把系统版本确认了再决定，不然包打出来也装不上。

---

## 进阶：让 CI 直接签好名（可选）

如果你手里有 **p12 证书 + mobileprovision 描述文件**（付费开发者账号或企业证书），
可以再往 workflow 里加一个 `sign` job：把证书和描述文件放进仓库 Secrets，
CI 里 `security import` 之后用 `xcodebuild -exportArchive` 导出已签名 IPA，
下载下来直接装，省掉本地签名这一步。

免费 Apple ID 走不通这条路——它拿不到可导出的描述文件，只能在设备/电脑上用
Sideloadly、AltStore 这类工具现签。

需要的话我可以把 `sign` job 加上：没配置 Secrets 就自动跳过，配置了才出签名包。

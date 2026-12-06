# 仅使用一部 iPhone，从零开发、编译、签名并安装自己的 iOS App

从一个可以在 Safari 打开的网页开始，最终在主屏幕安装由自己编写、自己签名的 iOS App。全程在 iPhone 上操作。编译时，GitHub Actions 提供装有 Xcode 的云端 Mac。

**适用范围（2026-12-07 核对）**　本文的免费签名路线使用 BariStore，其当前上游文档要求 **iOS 27 或更新、可用的 Wi-Fi、a-Shell mini 或 a-Shell，以及 LocalDevVPN**。先核对这几项再开始。设备或 App Store 地区无法满足条件时，可完成网页与云编译，并用「添加到主屏幕」运行网页；该设备的纯手机原生安装需要另行验证。 [BariStore 安装页](https://barismd.github.io/BariStore/#install)

## 1. 技术路线与最终效果

| 在哪里操作 | 做什么 | 会得到什么 |
| --- | --- | --- |
| iPhone 的 Safari、文件 App | 编辑并提交 HTML、CSS、JavaScript 和 Swift | GitHub 上的源文件 |
| Cloudflare Pages | 部署 `web/` | 有 HTTPS 地址、可加到主屏幕的网页 |
| GitHub Actions 的 macOS runner | 用 XcodeGen 生成工程，用 Xcode 编译 | `PocketWeb-unsigned.ipa` |
| iPhone 的 a-Shell mini、LocalDevVPN、BariStore | 配对、签名、安装 | 可独立打开的「掌上实验台」原生 App |
| 原生 App 内 | 加载网页、请求 JSON、保存并显示回复、测试系统本地通知 | 一条可在重开 App 后恢复的回复 |

**历史记录与本示例的验证状态**

| 状态 | 可公开的结论 |
| --- | --- |
| 历史确认 | 手机端开发并部署网页，Cloudflare Pages 与 Workers 有成功部署记录。历史中曾通过 GitHub Actions 获得 unsigned IPA，并用 a-Shell mini、LocalDevVPN、BariStore 在同一台 iPhone 免费签名、安装并启动。 |
| 历史故障与恢复 | 早期配对出现 `EHOSTUNREACH`、Wi-Fi 无 IPv4、a-Shell mini 切出后被系统暂停。之后签名安装成功。检索到的记录未保留逐次设置变更，故第 11–12 章依据当前上游文档给出排查路径。 |
| 历史资料缺失或不完整 | 未能确认历史 XcodeGen 配置，本教程使用独立示例提供可复制的配置。 |
| 本教程独立示例 | 使用 XcodeGen、路径触发、原生白名单桥接、有限后台请求、单条原生回复文件和本地通知。当前交付未执行本示例的云端 Xcode 编译或 iPhone 真机验收。 |

## 2. 所需工具、账户及准备工作

1. 打开 **设置 → 通用 → 关于本机**，查看 **iOS 版本**。原生示例的部署目标为 iOS 16，本文的手机签名工具仍要求 iOS 27 或更新，两项要求独立。
2. 打开 **设置 → Wi-Fi**，接入一个能为 iPhone 提供 IPv4 的网络。点当前网络旁边的 **ⓘ**，在 IPv4 区域查看 **IP 地址**。准备过程中可关闭会与 LocalDevVPN 冲突的其他 VPN，签名完可恢复原来的设置。
3. 用 Safari 注册或登录 [GitHub](https://github.com/) 和 [Cloudflare](https://dash.cloudflare.com/)。准备一个能接收双重认证验证码的 Apple Account。若签名工具提示还需接受开发者协议，可从 [Apple Developer 账户](https://developer.apple.com/account/) 登录并完成免费注册。
4. 在 App Store 安装 [a-Shell mini](https://apps.apple.com/app/id1543537943) 和 [LocalDevVPN](https://apps.apple.com/app/id6755608044)。可使用 [a-Shell](https://apps.apple.com/app/id1473805438) 替代 mini。两个 App 在所在地区可下载是原生安装的前提。BariStore 来自上游仓库脚本，安装在 a-Shell 内。
5. 下载本示例 ZIP。在 **文件 → 浏览 → 下载项** 找到它，轻点解压，打开 `iphone-webview-starter`。GitHub 或 Cloudflare 的按钮如果在移动版折叠，展开溢出菜单，或在 Safari 的页面菜单选择 **请求桌面网站**，可横屏查看。
6. 免费 Apple Personal Team 的开发描述文件从签发起通常为 **7 天**。Apple 当前列出的上限为 **10 个 App ID、3 台测试设备、每台设备同时 3 个测试 App**，App ID 和免费设备注册也按 7 天周期到期。到期前用同一签名账户刷新。TestFlight 上传和 APNs 远程推送需要适用的 Apple 开发者资格、配置与签名能力。 [Apple 开发者账户说明](https://developer.apple.com/help/account/basics/about-your-developer-account/) · [会员功能](https://developer.apple.com/programs/whats-included/) · [iOS 能力支持](https://developer.apple.com/help/account/reference/supported-capabilities-ios/)

## 3. 使用 AI 在手机上开发网页 App

本示例把页面结构放在 `web/index.html`，样式放在 `web/style.css`，按钮与本地读写放在 `web/app.js`。数据只有 `web/sample.json` 中的一条公开文本。清单和图标供主屏幕使用。先原样跑通，再尝试更改回复。

1. 在 **文件** 中解压素材。正文末尾附了可逐个复制的文本文件。二进制图标在 ZIP 的 `web/` 中。
2. 若想用 AI 修改，在手机上提供要改的那一个文件。可直接复制这段要求。

   > 给我一个适合 iPhone 屏幕的静态网页。只修改我给你的文件，输出完整文件。保留现有文件路径和桥接命令，使用 HTML、CSS、JavaScript，无外部库。网页模式继续从同源 sample.json 取数据。所有显示的回复用 textContent，API 密钥留在服务端。

3. 提交并部署后，在 Safari 打开入口。看到「网页模式」后点 **获取示例回复**。预期显示示例回复，再刷新仍可读到近期保存的回复。
4. Safari 打开生产站点，点 **分享 → 添加到主屏幕**，开启 **作为网页 App 打开（Open as Web App）**，点 **添加**。打开新增图标可从主屏进入网页。此示例需要网络加载页面和新回复，Safari 模式的本地记录与原生壳的记录各自保存。 [iPhone Safari 主屏幕网页](https://support.apple.com/guide/iphone/open-as-web-app-iphea86e5236/27/ios/27)

## 4. 创建 GitHub 仓库

1. Safari 打开 [GitHub 新建仓库](https://github.com/new)。在 **Repository name** 填 `iphone-webview-starter`，选择 **Public** 发布独立示例，或选 **Private** 学习。私有仓库使用 macOS runner 会消耗账户的计算额度，可在 GitHub 的 **Settings → Billing and licensing** 查看。在 **Add README** 处勾选初始化，点 **Create repository**。
2. 仓库 **Code** 页选择 **Add file → Create new file**。在文件名栏输入 `web/index.html` 整条路径，粘贴附录中的完整内容。点 **Commit changes…**，填写 `Add webpage`，选择直接提交到 `main`，再点 **Commit changes**。按同样方法创建其余网页文本文件。路径中的 `/` 会创建目录。
3. 进入仓库的 `web` 目录，点 **Add file → Upload files → choose your files**。在 iPhone 的文件选择器找到两个 PNG，上传后点 **Commit changes**。预期 `web/` 里能看到本教程目录表中的八个文件。
4. 创建 `ios/App.swift`、`ios/Info.plist`、`ios/project.yml`。根目录可上传 `LICENSE`，初始 `README.md` 可点铅笔替换为教程。**先暂缓创建工作流文件**，直到站点可访问且 `SITE_URL` 已配置。
5. 公开仓库内的源码、提交记录及编译产物可按仓库权限被别人读取。这里仅提交示例。切勿将账户资料、现有项目私有文件或运行时凭据粘贴进去。 [GitHub 创建文件](https://docs.github.com/en/repositories/working-with-files/managing-files/creating-new-files) · [GitHub 上传文件](https://docs.github.com/en/repositories/working-with-files/managing-files/adding-a-file-to-a-repository)

## 5. 部署网页与配置访问地址

1. 登录 [Cloudflare 控制台](https://dash.cloudflare.com/)，打开 **Workers & Pages → Create application → Pages → Connect to Git**。新界面也可能显示 **Get started → Import an existing Git repository**。选择 GitHub，安装 Cloudflare 的 GitHub 集成。授权时可选 **Only select repositories**，勾选刚创建的示例仓库。
2. 选仓库并点 **Begin setup**。填写下表。站点名称已占用时换一个。点 **Save and Deploy**。

   | 配置 | 填写 |
   | --- | --- |
   | Project name | `pocket-web-demo` 或自己的可用示例名 |
   | Production branch | `main` |
   | Framework preset | `None` |
   | Build command | 留空 |
   | Build output directory | `web` |
   | Root directory | 留空，使用仓库根目录 |

3. 在 **Deployments** 找到成功的生产部署。点 **Visit site** 或复制生产域名。用 Safari 分别打开根地址和其后的 `/sample.json`。前者出现界面，后者出现含 `reply` 的 JSON。若首页打不开，检查输出目录内的 `index.html`；若 JSON 返回了 HTML，检查实际文件名和部署路由。
4. 复制生产站点根地址，例如 `https://pocket-web-demo.pages.dev/`。在 GitHub 仓库点 **Settings → Secrets and variables → Actions → Variables → New repository variable**。Name 填 `SITE_URL`，Value 粘贴实际地址，点 **Add variable**。使用根域名和 HTTPS，避免预览地址、自定义路径与查询参数。
5. Pages 用于静态部署。需要 API 或 OAuth 时，可另建 Worker，或使用 Pages Functions 承接同源 API。单独建立 Worker 静态站时，可用 Workers 的 Git 部署和静态资源配置将目录设为 `./web`，再把实际 `*.workers.dev` 根地址填给工作流。示例主线采用 Pages，避免为静态页面额外配置部署命令。Pages Free 当前文档列出每月 500 次构建，预览构建也要计入安排。 [Pages Git 部署](https://developers.cloudflare.com/pages/get-started/git-integration/) · [Pages 限额](https://developers.cloudflare.com/pages/platform/limits/) · [Workers 静态资源](https://developers.cloudflare.com/workers/static-assets/)

## 6. 创建 Swift 原生 App 壳

1. 确认 GitHub 的 `ios/` 目录有三份文件。正文末尾给出了完整内容。
2. 打开 `ios/project.yml`，点铅笔，将示例 `org.example.pocketweb` 改成自己的一段唯一标识，如 `org.example.reader42.pocketweb`。使用字母、数字和点。原生首次安装时固定下来，供以后覆盖。
3. `App.swift` 用 UIKit 的 `SceneDelegate` 创建窗口及控制器。托管站点地址通过打包时写入的 `Info.plist` 字段读取。原生显示名称在 `CFBundleDisplayName`。示例没有原生图标资源集，主屏原生图标使用系统占位；`web/` 的 PNG 供网页主屏图标使用。
4. 示例采用 UIKit 的单场景生命周期，`AppDelegate` 注册通知回调，`SceneDelegate` 挂载 WKWebView。使用 iOS 27 SDK 构建时，Apple 要求采用场景生命周期。 [Apple UIKit 场景生命周期](https://developer.apple.com/documentation/uikit/transitioning-to-the-uikit-scene-based-life-cycle)

## 7. 配置 WKWebView 与原生桥接

浏览器端用 `window.webkit.messageHandlers.demo.postMessage({ command: "status" })` 发送消息。Swift 使用有返回值的 `WKScriptMessageHandlerWithReply`，可直接回传状态。打开同一站点的 Safari 不会出现原生按钮。

| 网页命令 | Swift 行为 |
| --- | --- |
| `status` | 返回当前状态与上次保存的回复 |
| `request` | 先落盘，再启动一次固定端点的原生 HTTPS 请求 |
| `permission` | 请求系统本地通知授权 |
| `testNotification` | 安排一条约四秒后的本地通知 |

只允许配置的 HTTPS 主机及默认 HTTPS 端口，只接收主框架发送的已知命令，拒绝将任意 URL 交给原生请求。Cloudflare 的 `_headers` 进一步限制脚本、连接及框架来源。托管源有发布权限的人也能修改页面，因此须控制站点发布权限。部署第三方代码前检查桥接面，秘钥放服务端。

## 8. 使用 XcodeGen 管理 iOS 工程

`ios/project.yml` 定义项目、应用目标、Swift 版本、Bundle ID 和部署目标。原生项目由 Actions 执行 `xcodegen generate --spec project.yml` 生成。预期生成 `PocketWeb.xcodeproj` 和 `PocketWeb` scheme。提交 `project.yml` 及源码即可。

XcodeGen 版本由 runner 现有工具或 Homebrew 提供。构建日志打印 Xcode 与 XcodeGen 版本。需要更严格的可复现构建时，可根据一次成功运行锁定 runner 的 Xcode 版本、上游 XcodeGen 发布版本及 action 提交 SHA。 [XcodeGen](https://github.com/yonaskolb/XcodeGen) · [XcodeGen 配置规格](https://github.com/yonaskolb/XcodeGen/blob/master/Docs/ProjectSpec.md)

## 9. 配置 GitHub Actions 云端编译

1. 完成第 5 章后，回到 GitHub 仓库 **Code → Add file → Create new file**。将完整路径 `.github/workflows/build-ios.yml` 粘贴到文件名栏，粘贴附录完整 YAML，提交到 `main`。若 Safari 文件列表未显示点开头的目录，这个入口仍能创建。
2. 打开 **Actions → Build unsigned iOS IPA**。首次看到启用按钮时由仓库所有者点启用。提交工作流后会触发一次。要手动运行，点 **Run workflow**，Branch 选 `main`，再点绿色 **Run workflow**。
3. 点进这条运行，选择 `build`。依次看站点校验、XcodeGen、`xcodebuild`、IPA 打包与上传。绿色完成表示构建并上传成功。工作流使用标准 `macos-15` runner 与 `iphoneos` SDK。 [手动运行工作流](https://docs.github.com/en/actions/how-tos/manage-workflow-runs/manually-run-a-workflow) · [macos-15 runner 镜像](https://github.com/actions/runner-images/blob/main/images/macos/macos-15-Readme.md)

## 10. 构建并下载 unsigned IPA

1. 打开已成功的运行页 **Summary → Artifacts → PocketWeb-unsigned**。使用登录 GitHub 的 Safari。若没有文件，点运行看 **Upload artifact** 日志。
2. Safari 提示下载时点 **下载**。在 **文件 → 浏览 → 下载项** 轻点 `PocketWeb-unsigned.zip` 解压。打开解压目录，找到 `PocketWeb-unsigned.ipa` 和 `SHA256SUMS.txt`。导入时选 **内层 IPA**，保留其扩展名。
3. IPA 格式内部是压缩包，条目为 `Payload/PocketWeb.app/`。工作流检查压缩包和预期签名文件、生成 SHA-256。可在 a-Shell mini 从手机文件选择器进入该目录，例如用 `pickFolder` 选择解压目录后执行下面命令。若本版本提供 `shasum`，也可用 `shasum -a 256 -c SHA256SUMS.txt`。

   ```sh
   python3 -c "import hashlib,pathlib; print(hashlib.sha256(pathlib.Path('PocketWeb-unsigned.ipa').read_bytes()).hexdigest())"
   ```

4. 比较输出和校验文件中的 64 位十六进制值。匹配表示下载内容与该次构建相符。来源可信还取决于仓库、构建配置和运行本身。产物保留 7 天，下载后可在「文件」保留一份。 [下载 Actions artifacts](https://docs.github.com/en/actions/how-tos/manage-workflow-runs/download-workflow-artifacts)

## 11. 使用手机完成签名与安装

以下按当前 BariStore 上游流程填写。按钮会随翻译和版本变化，括号内为公开文档中的英文入口。

1. 打开 **LocalDevVPN**，点 **Connect／连接**；第一次出现添加 VPN 配置的系统弹窗时点 **允许**，按要求通过设备认证。确认 App 或设置显示已连接，再回到 **a-Shell mini**。
2. 在 a-Shell mini 首次终端界面，核对下载地址是上游 `barismd.github.io/BariStore`。执行官方安装命令，完成后打开 BariStore。希望先阅读脚本，可以用 Safari 打开 [安装脚本](https://barismd.github.io/BariStore/install.sh) 与 [对应源码](https://github.com/barismd/BariStore/blob/main/docs/install.sh)。

   ```sh
   curl -fsSL https://barismd.github.io/BariStore/install.sh | sh
   baristore
   ```

3. 按启动引导允许 **本地网络**。若曾拒绝，打开 **设置 → 隐私与安全性 → 本地网络**，开启 a-Shell mini 的开关。连接 Wi-Fi 与 LocalDevVPN 后，按向导提示打开开发者模式，见第 12 章。重启后重新打开所需 App，再运行 `baristore`。
4. 在 BariStore 点 **Start pairing**。按工具引导切到 **设置 → 隐私与安全性 → 开发者模式 → Pair with BariStore**。按提示输设备密码，读取 BariStore 配对画中画或页面中的 **6 位配对码**，在设置提示框输入。回到 a-Shell mini，预期看到 **Paired**。这一步的 6 位码用于设备配对，和下一步的 Apple 双重认证码分开使用。
5. 在 BariStore 设置向导登录自己的 Apple Account，按提示输入 Apple 双重认证码。提交给工具前自行核对来源。上游说明它会联系 Apple 与可配置的 anisette 服务，配对记录和签名密钥保存在 a-Shell 的本地目录。勿将密码、双重验证码或密钥交给聊天、网页表单和他人。
6. 在 BariStore 使用 **从文件添加 IPA** 的入口，打开 iOS「文件」选择器，选 `PocketWeb-unsigned.ipa`。打开导入的 App 条目，点 **Install／安装**，按提示使用同一签名身份和稳定的 App ID。等待签名和传输完成，该过程保持 a-Shell mini 在前台。预期 **My Apps／我的 App** 出现条目，并在主屏幕或 App 资源库找到「掌上实验台」。
7. 打开原生 App。预期显示「iOS App · Swift 原生请求」。点 **获取示例回复**，等待演示延迟和网络请求。预期显示示例回复。

[BariStore 安装与工具地址](https://barismd.github.io/BariStore/#install) · [配对流程](https://github.com/barismd/BariStore/blob/main/docs/pairing.md) · [签名及安装原理](https://github.com/barismd/BariStore/blob/main/docs/how-it-works.md)

## 12. 开启开发者模式及处理安装报错

1. 打开 **设置 → 隐私与安全性 → 开发者模式**，打开开关，点 **重新启动**。手机重启解锁后，在系统弹窗点 **打开**，再输设备密码。返回设置确认开关开启。系统何时显示这个入口取决于设备状态；如尚未出现，从 BariStore 启动配对公告，依照工具向导重新进入设置。
2. 如果首次启动 App 时出现「不受信任的开发者」并明确提示信任入口，按系统提示检查 **设置 → 通用 → VPN 与设备管理** 下与本人签名账户匹配的开发者条目，完成信任。不同版本出现的入口与提示会有差别。仍打不开时记录完整报错，回到原生安装步骤检查证书与描述文件。
3. 出现 `EHOSTUNREACH`、`No IPv4` 或一直找不到配对项，先恢复到有 IPv4 的 Wi-Fi，确认 LocalDevVPN 连接，允许本地网络并重新启动向导。配对时按画中画引导临时切进设置，其余签名、安装阶段让 a-Shell mini 保持在前台。原历史仅能确认这些类别的故障以及后续成功，单个错误和单次修复之间缺少可核对记录。
4. 配对看似成功却仍安装失败，打开 a-Shell mini 终端执行 `baristore log`。先检查工具日志中的 Wi-Fi、VPN、Apple 登录、签名、设备安装分别走到哪一步，仍失败可看 BariStore GitHub Issues。公开日志前删去设备标识、账户、路径、网络地址以及配对数据。 [Apple 开启开发者模式](https://developer.apple.com/documentation/xcode/enabling-developer-mode-on-a-device) · [BariStore 配对文档](https://github.com/barismd/BariStore/blob/main/docs/pairing.md)

## 13. 网页更新与原生版本覆盖安装

| 改动 | 手机操作 | 是否重编 IPA |
| --- | --- | --- |
| 网页界面、样式、已存在命令的网页交互、示例 JSON | GitHub 编辑 `web/`，提交后等 Pages 部署，重开网页或 App | 否 |
| Swift、桥接命令、原生权限、App 显示名及原生资源 | 编辑 `ios/` 提交，下载新 IPA 并覆盖安装 | 是 |
| 原生壳访问的站点域名 | 编辑 GitHub `SITE_URL` 变量，再手动运行构建 | 是 |
| 签名将到期，App 内容无变化 | 在 BariStore 的 **My Apps** 刷新，或用 `baristore refresh` | 否 |

覆盖前，在 `ios/project.yml` 中递增 `CURRENT_PROJECT_VERSION`，例如 `"1"` 改为 `"2"`。需要显示的新版本再改 `MARKETING_VERSION`。保留原 **Bundle ID、同一签名团队和实际签名 App ID**，在 BariStore 导入新 IPA 并选择安装原应用的更新。若工具提供自定义 ID，复用第一次安装的实际 ID。**先备份有效数据，保留已安装 App，直接覆盖。** 预期同一图标更新，应用容器通常保留。卸载、不同 ID、不同团队、网页来源变化或浏览器清数据均可能导致旧数据无法直接读取。

刷新授权只续签可运行时间。若描述文件已过期，按工具流程使用原账户重新刷新或重新签名安装。网页明明更新却仍旧时，确认看的生产部署和正确信息，检查网页缓存与客户端是否仍持有旧页面。 [BariStore 工具与刷新](https://github.com/barismd/BariStore)

## 示例工程目录与完整源码

将 ZIP 解压后可找到以下文件。GitHub 中使用相同路径，`README.md` 和 `LICENSE` 放在仓库根目录。

```text
iphone-webview-starter/
├── .github/workflows/build-ios.yml
├── .gitignore
├── LICENSE
├── README.md
├── ios/
│   ├── App.swift
│   ├── Info.plist
│   └── project.yml
└── web/
    ├── _headers
    ├── app.js
    ├── icon-192.png
    ├── icon-512.png
    ├── index.html
    ├── manifest.webmanifest
    ├── sample.json
    └── style.css
```

两个 PNG 直接从 ZIP 的 `web/` 上传。以下全文可按文件逐个复制。独立示例采用 MIT 许可证，见 `LICENSE`。

<details>
<summary><code>web/index.html</code></summary>

```html
<!doctype html>
<html lang="zh-CN">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <meta name="theme-color" content="#f5f4fa">
  <title>掌上实验台</title>
  <link rel="manifest" href="manifest.webmanifest">
  <link rel="apple-touch-icon" href="icon-192.png">
  <link rel="stylesheet" href="style.css">
  <script src="app.js" defer></script>
</head>
<body>
  <main>
    <h1>掌上实验台</h1>
    <p id="mode"></p>
    <div class="actions">
      <button id="run" type="button">获取示例回复</button>
      <button id="permission" type="button" hidden>允许本地通知</button>
      <button id="test" type="button" hidden>测试本地通知</button>
    </div>
    <p id="status" role="status" aria-live="polite"></p>
    <output id="result"></output>
  </main>
</body>
</html>
```

</details>

<details>
<summary><code>web/style.css</code></summary>

```css
:root {
  color-scheme: light dark;
  font-family: system-ui, sans-serif;
}
body { margin: 0; }
main { box-sizing: border-box; max-width: 36rem; margin: auto; padding: 2rem 1.25rem; }
h1 { margin-top: 0; }
.actions { display: flex; flex-wrap: wrap; gap: 0.65rem; }
button { font: inherit; min-height: 44px; padding: 0.5rem 0.85rem; cursor: pointer; }
button[hidden] { display: none; }
output { display: block; white-space: pre-wrap; overflow-wrap: anywhere; }
```

</details>

<details>
<summary><code>web/app.js</code></summary>

```javascript
"use strict";

const bridge = window.webkit?.messageHandlers?.demo;
const mode = document.querySelector("#mode");
const run = document.querySelector("#run");
const permission = document.querySelector("#permission");
const test = document.querySelector("#test");
const status = document.querySelector("#status");
const result = document.querySelector("#result");
let reading = false;

function show(state) {
  const labels = {
    idle: "可以开始了。",
    running: "正在请求。可切回桌面测试，稍后回到 App 查看。",
    pending: "上一次请求被中断。点击按钮重试。",
    failed: "请求失败。检查网络和站点部署后重试。",
    done: "回复已保存。"
  };
  status.textContent = labels[state.status] ?? "状态未知。";
  result.textContent = state.reply ?? "";
  run.disabled = state.status === "running";
}

async function refresh() {
  if (!bridge || document.hidden || reading) return;
  reading = true;
  try {
    show(await bridge.postMessage({ command: "status" }));
  } catch {
    status.textContent = "读取原生状态失败。";
  } finally {
    reading = false;
  }
}

async function trigger(command) {
  try {
    const message = await bridge.postMessage({ command });
    status.textContent = message.note ?? "";
  } catch {
    status.textContent = "操作失败。请检查系统设置后重试。";
  }
}

mode.textContent = bridge ? "iOS App · Swift 原生请求" : "网页模式 · Safari 或主屏幕网页";
if (bridge) {
  permission.hidden = false;
  test.hidden = false;
  permission.addEventListener("click", () => trigger("permission"));
  test.addEventListener("click", () => trigger("testNotification"));
  document.addEventListener("visibilitychange", refresh);
  window.addEventListener("pageshow", refresh);
  // 只在等待回复时刷新，避免覆盖通知权限操作的反馈。
  setInterval(() => { if (run.disabled) refresh(); }, 900);
  refresh();
} else {
  try {
    const saved = localStorage.getItem("demoReply");
    if (saved !== null) show({ status: "done", reply: saved });
  } catch {
    status.textContent = "此浏览器暂时无法读取本地记录。";
  }
}

run.addEventListener("click", async () => {
  run.disabled = true;
  try {
    if (bridge) {
      show(await bridge.postMessage({ command: "request" }));
    } else {
      status.textContent = "正在请求…";
      const response = await fetch("sample.json", { cache: "no-store" });
      if (!response.ok) throw new Error("HTTP " + response.status);
      const { reply } = await response.json();
      if (typeof reply !== "string") throw new Error("Invalid reply");
      result.textContent = reply;
      localStorage.setItem("demoReply", reply);
      show({ status: "done", reply });
    }
  } catch {
    run.disabled = false;
    status.textContent = "请求或保存失败。请检查网络与存储设置。";
  }
});
```

</details>

<details>
<summary><code>web/sample.json</code></summary>

```json
{"reply":"你好，这是一条来自 HTTPS 站点的示例回复。"}
```

</details>

<details>
<summary><code>web/manifest.webmanifest</code></summary>

```json
{
  "id": "./",
  "name": "掌上实验台",
  "short_name": "实验台",
  "lang": "zh-CN",
  "start_url": "./",
  "scope": "./",
  "display": "standalone",
  "background_color": "#f5f4fa",
  "theme_color": "#f5f4fa",
  "icons": [
    {"src": "icon-192.png", "sizes": "192x192", "type": "image/png"},
    {"src": "icon-512.png", "sizes": "512x512", "type": "image/png"}
  ]
}
```

</details>

<details>
<summary><code>web/_headers</code></summary>

```text
/*
  Content-Security-Policy: default-src 'self'; script-src 'self'; style-src 'self'; img-src 'self'; connect-src 'self'; frame-src 'none'; frame-ancestors 'none'; base-uri 'none'; form-action 'none'; object-src 'none'
  X-Content-Type-Options: nosniff

/sample.json
  Cache-Control: no-cache
```

</details>

<details>
<summary><code>ios/project.yml</code></summary>

```yaml
name: PocketWeb
options:
  deploymentTarget:
    iOS: "16.0"
targets:
  PocketWeb:
    type: application
    platform: iOS
    sources:
      - path: App.swift
    settings:
      base:
        PRODUCT_BUNDLE_IDENTIFIER: org.example.pocketweb
        INFOPLIST_FILE: Info.plist
        GENERATE_INFOPLIST_FILE: NO
        SWIFT_VERSION: "5.0"
        TARGETED_DEVICE_FAMILY: "1"
        MARKETING_VERSION: "1.0"
        CURRENT_PROJECT_VERSION: "1"
        CODE_SIGNING_ALLOWED: NO
```

</details>

<details>
<summary><code>ios/Info.plist</code></summary>

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key><string>$(DEVELOPMENT_LANGUAGE)</string>
  <key>CFBundleDisplayName</key><string>掌上实验台</string>
  <key>CFBundleExecutable</key><string>$(EXECUTABLE_NAME)</string>
  <key>CFBundleIdentifier</key><string>$(PRODUCT_BUNDLE_IDENTIFIER)</string>
  <key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
  <key>CFBundleName</key><string>$(PRODUCT_NAME)</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$(MARKETING_VERSION)</string>
  <key>CFBundleVersion</key><string>$(CURRENT_PROJECT_VERSION)</string>
  <key>DemoSiteURL</key><string>https://example.invalid/</string>
  <key>LSRequiresIPhoneOS</key><true/>
  <key>UIApplicationSceneManifest</key>
  <dict>
    <key>UIApplicationSupportsMultipleScenes</key><false/>
    <key>UISceneConfigurations</key>
    <dict>
      <key>UIWindowSceneSessionRoleApplication</key>
      <array>
        <dict>
          <key>UISceneConfigurationName</key><string>Default Configuration</string>
          <key>UISceneDelegateClassName</key><string>$(PRODUCT_MODULE_NAME).SceneDelegate</string>
        </dict>
      </array>
    </dict>
  </dict>
  <key>UILaunchScreen</key><dict/>
  <key>UISupportedInterfaceOrientations</key>
  <array><string>UIInterfaceOrientationPortrait</string></array>
</dict>
</plist>
```

</details>

<details>
<summary><code>ios/App.swift</code></summary>

```swift
import Foundation
import UIKit
import UserNotifications
import WebKit

@main
final class AppDelegate: UIResponder, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }
}

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(
        _ scene: UIScene, willConnectTo session: UISceneSession,
        options connectionOptions: UIScene.ConnectionOptions
    ) {
        guard let windowScene = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene: windowScene)
        window.rootViewController = DemoController()
        self.window = window
        window.makeKeyAndVisible()
    }
}

private struct SavedReply: Codable {
    var status: String
    var reply: String?
}

private struct SampleReply: Decodable {
    let reply: String
}

private final class RejectRedirects: NSObject, URLSessionTaskDelegate {
    func urlSession(
        _ session: URLSession, task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping (URLRequest?) -> Void
    ) {
        completionHandler(nil)
    }
}

@MainActor
private final class WebBridge: NSObject, WKScriptMessageHandlerWithReply {
    weak var controller: DemoController?

    func userContentController(
        _ userContentController: WKUserContentController,
        didReceive message: WKScriptMessage,
        replyHandler: @escaping (Any?, String?) -> Void
    ) {
        guard let controller else {
            replyHandler(nil, "App unavailable")
            return
        }
        controller.receive(message, reply: replyHandler)
    }
}

private final class DemoController: UIViewController, WKNavigationDelegate {
    private lazy var siteURL: URL? = {
        guard let value = Bundle.main.object(forInfoDictionaryKey: "DemoSiteURL") as? String,
              let url = URL(string: value), url.scheme == "https",
              url.host != nil, url.user == nil, url.password == nil,
              url.port == nil, url.path == "" || url.path == "/",
              url.query == nil, url.fragment == nil else { return nil }
        return url
    }()

    private let storageURL = URL.applicationSupportDirectory.appendingPathComponent("reply.json")
    private lazy var state: SavedReply = {
        guard let data = try? Data(contentsOf: storageURL),
              let saved = try? JSONDecoder().decode(SavedReply.self, from: data) else {
            return SavedReply(status: "idle")
        }
        return saved
    }()
    private let session = URLSession(
        configuration: .ephemeral, delegate: RejectRedirects(), delegateQueue: nil
    )
    private var requestTask: Task<Void, Never>?
    private var backgroundID: UIBackgroundTaskIdentifier = .invalid
    private var webView: WKWebView?
    private let errorLabel = UILabel()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        errorLabel.numberOfLines = 0
        errorLabel.textAlignment = .center
        pin(errorLabel, inset: 20)
        guard let siteURL else {
            errorLabel.text = "请在 GitHub Actions 配置 SITE_URL 后重建。"
            return
        }

        let configuration = WKWebViewConfiguration()
        let bridge = WebBridge()
        bridge.controller = self
        configuration.userContentController.addScriptMessageHandler(
            bridge, contentWorld: .page, name: "demo"
        )
        let browser = WKWebView(frame: .zero, configuration: configuration)
        browser.navigationDelegate = self
        webView = browser
        pin(browser, inset: 0)
        view.bringSubviewToFront(errorLabel)
        errorLabel.isHidden = true
        browser.load(URLRequest(url: siteURL, cachePolicy: .reloadRevalidatingCacheData))
    }

    private func pin(_ child: UIView, inset: CGFloat) {
        view.addSubview(child)
        child.translatesAutoresizingMaskIntoConstraints = false
        let safe = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            child.topAnchor.constraint(equalTo: safe.topAnchor, constant: inset),
            child.bottomAnchor.constraint(equalTo: safe.bottomAnchor, constant: -inset),
            child.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: inset),
            child.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -inset)
        ])
    }

    private func allows(_ url: URL?) -> Bool {
        guard let url, let siteURL else { return false }
        return url.scheme == "https" && url.host?.lowercased() == siteURL.host?.lowercased()
            && (url.port ?? 443) == 443 && url.user == nil && url.password == nil
    }

    func webView(
        _ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
        decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
    ) {
        decisionHandler(action.targetFrame?.isMainFrame == true && allows(action.request.url)
            ? .allow : .cancel)
    }

    func webView(
        _ webView: WKWebView, decidePolicyFor response: WKNavigationResponse,
        decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void
    ) {
        decisionHandler(response.isForMainFrame && allows(response.response.url) ? .allow : .cancel)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        webView.reload()
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        errorLabel.isHidden = true
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!,
                 withError error: Error) {
        guard (error as NSError).code != NSURLErrorCancelled else { return }
        errorLabel.text = "网页加载失败。检查网络和站点地址，再重新打开 App。"
        errorLabel.backgroundColor = .systemBackground
        errorLabel.isHidden = false
    }

    // WKWebView 的消息回调在主线程。异步工作通过控制器继承主 actor。
    func receive(_ message: WKScriptMessage, reply: @escaping (Any?, String?) -> Void) {
        guard let siteURL, message.webView === webView, message.frameInfo.isMainFrame,
              allows(message.frameInfo.request.url),
              message.frameInfo.securityOrigin.protocol == "https",
              message.frameInfo.securityOrigin.host.lowercased() == siteURL.host?.lowercased(),
              [0, 443].contains(message.frameInfo.securityOrigin.port),
              let body = message.body as? [String: String],
              body.count == 1, let command = body["command"] else {
            reply(nil, "Untrusted message")
            return
        }

        switch command {
        case "status":
            reply(snapshot(), nil)
        case "request":
            do {
                try startRequest()
                reply(snapshot(), nil)
            } catch {
                reply(nil, "Could not save the request")
            }
        case "permission":
            Task {
                do {
                    let allowed = try await UNUserNotificationCenter.current()
                        .requestAuthorization(options: [.alert, .sound])
                    reply(["note": allowed ? "已允许通知。" : "通知权限未开启。"], nil)
                } catch {
                    reply(nil, "Notification permission failed")
                }
            }
        case "testNotification":
            Task {
                do {
                    try await addNotification(message: "这条通知由这部 iPhone 发出。", delay: 4)
                    reply(["note": "测试通知已安排，约四秒后送达。"], nil)
                } catch {
                    reply(nil, "Notifications unavailable")
                }
            }
        default:
            reply(nil, "Unknown command")
        }
    }

    private func snapshot() -> [String: String] {
        let status = requestTask != nil ? "running" : state.status
        return ["status": status, "reply": state.reply ?? ""]
    }

    private func save(_ newState: SavedReply) throws {
        try FileManager.default.createDirectory(
            at: storageURL.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        let data = try JSONEncoder().encode(newState)
        try data.write(to: storageURL, options: .atomic)
        state = newState
    }

    private func startRequest() throws {
        guard requestTask == nil, let siteURL else { return }
        let endpoint = siteURL.appendingPathComponent("sample.json")
        try save(SavedReply(status: "pending", reply: state.reply))
        backgroundID = UIApplication.shared.beginBackgroundTask(withName: "Fetch demo reply") {
            [weak self] in
            MainActor.assumeIsolated {
                self?.requestTask?.cancel()
                self?.endBackgroundTask()
            }
        }

        requestTask = Task {
            defer {
                requestTask = nil
                endBackgroundTask()
            }
            do {
                // 留出切回桌面的时间。实际产品应移除此演示延迟。
                try await Task.sleep(nanoseconds: 3_000_000_000)
                let request = URLRequest(
                    url: endpoint, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 12
                )
                let (data, response) = try await session.data(for: request)
                try Task.checkCancellation()
                guard let http = response as? HTTPURLResponse, http.statusCode == 200,
                      allows(http.url), data.count <= 16_384 else { throw URLError(.badServerResponse) }
                let reply = try JSONDecoder().decode(SampleReply.self, from: data).reply
                try save(SavedReply(status: "done", reply: reply))
                if view.window?.windowScene?.activationState != .foregroundActive {
                    try? await addNotification(message: "示例回复已保存。", delay: nil)
                }
            } catch {
                // Interrupted or force-quit work remains pending on disk.
                if !Task.isCancelled {
                    try? save(SavedReply(status: "failed", reply: state.reply))
                }
            }
        }
    }

    private func endBackgroundTask() {
        guard backgroundID != .invalid else { return }
        UIApplication.shared.endBackgroundTask(backgroundID)
        backgroundID = .invalid
    }

    private func addNotification(message: String, delay: TimeInterval?) async throws {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        guard [.authorized, .provisional, .ephemeral].contains(settings.authorizationStatus) else {
            throw CocoaError(.userCancelled)
        }
        let content = UNMutableNotificationContent()
        content.title = "掌上实验台"
        content.body = message
        content.sound = .default
        let trigger = delay.map { UNTimeIntervalNotificationTrigger(timeInterval: $0, repeats: false) }
        try await center.add(UNNotificationRequest(
            identifier: UUID().uuidString, content: content, trigger: trigger
        ))
    }
}
```

</details>

<details>
<summary><code>.github/workflows/build-ios.yml</code></summary>

```yaml
name: Build unsigned iOS IPA

on:
  workflow_dispatch:
  push:
    branches: [main]
    paths:
      - 'ios/**'
      - '.github/workflows/build-ios.yml'

permissions:
  contents: read

concurrency:
  group: ios-ipa-${{ github.ref }}
  cancel-in-progress: true

jobs:
  build:
    runs-on: macos-15
    timeout-minutes: 20
    env:
      SITE_URL: ${{ vars.SITE_URL }}
    steps:
      - name: Checkout
        uses: actions/checkout@v5
        with:
          persist-credentials: false

      - name: Validate the configured website
        shell: bash
        run: |
          if [[ ! "$SITE_URL" =~ ^https://[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+/?$ ]] ||
             [[ "$SITE_URL" == https://example.invalid* ]]; then
            echo "::error::Set the SITE_URL repository variable to your deployed HTTPS site root."
            exit 1
          fi
          curl --fail --silent --show-error --max-time 15 "${SITE_URL%/}/sample.json" -o "$RUNNER_TEMP/sample.json"
          python3 -c 'import json, sys; assert isinstance(json.load(open(sys.argv[1]))["reply"], str)' "$RUNNER_TEMP/sample.json"

      - name: Prepare XcodeGen
        shell: bash
        run: |
          xcodebuild -version
          if ! command -v xcodegen >/dev/null; then
            brew install xcodegen
          fi
          xcodegen --version

      - name: Generate and compile for iPhone
        working-directory: ios
        shell: bash
        run: |
          xcodegen generate --spec project.yml
          xcodebuild -project PocketWeb.xcodeproj -scheme PocketWeb \
            -configuration Release -sdk iphoneos -destination 'generic/platform=iOS' \
            -derivedDataPath "$RUNNER_TEMP/PocketWebBuild" \
            CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO DEVELOPMENT_TEAM="" build

      - name: Package and verify unsigned IPA
        shell: bash
        run: |
          app="$RUNNER_TEMP/PocketWebBuild/Build/Products/Release-iphoneos/PocketWeb.app"
          test -f "$app/PocketWeb"
          test ! -e "$app/embedded.mobileprovision"
          test ! -d "$app/_CodeSignature"
          plutil -replace DemoSiteURL -string "${SITE_URL%/}/" "$app/Info.plist"
          test "$(plutil -extract DemoSiteURL raw "$app/Info.plist")" = "${SITE_URL%/}/"
          mkdir -p "$RUNNER_TEMP/ipa-stage/Payload" "$GITHUB_WORKSPACE/out"
          ditto "$app" "$RUNNER_TEMP/ipa-stage/Payload/PocketWeb.app"
          cd "$RUNNER_TEMP/ipa-stage"
          ditto -c -k --keepParent Payload "$GITHUB_WORKSPACE/out/PocketWeb-unsigned.ipa"
          cd "$GITHUB_WORKSPACE/out"
          unzip -tq PocketWeb-unsigned.ipa
          shasum -a 256 PocketWeb-unsigned.ipa > SHA256SUMS.txt

      - name: Upload artifact
        uses: actions/upload-artifact@v4
        with:
          name: PocketWeb-unsigned
          path: |
            out/PocketWeb-unsigned.ipa
            out/SHA256SUMS.txt
          if-no-files-found: error
          retention-days: 7
          compression-level: 0
```

</details>

<details>
<summary><code>.gitignore</code></summary>

```gitignore
.DS_Store
ios/*.xcodeproj/
out/
*.ipa
*.p12
*.mobileprovision
```

</details>

<details>
<summary><code>LICENSE</code></summary>

```text
MIT License

Copyright (c) 2026 PocketWeb Starter contributors

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

</details>

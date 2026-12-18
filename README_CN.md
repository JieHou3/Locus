# Locus

<p align="center"><a href="README.md">English</a> | <strong>简体中文</strong></p>

免费开源的 iPhone 系统级虚拟定位工具（基于 [ChrisMack32/Locus](https://github.com/ChrisMack32/Locus) 增强开发，新增 **一键启动 / 一键关闭**、**Apple 快捷指令原生动作（App Intents）**、**URL Scheme** 与 GitHub 自动发布免解压 `.ipa`）。支持地图选点、地点搜索、路线模拟，以及通过系统快捷指令一键启动/恢复定位——Locus 通过苹果**开发者定位服务**将坐标直接注入 `locationd`，因此系统地图和各类 App 都能识别修改后的 GPS（不会像普通 Wi‑Fi 定位修改那样在室外被真实 GPS 覆盖）。

<p align="center">
  <img src="docs/screenshots/map.png" alt="Locus 地图选点" width="180" />
  <img src="docs/screenshots/spoofing.png" alt="Locus 3D 模拟定位" width="180" />
  <img src="docs/screenshots/joystick.png" alt="Locus 虚拟摇杆" width="180" />
  <img src="docs/screenshots/route.png" alt="Locus 路线导航" width="180" />
</p>

## 功能特性

- **Apple 快捷指令一键启停（`AppIntents`）** — 配合系统「快捷指令」，点一下自动完成 `LocalDevVPN` 开关、无 Wi‑Fi 时自动开关蜂窝网络以及传送/停止定位
- **App 内快捷按钮（`⚡ Quick` / `⏹ Quick Stop`）** — 底部控制栏一键传送到默认收藏位置或停止定位；若 VPN 未连接会自动跳转到 `LocalDevVPN` 并在切回 Locus 后自动完成传送
- **URL Scheme 快捷触发** — 支持 `locus://start`、`locus://start?favorite=...`、`locus://start?lat=...&lon=...`、`locus://stop`
- 一键传送（地图点选或搜索地点）
- 实时虚拟摇杆 — 支持步行 / 跑步 / 骑行 / 驾车及自然速度微调
- 基于 MapKit 的真实道路与步道路线模拟
- 支持手绘轨迹与 GPX 导入 / 导出
- 后台保活 + 顶部实时状态栏 + 断线提醒通知
- 收藏与历史记录（在 **Places** 列表向左滑动删除/重命名，**向右滑动可设为 Default 默认一键位置**）
- 首次使用引导流程
- 完全本地运行 — 无统计上报、无账号、不上传任何数据

---

## 下载与安装

完整初始化步骤可参考 [SETUP.md](SETUP.md)。本仓库每次推送到 `main` 都会自动编译并发布**免解压的 `Locus.ipa`**：

- **Releases 页面**：<https://github.com/JieHou3/Locus/releases>
- **免解压直链**：[`Locus.ipa`](https://github.com/JieHou3/Locus/releases/latest/download/Locus.ipa)（iPhone Safari 打开即可直接下载，无需解压 zip）
- 备用方式：也可在仓库顶部 **Actions** → 最新成功的 **Build IPA** → 页面底部 **Artifacts** 下载 `Locus-ipa` 后解压。
- Bundle ID：`com.chrismack.locus`

> **快捷指令使用必读**：请使用 **SideStore / AltStore / Feather / Sideloadly** 将 `Locus.ipa` **直接侧载安装到 iPhone 桌面**，不要装在 LiveContainer 内部——因为 iOS 系统「快捷指令」只能识别独立安装在桌面上的 App Intents 动作。
>
> **SideStore 覆盖安装提示**：如果安装时提示 `The bundle ID "com.chrismack.locus" does not match the one specified by the source ("Locus")`，请先删除桌面上的旧版 Locus、清掉 SideStore 里的旧缓存记录（以及包含 Locus 的第三方源），再在 SideStore → **My Apps** 点左上角 **`+`** 选择刚下载的 `Locus.ipa` 全新安装。

### LiveContainer 说明

如果你不需要快捷指令功能、选择装在 LiveContainer 内使用，文件选择器可能会失效，可用以下任一方式导入配对文件：

1. 长按 **Locus** → **Settings** → 开启 **Fix File Picker** 后重试导入。
2. 将配对文件共享到 **LiveContainer → Locus**。
3. 复制 `RPPairing` plist 文件内容 → 在 Locus 的引导页或设置里点击 **Paste RPPairing from clipboard**。

---

## 一键启动与一键关闭（快捷指令配置指南）

### 一键下载预置快捷指令（免手动编排）

如果你不想手动一步步拼动作，直接在 iPhone Safari 点击下面两个链接即可下载并导入已签名的 `.shortcut` 快捷指令：

- **一键开启定位**：[`Locus-Start.shortcut`](https://github.com/JieHou3/Locus/releases/latest/download/Locus-Start.shortcut)
- **一键关闭定位**：[`Locus-Stop.shortcut`](https://github.com/JieHou3/Locus/releases/latest/download/Locus-Stop.shortcut)

> **导入说明**：
> 1. 这两个文件已通过苹果原生 `shortcuts sign --mode anyone` 签名，iPhone 可直接识别导入。
> 2. 导入时（或在快捷指令编辑页中）根据提示为 `设定 VPN / Set VPN` 动作选择一次 **`LocalDevVPN`**（每台 iPhone 上的 VPN 配置 ID 不同，需要本机选择一次）。
> 3. 预置快捷指令内部通过 `locus://start` 和 `locus://stop` 触发（为了兼容所有 SideStore / AltStore 个人免费签名后缀，做到下载即用）；如果你想在后台完全静默运行、不切回 Locus 前台界面，可以在快捷指令编辑页里把 `打开 URL` 动作替换成 Locus 原生的 `Start Teleport` / `Stop Teleport` 动作（详见下方手动教程）。

你也可以按下方步骤使用内置 **App Intents**（`Start Teleport`、`Stop Teleport`、`Teleport to Coordinates`、`Is Spoofing`）手动搭建或微调：

- **无 Wi‑Fi 时（仅蜂窝网络）**：自动连接 `LocalDevVPN` → 自动关闭蜂窝数据 → 传送到默认收藏位置 → **等待传送成功后**自动恢复蜂窝数据
- **有 Wi‑Fi 时**：自动连接 `LocalDevVPN` → 跳过蜂窝数据开关 → 直接传送到默认收藏位置
- **一键停止**：停止位置模拟（`Stop Teleport`）→ 自动断开 `LocalDevVPN`

### 一、在 Locus 中确认默认收藏位置

1. 安装新版 Locus 后打开，确认已完成配对（导入 **RPPairing** 文件，或 iOS 27 在设置里点击 **Pair on this iPhone** 本机配对），并在左下角星标（⭐ **Places**）至少保存一个收藏位置。
2. 默认情况下，Locus 会使用你收藏列表里的 **第一个位置**。
3. 如需指定其他收藏为默认位置：点击左下角 **⭐** 进入 **Places** → 在目标收藏上 **向右滑动** → 点击 **Default（⚡）**，该位置旁会显示 `Default` 标签。

> 提示：App 内部底部速度栏右侧也新增了 **⚡ Quick** / **⏹ Quick Stop** 按钮。连着 Wi‑Fi 时打开 App 点一下即可快速启停；如果 VPN 还没连，点 **⚡ Quick** 会自动跳转到 `LocalDevVPN` 连接，切回 Locus 后会自动完成传送。

### 二、创建快捷指令 1：「一键开启定位」

打开 iPhone 自带的 **快捷指令（Shortcuts）** App，点击右上角 **+** 新建快捷指令，命名为 **`一键开启定位`**，依次添加以下动作：

1. **连接 LocalDevVPN**
   - 搜索动作：**`设定 VPN`**（英文系统：`Set VPN`）
   - 将参数改为：**`连接`**（`Connect`）→ 选择 **`LocalDevVPN`**

2. **检测当前是否已连接 Wi‑Fi**
   - 搜索动作：**`获取网络详细信息`**（英文系统：`Get Network Details`）
   - 保持默认：获取 **`Wi‑Fi`** 的 **`网络名称`**（`Network Name`）

3. **判断是否处于无 Wi‑Fi 环境**
   - 搜索动作：**`如果`**（英文系统：`If`）
   - 点击条件，将 **`网络名称`** 设为 **`没有任何值`**（`does not have any value`）

4. **在「如果」分支内（无 Wi‑Fi 时）：关闭蜂窝 → 启动传送 → 恢复蜂窝**
   - 添加 **`设定蜂窝数据`**（`Set Cellular Data`）→ 改为 **`关闭`**（`Turn Off`）
   - 添加 **`等待`**（`Wait`）→ 设为 **`1 秒`**（给网络切换留出缓冲时间）
   - 添加 Locus 的动作：**`Start Teleport`**（可在 App 分类下找到 **Locus** → **Start Teleport**；留空 `Favorite Place` 参数会自动使用默认收藏位置，也可直接指定某个收藏地点）
   - 添加 **`设定蜂窝数据`**（`Set Cellular Data`）→ 改为 **`打开`**（`Turn On`）

5. **在「否则」分支内（已有 Wi‑Fi 时）：直接启动传送**
   - 把 **`否则`**（`Otherwise`）拖到第 4 步之后
   - 添加 Locus 的动作：**`Start Teleport`**

6. **结束判断**
   - 保留 **`结束如果`**（`End If`）

> 关键设计：`Start Teleport` 的 `openAppWhenRun` 已设为 `false`，会在后台等待 `LocalDevVPN` 隧道就绪并完成 `Teleport` 注入后再返回快捷指令，因此**只有传送成功后才会执行下一步「重新打开蜂窝数据」**，不会因为过早开启移动网络导致传送失败。

### 三、创建快捷指令 2：「一键关闭定位」

再新建一个快捷指令，命名为 **`一键关闭定位`**，依次添加以下动作：

1. **停止 Locus 模拟定位**
   - 搜索 Locus 的动作：**`Stop Teleport`**（将位置重置为真实 GPS）
2. **短暂等待**
   - 搜索动作：**`等待`**（`Wait`）→ **`1 秒`**
3. **断开 LocalDevVPN**
   - 搜索动作：**`设定 VPN`**（`Set VPN`）→ 改为 **`断开连接`**（`Disconnect`）→ 选择 **`LocalDevVPN`**

> **LocalDevVPN 断开异常排查**：部分 iOS 版本上，快捷指令的 `设定 VPN → 断开连接 LocalDevVPN` 偶尔会在首次触发时没能彻底断开。如果遇到这种情况，可以在「一键关闭定位」末尾再加一组 **`等待 1 秒`** + **`设定 VPN（切换 / 断开 LocalDevVPN）`**。

### 四、放到桌面 / 控制中心，真正实现「一键」

- **主屏幕图标**：在快捷指令编辑页点击底部共享图标 → **添加到主屏幕**，桌面直接出现两个一键图标。
- **控制中心（iOS 18+）**：下拉控制中心 → 长按空白处 → **添加控制** → 搜索 **快捷指令**，分别绑定「一键开启定位」和「一键关闭定位」。
- **桌面小组件**：长按桌面 → 添加「快捷指令」小组件，一次放两个按钮。

### 五、常见问题与 URL Scheme 参考

1. **第一次运行快捷指令时的权限弹窗**
   - 首次运行可能需要手动确认允许「快捷指令」调用 Locus 与控制 VPN / 蜂窝数据（后续会记住授权，不再打断）。
   - 为保证首次定位和位置权限正常，建议至少手动打开过一次新版 Locus 并授予「使用 App 期间 / 始终」位置权限。
2. **如果 `Start Teleport` 提示需要 RPPairing 文件**
   - 卸载重装后，请在 Locus 设置里重新完成配对（iOS 27 用本机配对，iOS 18–26 重新导入 RPPairing 文件）并重新收藏目标坐标。
3. **URL Scheme 快速参考（可选）**
   - 触发默认一键传送：`locus://start`
   - 传送到指定收藏名：`locus://start?favorite=家`
   - 传送到指定经纬度：`locus://start?lat=32.67073&lon=112.09754&name=Target`
   - 停止定位：`locus://stop`

---

## 实现原理

Locus 使用 MIT 协议的 [idevice](https://github.com/jkcoxson/idevice) FFI，通过本机开发者隧道向苹果 DVT 定位模拟服务发送指令（与 Xcode 模拟定位同一套系统机制）。

- **iOS 27+**：设置 → **Pair on this iPhone** 广播 `_remotepairing-pairable-host._tcp`，在系统 **设置 › 隐私与安全性 › 开发者模式 › Pair with Host** 中确认 6 位配对码即可，无需电脑。
- **iOS 18–26**：使用 [idevice_pair](https://github.com/jkcoxson/idevice_pair/releases) 生成一次 **RPPairing** 文件并导入 Locus。
- 同时需要安装 **[LocalDevVPN](https://apps.apple.com/us/app/localdevvpn/id6755608044)**（本机回环隧道，默认 `10.7.0.1`）。
- 启动传送时需处于 Wi‑Fi 环境（或通过上面的快捷指令临时关闭蜂窝网络），传送建立后即可切回移动网络继续保持。

### 关于 Pokémon GO 等游戏

Locus 采用与 Xcode 开发者工具相同的系统级模拟定位方式，只修改系统向各类 App 报告的 GPS 位置（如 Apple 地图、高德、微信等都会跟随）。但像 **Pokémon GO** 这类游戏会自行检测开发者模拟定位并主动拦截（例如提示“Failed to detect location”），这是该机制本身的特性而非 Bug，Locus 不会修改游戏客户端或绕过反作弊检测。

---

## 从源码编译

本地编译签名需要 Apple 开发者账号（免费或付费均可）；直接下载 Releases 里的 `Locus.ipa` 侧载则**不需要**配置开发者账号。

1. 安装 [XcodeGen](https://github.com/yonaskolb/XcodeGen)：`brew install xcodegen`
2. 在 `project.yml` 中填入你的 **Team ID**（`DEVELOPMENT_TEAM`），或生成工程后在 Xcode → Signing & Capabilities 中选择签名团队。
3. 生成并构建：

```bash
xcodegen generate
open Locus.xcodeproj
```

或使用命令行编译（将 `YOUR_TEAM_ID` 替换为你的 Team ID）：

```bash
xcodegen generate
xcodebuild -project Locus.xcodeproj -scheme Locus -configuration Release \
  -destination 'generic/platform=iOS' DEVELOPMENT_TEAM=YOUR_TEAM_ID build
```

## 开源协议

MIT 协议。基于 [ChrisMack32/Locus](https://github.com/ChrisMack32/Locus) 衍生开发，`Vendor/idevice` 使用 MIT 协议的 idevice FFI。本项目为独立开源项目，与 Mirage / Wapixel 无关。

# Locus 一键启动与一键关闭（快捷指令配置指南）

本分支在原版 Locus 基础上增加了 **Apple 快捷指令原生动作（App Intents）**、**URL Scheme** 与 **App 内快捷按钮（Quick / Quick Stop）**，配合 iOS 系统「快捷指令」即可实现：

- **无 Wi-Fi 时**：自动连接 LocalDevVPN → 自动关闭蜂窝数据 → 传送到默认收藏位置 → 等待传送成功后自动恢复蜂窝数据
- **有 Wi-Fi 时**：自动连接 LocalDevVPN → 跳过蜂窝数据开关 → 直接传送到默认收藏位置
- **一键停止**：停止位置模拟并自动断开 LocalDevVPN

---

## 一、下载与安装新版 Locus.ipa

1. 打开仓库的 **Releases** 页面：<https://github.com/JieHou3/Locus/releases>（或直接点击直链下载免解压文件：<https://github.com/JieHou3/Locus/releases/latest/download/Locus.ipa>）。
2. 在最新版本下直接下载 **`Locus.ipa`**（无需解压；备用方式：也可在仓库顶部 **Actions** → 最新成功的 **Build IPA** → 页面底部 **Artifacts** 下载 `Locus-ipa` 后解压）。
3. 使用 **SideStore / AltStore / Feather / LiveContainer / Sideloadly** 将 `Locus.ipa` 侧载安装到 iPhone。
4. 安装后打开 Locus，确认已导入 **RPPairing** 文件（或完成 iOS 27 本机配对），并在星标栏（⭐ **Places**）至少保存一个收藏位置。
   - 默认会使用你收藏列表里的 **第一个位置**。
   - 如需指定其他收藏为默认位置：在 Locus 点击左下角 **⭐** 进入 **Places** → 在目标收藏上 **向右滑动** → 点击 **Default（⚡）**，该位置旁会显示 `Default` 标签。

> 提示：App 内部底部速度栏右侧也新增了 **⚡ Quick** / **⏹ Quick Stop** 按钮。在已连 Wi-Fi 时打开 App 点一下即可快速启停；若 VPN 未连接，点 **⚡ Quick** 会自动跳转到 LocalDevVPN 连接并在切回 Locus 后自动完成传送。

---

## 二、创建快捷指令 1：「一键开启定位」

打开 iPhone 自带的 **快捷指令（Shortcuts）** App，点击右上角 **+** 新建快捷指令，命名为 **`一键开启定位`**，依次添加以下动作：

1. **连接 LocalDevVPN**
   - 搜索动作：**`设定 VPN`**（英文系统：`Set VPN`）
   - 将参数改为：**`连接`**（`Connect`）→ 选择 **`LocalDevVPN`**

2. **检测当前是否已连接 Wi-Fi**
   - 搜索动作：**`获取网络详细信息`**（英文系统：`Get Network Details`）
   - 保持默认：获取 **`Wi-Fi`** 的 **`网络名称`**（`Network Name`）

3. **判断是否处于无 Wi-Fi 环境**
   - 搜索动作：**`如果`**（英文系统：`If`）
   - 点击条件，将 **`网络名称`** 设为 **`没有任何值`**（`does not have any value`）

4. **在「如果」分支内（无 Wi-Fi 时）：关闭蜂窝 → 启动传送 → 恢复蜂窝**
   - 添加 **`设定蜂窝数据`**（`Set Cellular Data`）→ 改为 **`关闭`**（`Turn Off`）
   - 添加 **`等待`**（`Wait`）→ 设为 **`1 秒`**（给网络切换留出缓冲时间）
   - 添加 Locus 的动作：**`Start Teleport`**（可在 App 分类下找到 **Locus** → **Start Teleport**；如留空 `Favorite Place` 参数，将自动使用你的默认收藏位置，也可直接指定某个收藏地点）
   - 添加 **`设定蜂窝数据`**（`Set Cellular Data`）→ 改为 **`打开`**（`Turn On`）

5. **在「否则」分支内（已有 Wi-Fi 时）：直接启动传送**
   - 把 **`否则`**（`Otherwise`）拖到第 4 步之后
   - 添加 Locus 的动作：**`Start Teleport`**

6. **结束判断**
   - 保留 **`结束如果`**（`End If`）

> 关键点：`Start Teleport` 的 `openAppWhenRun` 已设为 `false`，它会在后台等待 LocalDevVPN 隧道就绪并完成 `Teleport` 注入后再返回快捷指令，因此**只有传送成功后才会执行下一步「重新打开蜂窝数据」**，不会因为过早开启移动网络导致传送失败。

---

## 三、创建快捷指令 2：「一键关闭定位」

再新建一个快捷指令，命名为 **`一键关闭定位`**，依次添加以下动作：

1. **停止 Locus 模拟定位**
   - 搜索 Locus 的动作：**`Stop Teleport`**（将位置重置为真实 GPS）
2. **短暂等待**
   - 搜索动作：**`等待`**（`Wait`）→ **`1 秒`**
3. **断开 LocalDevVPN**
   - 搜索动作：**`设定 VPN`**（`Set VPN`）→ 改为 **`断开连接`**（`Disconnect`）→ 选择 **`LocalDevVPN`**

> **LocalDevVPN 断开异常排查**：部分 iOS 版本上，快捷指令的 `设定 VPN → 断开连接 LocalDevVPN` 偶尔会在首次触发时没能彻底断开。如果遇到这种情况，可以在「一键关闭定位」末尾再加一组 **`等待 1 秒`** + **`设定 VPN（切换 / 断开 LocalDevVPN）`**，或改用 `localdevvpn://` 状态切换。

---

## 四、放到桌面 / 控制中心，真正实现「一键」

创建好这两个快捷指令后，任选一种方式放到随手可点的地方：

- **主屏幕图标**：在快捷指令编辑页点击底部共享图标 → **添加到主屏幕**，桌面直接出现两个一键图标。
- **控制中心（iOS 18+）**：下拉控制中心 → 长按空白处 → **添加控制** → 搜索 **快捷指令**，分别绑定「一键开启定位」和「一键关闭定位」。
- **桌面小组件**：长按桌面 → 添加「快捷指令」小组件，一次放两个按钮。

---

## 五、常见问题与注意事项

1. **第一次运行快捷指令时的权限弹窗**
   - 首次运行可能需要手动确认允许「快捷指令」调用 Locus 与控制 VPN/蜂窝数据（后续会记住授权，不再打断）。
   - 为保证首次定位和位置权限正常，建议至少手动打开过一次新版 Locus 并授予「使用 App 期间 / 始终」位置权限。
2. **如果 `Start Teleport` 提示需要 RPPairing 文件**
   - 重新侧载新版 `.ipa` 时，如果是覆盖安装通常数据会保留；如果卸载重装或更换 Bundle ID，请在 Locus 设置里重新导入 RPPairing 文件并重新收藏目标坐标。
3. **URL Scheme 快速参考（可选）**
   - 触发默认一键传送：`locus://start`
   - 传送到指定收藏名：`locus://start?favorite=家`
   - 传送到指定经纬度：`locus://start?lat=32.67073&lon=112.09754&name=Target`
   - 停止定位：`locus://stop`

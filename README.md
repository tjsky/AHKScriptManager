# AHK 脚本管理器（ScriptManager）

基于 [AutoHotkey v2](https://www.autohotkey.com/) 编写的 Windows 托盘工具，用于集中管理 `.ahk` / `.exe` 脚本。支持统一启停、自启脚本崩溃守护、全局热键、「菜单穿透」（隐藏脚本自身托盘图标后，仍可通过管理器触发其原生菜单），以及把其他目录的脚本加入管理（不移动、不改名）。

![管理器主面板](docs/main-panel.webp)

## 功能

### 启动类型

启动类型记录在 `config.ini` 的 `[Types]` 字段中，与文件名无关；右键「修改类型」即可切换，不会重命名或移动脚本文件：

| 类型 | `[Types]` 值 | 行为 |
| --- | --- | --- |
| 常规脚本 | `Normal` | 手动启动、手动关闭 |
| 一次性脚本 | `Once` | 按需启动，执行完毕后自行退出 |
| 自启脚本 | `Daemon` | 随管理器自动启动，并纳入崩溃守护 |

新发现的脚本默认按常规脚本（`Normal`）处理。旧版配置首次运行时会自动迁移：原来文件名带 `!` / `+` 前缀或登记在 `[Daemons]` 中的脚本会一次性写入 `[Types]`，之后不再看文件名前缀，也不会改动你的文件名。

### 外部脚本（其他目录的脚本）

除了 `scripts` 目录会被自动扫描外，还可以直接添加放在任意位置的脚本，不用把它们搬进 `scripts`，适合会调用相对路径、依赖原目录其他文件的脚本：

- 点击主面板下方「添加外部脚本...」、托盘右键菜单「添加外部脚本...」，或在列表空白处右键添加
- 支持多选 `.ahk` / `.exe`；路径记录在 `config.ini` 的 `[External]`，脚本本身保持原位、不被移动或重命名
- 外部脚本同样支持修改类型、全局热键、管理员运行和菜单穿透
- 列表中会显示为 `脚本名 (所在文件夹名)` 以便区分
- 右键外部脚本「移出列表」只会从管理中移除（如果开了菜单穿透会先还原脚本源码），**不会删除脚本文件**

### 崩溃守护

每 3 秒检测一次自启脚本进程，异常退出后自动重启。同一脚本在 60 秒内连续崩溃 3 次后停止重启，避免无限循环。

### 菜单穿透

开启后，管理器会向目标 `.ahk` 写入钩子代码，隐藏脚本自身托盘图标并接管菜单触发：

- 主面板右键运行中的脚本：「触发原生菜单」/「触发原生双击」
- 管理器托盘右键：「原脚本菜单」/「原脚本双击」

![菜单穿透演示](docs/menu-hook-demo.webp)

**实现机制与限制**

- 钩子代码写入 `#Requires AutoHotkey v2` 之后（若无该行则置于文件开头），前后使用 `; === AHKManager Hook Start ===` 与 `; === AHKManager Hook End ===` 标记。
- 写入前会将原文件备份至 `backup\<文件名>.<时间戳>.bak`；取消勾选时会移除标记及其中间内容，还原原脚本。
- 仅支持 `.ahk` 源码；编译后的 `.exe` 会禁用该选项。
- 开启后，直接双击运行该脚本也不会出现托盘图标，需通过管理器结束。
- 菜单与双击触发依赖自定义消息 `0x5555`，若脚本自身使用 `OnMessage(0x5555)` 可能存在冲突。

### 全局热键

右键脚本「设置快捷键」绑定组合键：

- 常规脚本：作为开关，运行中按下关闭，未运行按下启动
- 自启 / 一次性脚本：仅用于启动

### 托盘菜单与其它特性

双击托盘图标默认打开管理器面板。托盘右键菜单包含：脚本原生菜单、原生双击、运行、重启、关闭、关闭所有、脚本目录、打开管理器、重载、切换中/英文、退出并保留脚本运行 / 完全退出并结束所有脚本。

![管理器托盘右键菜单](docs/tray-menu.webp)

- 深色 / 浅色主题跟随系统
- 中 / 英文界面切换
- 可右键为指定脚本开启「以管理员权限运行」
- 支持「退出管理器 (保留脚本运行)」，重载或重启管理器时不中断已启动的脚本

## 安装与使用

### 下载编译版（推荐）

前往 [Releases](../../releases) 下载（更新日志见对应版本说明）：

- `ScriptManager.exe`：单文件可执行程序，已内嵌图标
- `AHKScriptManager-*.zip`：完整包，含 exe、ahk 源码、`favicon.ico` 及本文档

解压至固定目录即可；`scripts`、`backup` 与 `config.ini` 均存放在程序同级目录。

### 运行源码

需先安装 [AutoHotkey v2](https://www.autohotkey.com/)：

1. 下载或克隆本仓库
2. 将 `ScriptManager.ahk` 与 `favicon.ico` 放在同一目录
3. 双击运行 `ScriptManager.ahk`

### 首次使用

1. 非管理员启动时会自动触发 UAC 提权（菜单穿透与启动提权脚本需要管理员权限）。
2. 首次运行会在同级目录生成 `scripts`、`backup` 文件夹和 `config.ini`。
3. 将 `.ahk` 或 `.exe` 放入 `scripts` 目录（仅扫描两层以内，即最多一层子文件夹，避免拖慢启动），管理器会自动识别并列出；放在其他目录的脚本可以用「添加外部脚本...」加入。
4. 右键条目可执行：修改类型、设置快捷键、开启/关闭菜单穿透、以管理员权限运行、编辑脚本、定位文件；外部脚本还可「移出列表」。
5. 管理器内的「自启」仅随管理器启动；如需开机自启，将 `ScriptManager.exe` 的快捷方式放入 `shell:startup`。

## 常见问题

**未安装 AutoHotkey 能否使用？**  
仅管理 `.exe` 时可以不安装。只要 `scripts` 中包含 `.ahk` 脚本，就需要系统中有 `AutoHotkey64.exe`（按注册表 `HKLM\SOFTWARE\AutoHotkey` 及默认安装路径查找）。

**界面是英文如何切换回中文？**  
通过托盘右键菜单切换中 / 英文，设置保存在 `config.ini` 的 `[Settings] Lang`。

**`config.ini` 里包含哪些配置段？**  
- `[Types]`：各脚本的启动类型（`Normal` / `Once` / `Daemon`）
- `[External]`：手动添加的外部脚本完整路径
- `[Hotkeys]`：全局热键
- `[Hooks]`：菜单穿透状态
- `[Admin]`：以管理员运行标记
- `[Settings]`：界面语言、配置版本（`Schema`）
- `[Daemons]`：旧版自启脚本列表，仅用于首次迁移到 `[Types]`，之后不再写入

`config.ini` 采用 UTF-16 编码保存（这样 Windows INI 接口才能正确读写中文脚本路径）。升级时会自动把旧版配置转换过去；用记事本、VS Code 等编辑器直接修改即可。

## 从源码构建

安装 [AutoHotkey v2](https://www.autohotkey.com/)（自带 Ahk2Exe），或使用便携版配合 [Ahk2Exe](https://github.com/AutoHotkey/Ahk2Exe/releases) 执行：

```powershell
Ahk2Exe.exe /in ScriptManager.ahk /out ScriptManager.exe /base "C:\Program Files\AutoHotkey\v2\AutoHotkey64.exe" /icon favicon.ico /silent
```

版本信息写在脚本头部的 `;@Ahk2Exe-Set*` 指令中。

给仓库推送 `v*` 格式的 tag（如 `v1.0.0`）会触发 GitHub Actions，自动使用指定版本的 AutoHotkey v2 与 Ahk2Exe 编译、将版本号同步为 tag，并发布包含 exe、ahk 源码和完整压缩包的 Release。

## 许可

[MIT License](LICENSE)

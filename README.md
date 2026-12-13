<div align="center">

# Cua Spaces 简体中文汉化工具 (`cua-spaces-hans`)

**macOS 安全简体中文汉化方案 · 100% 正文隔离 · 内置「文/A」一键中英热切换 · APFS 零空间无损还原**

[![Platform](https://img.shields.io/badge/platform-macOS-000000?logo=apple&logoColor=white)](https://github.com/ranzong-ai/cua-spaces-hans)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](./LICENSE)
[![Upstream PR](https://img.shields.io/badge/Upstream%20i18n-trycua%2Fcua%238983-2ea44f)](https://github.com/trycua/cua/pull/8983)

在官方正式合入 [trycua/cua#8983](https://github.com/trycua/cua/pull/8983) 之前，为 macOS 版 **Cua Spaces** 提供接近原生体验、安全可逆的简体中文（`zh-Hans`）本地化与快捷切换增强。

</div>

---

## 核心特性

- **100% 正文隔离**：顺应 Cua Spaces 原生 `i18next` 多语言架构（19 个命名空间、2,086 条 WebUI 词条 + 33 条原生 Swift 词条），**绝不误改代码、终端输出、虚拟机画面或 AI Agent 对话正文**。
- **Antigravity-Hans 同款「文/A」快捷切换**：
  - 标题栏右上角新增 **`文/A`** 按钮，毫秒级热切换「简体中文 / English」；
  - 支持切换为可拖拽、自动记忆位置的**悬浮圆钮（中 / EN）**；
  - 菜单内置「关于 cua-spaces-hans」与红色「还原官方原版…」快捷指引（一键复制还原命令）；
  - 与「设置 → 通用 → 语言」双向同步。
- **单 App 原地模式 + APFS 零空间官方快照（推荐）**：
  - 系统仅保留**一个** `/Applications/Cua Spaces.app`，彻底避免双图标、Spotlight 重名与自启混乱；
  - 打补丁前自动利用 APFS Copy-on-Write 备份 100% 完整的官方签名原版（几乎不占额外磁盘空间），执行 `restore` **1 秒无损还原**官方签名与 Sparkle 自动更新能力。
- **独立副本试水模式**：也支持 `copy` 命令生成 `~/Applications/Cua Spaces 汉化版.app`，原版零修改。
- **局部保权签名（禁用 `--deep`）**：仅重签最外层主包并保留主程序 entitlements，**原封不动保留** `cua-vz`（虚拟化 `com.apple.security.virtualization`）、`cua-driver`（录屏权限）、`cua-spacesd`、`cua`、`cua-netgw` 与 `Sparkle.framework` 的官方开发者签名。
- **零后台常驻**：汉化编译进应用自身，平时零额外进程、零内存占用；内置可选 `launchd WatchPaths` 事件监听，官方升级原版时自动弹出同步提醒。
- **小白友好**：附带双击即用的 **`Cua Spaces 汉化助手.command`**（macOS 原生图形弹窗），无需记忆终端命令。

---

## 为什么与 Antigravity-Hans 原理不同？

| 维度 | Antigravity（Electron） | Cua Spaces（macOS 原生版） |
|---|---|---|
| 应用架构 | Chromium / Electron | 原生 Swift / AppKit + Apple `WKWebView` |
| 外部注入能力 | 支持 `--remote-debugging-port`（CDP） | 无 CDP 端口；前端经自定义 `WKURLSchemeHandler` 加载 |
| 本项目安全机制 | 外部 CDP 守护进程 | 原生 `i18next` 词典构建 + 局部保权签名 + APFS 完整原版快照 |

```mermaid
flowchart LR
  A["官方 /Applications/Cua Spaces.app"] -->|"1. APFS CoW 零空间备份"| B["~/.cua-spaces-hans/backup/"]
  A -->|"2. 提取本机 core_bg.wasm"| C["构建中文 WebUI + 文/A 按钮"]
  C -->|"3. 写入资源 + 局部保权签名 (无 --deep)"| D["汉化版 Cua Spaces.app"]
  D -->|"4. lsregister -f + 重置登录项"| E["零崩溃启动 & 一键切换中/英"]
  B -.->|"./cua-spaces-hans.sh restore (1秒无损复原)"| A
```

---

## 快速开始

### 环境要求

- macOS（已安装官方 `/Applications/Cua Spaces.app`）
- `git`、`node`（Node.js 20+）与 `npm`（仅首次编译中文 WebUI 时需要；不依赖 Rust 工具链，核心 `.wasm` 直接复用本机正版应用）

### 方式一：双击图形助手（推荐小白）

1. 克隆或下载本仓库；
2. 双击文件夹里的 **`Cua Spaces 汉化助手.command`**；
3. 在弹出的 macOS 原生选项框中选择：
   - **`1. 原地汉化（推荐：系统只保留一个 App，含无损备份）`**
   - 或 **`2. 独立副本试水（不改动原版）`**

### 方式二：命令行

```bash
git clone https://github.com/ranzong-ai/cua-spaces-hans.git
cd cua-spaces-hans

# 1. 原地汉化（推荐：系统只保留一个 App，自动 APFS 快照备份原版）
./cua-spaces-hans.sh patch

# 2. 独立副本试水（不改动原版，生成 ~/Applications/Cua Spaces 汉化版.app）
./cua-spaces-hans.sh copy

# 3. 查看当前版本、签名、备份与后台服务状态
./cua-spaces-hans.sh status

# 4. 官方发布新版本后，重新编译并同步汉化
./cua-spaces-hans.sh patch --rebuild-web

# 5. 一键无损还原官方签名原版
./cua-spaces-hans.sh restore
```

### 进阶选项

```bash
# 使用本机钥匙串里的固定本地代码签名证书（以后升级重打补丁时系统会记住录屏与辅助功能权限，无需重复勾选）
./cua-spaces-hans.sh patch --sign "Your Local Signing Certificate"

# 开启 / 关闭官方更新事件提醒（基于 macOS WatchPaths，零后台常驻内存）
./cua-spaces-hans.sh watch
./cua-spaces-hans.sh unwatch

# 如已有离线预编译 WebUI 压缩包，可跳过 Node.js 构建
./cua-spaces-hans.sh patch --webui-tar /path/to/webui-zh-Hans.tar.gz
```

---

## 日常使用、开机自启与官方升级

- **日常启动与自启**：使用 `patch` 原地模式后，系统里只有 `/Applications/Cua Spaces.app` 一个应用——正常启动它、在「设置 → 通用」里直接开启「登录时启动」即可，随时点右上角 **`文/A`** 切换中英文。
- **官方版本升级**：
  1. 执行 `./cua-spaces-hans.sh restore` 1 秒无损恢复官方签名原版，再用 Sparkle 自动更新（或直接下载官方新版 `.dmg` 覆盖安装）；
  2. 更新完成后执行 `./cua-spaces-hans.sh patch --rebuild-web` 同步最新中文版。

---

## 已知边界（透明说明）

1. **状态栏托盘菜单与刘海灵动岛（Notch HUD）保持英文**：状态栏托盘菜单（`Open Cua Spaces`、`New Space...`、`Settings...`、`Quit Cua Spaces` 等）以及 MacBook 刘海灵动岛提示条（`CuaSpacesNotchUI`）的文案由已编译的 Rust 动态库 `libcua_sdk.dylib` 与 Swift 二进制直接渲染，且不跟随 WebUI 内语言切换。为确保安全（不修改任何二进制机器码）并避免中英混排，本项目主动保持其原貌，待官方抽离多语言后将自动统一。
2. **首次权限重新确认**：由于主包签名由官方开发者签名变更为本地签名，首次打开时需在「系统设置 → 隐私与安全性」重新勾选一次「屏幕录制」与「辅助功能」（使用 `--sign "本地固定证书"` 可避免后续升级重复授权）。
3. **本仓库不分发任何官方二进制**：仓库仅包含开源脚本、切换按钮补丁与 33 条原生词条；所有核心程序与 `.wasm` 均来自用户本机已安装的正版 `Cua Spaces.app`。

---

## 致谢与许可

- **核心简体中文翻译**：2,086 条 WebUI 简体中文翻译与 i18n 抽离工作来自社区开发者 [@herman-zz](https://github.com/herman-zz) 提交的上游 PR [trycua/cua#8983](https://github.com/trycua/cua/pull/8983)，致以诚挚感谢！
- **交互灵感**：标题栏 `文/A` 与可拖拽悬浮切换圆钮设计致敬 [yuexps/Antigravity-Hans](https://github.com/yuexps/Antigravity-Hans)。
- **开源许可**：
  - 本仓库原创脚本、UI 补丁与词典采用 **MIT License**（见 [LICENSE](./LICENSE)）。
  - 构建过程中拉取的上游 `apps/cua-spaces-web` 源码遵循 Cua AI, Inc. 的 **FSL-1.1-MIT** 许可协议，仅供非商业与个人/社区辅助用途；再分发其衍生构建产物时须保留上游版权与许可声明。

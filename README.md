<div align="center">

# cua-spaces-hans

**Cua Spaces（macOS）原生级简体中文（`zh-Hans`）本地化工具**

100% 正文隔离 · 标题栏 / 悬浮「文/A」一键热切换 · 局部保权签名 · APFS 零空间无损还原

[![Platform](https://img.shields.io/badge/platform-macOS-000000?logo=apple&logoColor=white)](https://github.com/ranzong-ai/cua-spaces-hans)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](./LICENSE)
[![CI](https://github.com/ranzong-ai/cua-spaces-hans/actions/workflows/ci.yml/badge.svg)](https://github.com/ranzong-ai/cua-spaces-hans/actions/workflows/ci.yml)
[![Upstream PR](https://img.shields.io/badge/Upstream%20i18n-trycua%2Fcua%238983-2ea44f)](https://github.com/trycua/cua/pull/8983)

在官方正式合入 [trycua/cua#8983](https://github.com/trycua/cua/pull/8983) 之前，为 macOS 版 **Cua Spaces** 提供工程化、可逆、零后台常驻的简体中文本地化与快捷语言切换能力。

</div>

---

## 效果预览

<p align="center">
  <img src="./docs/assets/preview-home.png" alt="cua-spaces-hans 首页效果预览：简体中文主界面" width="100%" />
</p>

<p align="center">
  <img src="./docs/assets/preview.png" alt="cua-spaces-hans 效果预览：标题栏语言切换菜单与悬浮圆钮" width="100%" />
</p>

---

## 核心特性

- **100% 正文隔离**：基于 Cua Spaces 原生 `i18next` 多语言体系构建（覆盖 19 个命名空间、2,086 条 WebUI 词条 + 33 条原生 Swift 词条），仅翻译界面元素，**绝不触碰代码、终端输出、虚拟机画面或 AI Agent 对话正文**。
- **内嵌「文/A」实时热切换**：
  - 标题栏右上角内置 **`文/A`** 快捷菜单，毫秒级切换「简体中文 / English」，与「设置 → 通用 → 语言」双向同步；
  - 支持切换为可拖拽、自动记忆坐标的**悬浮圆钮（中 / EN）**；
  - 菜单内置「检查汉化更新」、版本信息与「卸载汉化…」快捷指引。
- **官方原生中文自动探测**：每次运行 `patch` / `copy` 时自动检测官方原版是否已内置简体中文——若未来官方合入上游多语言，脚本将自动提醒您无缝切回官方原版，避免冗余补丁。
- **补齐核心模块漏翻**：对 `core_bg.wasm` 直接输出且绕过 `i18next` 的固定 UI 标签（如 `CLOUDS`、`Connect a cloud`、`Online`、`Offline` 等）做了精确映射补齐，并完整支持中英实时热切换。
- **单 App 原地模式 + APFS 零空间官方快照（推荐）**：
  - 系统仅保留**一个** `/Applications/Cua Spaces.app`，避免双图标、Spotlight 重复索引与开机自启冲突；
  - 打补丁前自动通过 APFS Copy-on-Write 备份 100% 完整的官方签名应用（几乎不占额外空间），执行 `restore` **1 秒无损恢复官方原版与 Sparkle 自动更新能力**；
  - 备份目录采用非 `.app` 命名，彻底杜绝 macOS LaunchServices 误索引引发的 `Launch Constraint Violation`。
- **独立副本试水模式**：同样支持 `copy` 命令生成 `~/Applications/Cua Spaces 汉化版.app`，原版零修改。
- **专属本地固定证书（`init-cert`，升级免重复授权）**：一条命令在系统默认登录钥匙串生成纯本地自签名证书 `Cua Spaces Hans Local`（不联网、不触碰其他钥匙串）；以后每次更新汉化或跟进官方新版，macOS 都会永久记住「屏幕录制」与「辅助功能」权限，**只需授权一次**。
- **局部保权签名（禁用 `--deep`）**：仅重签主包外壳并保留主程序 entitlements，**原封不动保留** `cua-vz`（`com.apple.security.virtualization` 虚拟化权限）、`cua-driver`（录屏与自动化权限）、`cua-spacesd`、`cua`、`cua-netgw` 与 `Sparkle.framework` 的官方开发者签名。
- **零后台常驻**：翻译与切换组件直接融入应用资源，平时零守护进程、零额外内存占用；可选启用 `launchd WatchPaths` 事件监听，官方更新原版时按需弹窗提醒。
- **双入口支持**：同时提供命令行工具 `cua-spaces-hans.sh` 与双击即用的 macOS 原生图形助手 `Cua Spaces 汉化助手.command`。

---

## 架构设计原则

Cua Spaces macOS 客户端并非 Electron 应用，而是开启了 **Hardened Runtime** 的原生 Swift / AppKit 应用，界面通过 Apple `WKWebView` 与自定义 `WKURLSchemeHandler` 加载本地构建产物，且内嵌多个拥有特殊系统权限（虚拟化、录屏等）的官方签名子进程。

因此本项目采用**原生词典构建 + 局部保权签名 + APFS 快照备份**的工程方案，而非运行时 DOM 劫持或暴力 `--deep` 重签：

```mermaid
flowchart LR
  A["官方 /Applications/Cua Spaces.app"] -->|"1. APFS CoW 零空间快照"| B["~/.cua-spaces-hans/backup/"]
  A -->|"2. 复用本机 core_bg.wasm"| C["编译中文 WebUI + 文/A 切换组件"]
  C -->|"3. 写入资源 + 局部保权签名 (无 --deep)"| D["汉化版 Cua Spaces.app"]
  D -->|"4. lsregister -f + 重置 SMAppService"| E["零崩溃启动 & 实时切换中/英"]
  B -.->|"./cua-spaces-hans.sh restore (1 秒无损还原)"| A
```

---

## 快速开始

### 环境要求

- macOS（已安装官方 `/Applications/Cua Spaces.app`）
- `git`、`node`（Node.js 20+）与 `npm`（仅首次编译前端时需要；无需 Rust 工具链，核心 `.wasm` 自动复用本机正版应用）

### 方式一：双击图形助手（零命令门槛）

1. 克隆或下载本仓库；
2. 双击目录中的 **`Cua Spaces 汉化助手.command`**；
3. 在弹出的 macOS 原生选项框中选择：
   - **`1. 原地汉化（推荐：系统只保留一个 App，含无损备份）`**
   - 或 **`2. 独立副本试水（不改动原版）`**

### 方式二：命令行

```bash
git clone https://github.com/ranzong-ai/cua-spaces-hans.git
cd cua-spaces-hans

# （强烈推荐，仅需一次）创建专属本地签名证书，以后升级永久保留录屏与辅助功能权限
./cua-spaces-hans.sh init-cert

# 1. 原地汉化（推荐：系统只保留一个 App，自动 APFS 快照备份原版）
./cua-spaces-hans.sh patch

# 2. 独立副本试水（不改动原版，生成 ~/Applications/Cua Spaces 汉化版.app）
./cua-spaces-hans.sh copy

# 3. 查看当前版本、签名、备份与后台服务状态
./cua-spaces-hans.sh status

# 4. 官方发布新版本后，重新编译并同步汉化
./cua-spaces-hans.sh patch --rebuild-web

# 5. 检查并更新 cua-spaces-hans 工具自身
./cua-spaces-hans.sh self-update

# 6. 卸载汉化（1 秒无损还原为官方签名原版，不影响账号与 Space 数据）
./cua-spaces-hans.sh restore
```

### 进阶选项

```bash
# 指定本地钥匙串中的固定代码签名证书（以后每次升级重打补丁时系统自动记住录屏与辅助功能权限，免重复授权）
./cua-spaces-hans.sh patch --sign "Your Local Signing Certificate"

# 开启 / 关闭官方更新事件提醒（基于 macOS WatchPaths，零后台常驻内存）
./cua-spaces-hans.sh watch
./cua-spaces-hans.sh unwatch

# 使用离线预编译 WebUI 压缩包（免 Node.js 构建）
./cua-spaces-hans.sh patch --webui-tar /path/to/webui-zh-Hans.tar.gz
```

---

## 日常使用与官方升级

- **日常启动与开机自启**：使用 `patch` 原地模式后，系统里始终只有 `/Applications/Cua Spaces.app` 一个应用——正常启动它、在「设置 → 通用」开启「登录时启动」即可，随时通过右上角 **`文/A`** 切换中英文。
- **官方版本升级**：
  1. 执行 `./cua-spaces-hans.sh restore` 1 秒无损恢复官方签名原版，使用 Sparkle 自动更新（或直接下载新版 `.dmg` 覆盖安装）；
  2. 升级完成后运行 `./cua-spaces-hans.sh patch --rebuild-web` 同步最新汉化。

---

## 已知边界

> [!IMPORTANT]
> **Keyvault 与带登录态的应用传送（App Teleport）限制**：Cua Spaces 的 `Keyvault` 在底层强制校验调用方必须拥有 Cua AI 官方 Apple 开发者签名（`TeamIdentifier=YCK386LBJ7`），以保护用户已保存的密码与浏览器会话 Cookie。因此，**任何本地重签名的汉化版本均无法启用或解锁 Keyvault**（这是官方正当的安全边界，本项目绝不绕过）。如果你重度依赖 Keyvault，请通过 `./cua-spaces-hans.sh restore` 切回官方原版使用，或等待上游 [trycua/cua#8983](https://github.com/trycua/cua/pull/8983) 正式合入。

1. **Keyvault 不可用**：详见上方重要说明；其余核心功能（本地/云 Space、Cua Driver、智能体、电脑与设置管理等）均不受影响。
2. **状态栏托盘菜单、刘海灵动岛与后台驻留提示保持英文**：状态栏托盘菜单（`Open Cua Spaces`、`Settings...`、`Quit Cua Spaces` 等）、MacBook 刘海灵动岛（`CuaSpacesNotchUI`）及关闭窗口后台驻留气泡的文案由已编译的原生 Rust / Swift 二进制直接渲染，且不跟随 WebUI 内语言切换。为确保稳定性（不修改二进制机器码）并避免中英混排，本项目主动保留其原貌，待官方抽离多语言后自动统一。
3. **首次权限确认**：由于主包签名变更为本地签名，首次打开时需在「系统设置 → 隐私与安全性」勾选一次「屏幕录制」与「辅助功能」。运行一次 `./cua-spaces-hans.sh init-cert` 创建专属固定证书后，**以后每次升级重建都不会再重复弹窗要权限**。
4. **不分发任何官方二进制**：本仓库仅包含构建脚本、UI 切换组件与 33 条原生词条；所有可执行文件与 `.wasm` 均来自用户本机已安装的正版 `Cua Spaces.app`。

---

## 致谢与许可

- **简体中文翻译来源**：WebUI 2,086 条简体中文翻译与前端 i18n 抽离来自社区开发者 [@herman-zz](https://github.com/herman-zz) 提交的上游 PR [trycua/cua#8983](https://github.com/trycua/cua/pull/8983)。
- **许可证**：
  - 本仓库原创脚本、切换组件与词典采用 **MIT License**（见 [LICENSE](./LICENSE)）。
  - 构建过程拉取的上游 `apps/cua-spaces-web` 源码遵循 Cua AI, Inc. 的 **FSL-1.1-MIT** 许可协议，仅供非商业与个人/社区辅助用途；如再分发衍生构建产物须保留上游版权与许可声明。

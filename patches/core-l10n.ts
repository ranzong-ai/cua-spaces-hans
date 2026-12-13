// SPDX-License-Identifier: MIT
// Copyright (c) 2026 cua-spaces-hans contributors

/**
 * Exact-match & pattern-based zh-Hans localization for fixed UI labels emitted
 * directly by core_bg.wasm (Settings rows, Runtimes, Experiments, About links,
 * Clouds group, and Machine presence words), while keeping live zh-Hans <-> en
 * switching intact and never touching user/machine/chat content.
 */

import i18next from "./index";

const CORE_ZH_LABELS: Readonly<Record<string, string>> = {
  // Clouds & Computers presence
  Clouds: "云服务",
  "Connect a cloud": "连接云服务",
  Online: "在线",
  Offline: "离线",
  "Not sharing": "未共享",
  "Online, Default": "在线，默认",

  // Settings section titles & common controls
  Account: "账户",
  Teams: "团队",
  General: "通用",
  Runtimes: "运行时",
  Privacy: "隐私",
  Experiments: "实验功能",
  Updates: "更新频道",
  "AI agents": "AI 智能体",
  On: "开",
  Off: "关",
  Show: "显示",
  Hide: "隐藏",
  Reset: "重置",
  "Show again": "重新显示",
  "Checking…": "正在检查…",
  "Not available": "不可用",
  Detected: "已检测到",
  "Reset to detected": "恢复为检测路径",

  // Settings — General (close window, tips, notch, welcome)
  "Spaces tab in the notch": "在刘海栏显示 Spaces 标签",
  "When I close the window": "关闭窗口时",
  "Keep running in the background": "保持在后台运行",
  "Quit Cua Spaces": "退出 Cua Spaces",
  "Your agents can still create and manage Spaces. Quit Cua Spaces in the menu bar, or press ⌘Q, to stop it.":
    "智能体仍可创建和管理 Space。如需停止，请在菜单栏退出 Cua Spaces 或按 ⌘Q。",
  "Closing the window quits Cua Spaces and stops the background service.":
    "关闭窗口将退出 Cua Spaces 并停止后台服务。",
  "Tell me when Cua Spaces keeps running": "在后台继续运行时提醒我",
  "Show tips": "显示使用提示",
  "Reset tips": "重置使用提示",
  Welcome: "欢迎引导",

  // Settings — Privacy / Telemetry
  "Share usage data to help improve Cua": "共享使用数据以帮助改进 Cua",
  "Which features you use and when something goes wrong. Linked to your account through a random ID while you're signed in. Never your files, what you type or your screen.":
    "仅包含你使用的功能与异常信息；登录时通过随机 ID 关联账户，绝不收集你的文件、输入内容或屏幕画面。",
  "What is collected": "了解收集内容",

  // Settings — Advanced / Runtimes / Updates
  Containers: "容器",
  "Virtual machines": "虚拟机",
  MicroVMs: "微虚拟机（MicroVM）",
  Automatic: "自动",
  "Cua’s own": "Cua 内置",
  "Cua's own": "Cua 内置",
  "Already installed": "已安装",
  "Connect to the desktop automatically": "自动连接桌面",
  "Opening a running Space shows its live desktop": "打开运行中的 Space 时直接显示实时桌面",
  "Opening a running Space shows a preview and a Connect button": "打开运行中的 Space 时先显示预览与连接按钮",
  "Overflow into your clouds when this Mac is full": "这台 Mac 满载时自动溢出到已连接的云",
  "With a linked cloud and a budget, new Spaces go there when this Mac is full":
    "配置云服务与预算后，这台 Mac 满载时新 Space 将自动创建在云端",
  "New Spaces stay on this Mac": "新的 Space 仅创建在这台 Mac 上",
  Stable: "稳定版",
  Nightly: "每夜构建版",
  "Tested releases.": "经过充分测试的正式版本。",
  "Daily builds. May break.": "每日最新构建，可能存在不稳定问题。",
  "Download Stable": "下载稳定版",

  // Settings — Experiments / Labs
  "Cua Volume": "Cua 共享卷（Volume）",
  "Memory and files your agents share across every Space.": "供智能体在所有 Space 之间共享记忆与文件。",
  "CI runners": "CI 运行器",
  "Run GitHub Actions jobs in a fresh Space each, on this computer.":
    "在这台电脑上为每个 GitHub Actions 任务分配全新的 Space。",
  "Public TCP shares": "公开 TCP 共享",
  "Share a game server or another TCP service in a Space at a public address.":
    "通过公网地址共享 Space 中的游戏服务器或其他 TCP 服务。",
  "Phone app": "手机端控制",
  "Your computers answer the Cua Spaces phone app: start a task, follow the thread, review changes and get alerts.":
    "让你的电脑响应 Cua Spaces 手机端：发起任务、跟踪进度、查看更改并接收提醒。",

  // Settings — Keyvault
  "Wipe access from Spaces automatically": "自动清除 Space 中的访问权限",
  "Wipes sign-ins after an hour (15 minutes for identity providers)":
    "1 小时后自动清除登录状态（身份提供商为 15 分钟）",
  "When off, sign-ins stay in a Space until you wipe them.":
    "关闭后，登录状态会保留在 Space 中直到你手动清除。",
  "Load site icons from Google": "从 Google 加载网站图标",
  "Sends only the site's domain. Off uses your browser's own icons.":
    "仅发送网站域名；关闭后使用浏览器本地图标。",

  // Settings — Account / Teams / Agents
  "Cua account": "Cua 账户",
  "Sign in to Cua": "登录 Cua",
  "Sign out": "退出登录",
  "Sign in to see your teams": "登录后查看你的团队",
  "Manage your team in the account app": "在账户管理页中管理团队",
  "Invite people, roles and plans": "邀请成员、角色与套餐",
  "Manage team": "管理团队",
  Billing: "账单",
  "Billing and plans": "账单与套餐",
  "Configure all detected agents": "配置所有已检测到的智能体",

  // Settings — About
  "Cua Spaces for macOS": "Cua Spaces macOS 版",
  "Cua Spaces for Windows": "Cua Spaces Windows 版",
  "Cua Spaces for Linux": "Cua Spaces Linux 版",
  Acknowledgements: "开源致谢",
  "Privacy Policy": "隐私政策",
  "Terms of Service": "服务条款",
  "System Status": "系统状态",
  "Report an Issue…": "反馈问题…",
  "Check for and download updates automatically": "自动检查并下载更新",
  "Install a downloaded update when Cua Spaces quits": "退出 Cua Spaces 时自动安装已下载的更新",
  "Check Now": "立即检查",
  "Last check: Never": "上次检查：从未",

  // Settings — Connections (Coding apps, Agent menu, Providers, GitHub)
  "Coding apps": "编程应用",
  Connect: "连接",
  Connected: "已连接",
  Connecting: "正在连接…",
  "Connecting…": "正在连接…",
  Reconnect: "重新连接",
  "Needs reconnect": "需要重新连接",
  "Needs a connected provider.": "需要先连接一个模型服务商。",
  "Set up new apps automatically": "自动配置新安装的应用",
  "When you install another coding app, Cua adds itself and tells you.":
    "当你安装新的编程应用时，Cua 会自动接入并通知你。",
  "Agent menu": "智能体菜单",
  "Signed in": "已登录",
  "Not signed in": "未登录",
  "Hidden apps keep their sign-ins.": "隐藏的应用仍会保留其登录状态。",
  "Keep at least one app shown.": "至少保留一个显示的应用。",
  Providers: "模型服务商",
  "Not connected": "未连接",
  "Custom endpoint": "自定义接口",
  "Add a key by variable name": "按环境变量名添加密钥",
  "For a provider that isn't listed, save its key under the variable its app reads, like MISTRAL_API_KEY.":
    "若未列出所需服务商，可按应用读取的环境变量名保存密钥（例如 MISTRAL_API_KEY）。",
  "Sign-ins and keys stay on this Mac in the Keychain. Each one is only given to the apps that use it.":
    "登录状态与密钥仅保存在这台 Mac 的钥匙串中，且只提供给需要它们的应用。",
  "Search providers": "搜索服务商",
  "No matching providers.": "没有匹配的服务商。",
  Rescan: "重新扫描",
  "Rescanning…": "正在扫描…",
  "Cua uses this to push a branch and open a pull request after you approve a card. The sign-in stays on this computer; Spaces never get it.":
    "在你批准卡片后，Cua 会用它推送分支并创建 Pull Request。登录信息仅留在这台电脑上，Space 永远无法获取。",

  // Notifications & Keyvault tabs / status
  Notifications: "通知",
  "No notifications.": "暂无通知。",
  "Mark all read": "全部标为已读",
  "All Items": "全部项目",
  Waiting: "待审批",
  Access: "访问权限",
  Recent: "最近记录",
  "Keyvault is unavailable: this app is not signed by Cua (a development build, or a modified copy)":
    "Keyvault 不可用：当前应用未经 Cua 官方签名（开发构建或本地修改版，如需使用 Keyvault 请还原官方签名版）",
};

export function localizeCoreLabel(label: string, lng: string = i18next.language ?? "en"): string {
  if (!label || !lng.startsWith("zh")) return label;
  const exact = CORE_ZH_LABELS[label];
  if (exact) return exact;
  if (label.startsWith("Version ")) return `版本 ${label.slice("Version ".length)}`;

  const signInNeed = /^Needs a sign-in to (.+)\.$/.exec(label);
  if (signInNeed) return `需要登录 ${signInNeed[1]}。`;

  const apiKeyNeed = /^Needs an API key for (.+)\.$/.exec(label);
  if (apiKeyNeed) return `需要 ${apiKeyNeed[1]} 的 API 密钥。`;

  const ghSignedIn = /^Signed in as (.+) with gh$/.exec(label);
  if (ghSignedIn) return `已通过 gh 登录为 ${ghSignedIn[1]}`;

  const signedInAs = /^Signed in as (.+)$/.exec(label);
  if (signedInAs) return `已登录为 ${signedInAs[1]}`;

  const kvSigDetail = /^Only the Cua Spaces app and the cua it ships can set up the Keyvault\. It sees this app as (.+)\.$/.exec(label);
  if (kvSigDetail) return `仅官方签名的 Cua Spaces 及其内置 cua 可启用 Keyvault（当前识别为 ${kvSigDetail[1]}）。`;

  return label;
}

export function localizeCoreRow<
  T extends {
    label: string;
    help?: string | null;
    button?: string | null;
    value?: string | null;
    linkLabel?: string | null;
    placeholder?: string | null;
    options: readonly { id: string; label: string; active: boolean }[];
  },
>(row: T, lng: string = i18next.language ?? "en"): T {
  if (!lng.startsWith("zh")) return row;
  return {
    ...row,
    label: localizeCoreLabel(row.label, lng),
    help: row.help ? localizeCoreLabel(row.help, lng) : row.help,
    button: row.button ? localizeCoreLabel(row.button, lng) : row.button,
    value: row.value ? localizeCoreLabel(row.value, lng) : row.value,
    linkLabel: row.linkLabel ? localizeCoreLabel(row.linkLabel, lng) : row.linkLabel,
    placeholder: row.placeholder ? localizeCoreLabel(row.placeholder, lng) : row.placeholder,
    options: row.options.map((o) => ({ ...o, label: localizeCoreLabel(o.label, lng) })),
  };
}

#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# cua-spaces-hans: Cua Spaces (macOS) 简体中文汉化工具
# - 顺应官方 i18next 架构，100% 正文隔离（不误改代码、终端与 Agent 对话）
# - 内置「文/A」标题栏/悬浮圆钮中英实时热切换组件
# - 支持原地模式（APFS 零空间备份 + 一键无损还原）与独立副本模式
# - 局部保权签名（禁用 --deep），原封保留内嵌虚拟化/录屏组件官方签名
# ==============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SOURCE_APP="${SOURCE_APP:-/Applications/Cua Spaces.app}"
COPY_APP="${COPY_APP:-$HOME/Applications/Cua Spaces 汉化版.app}"
STATE_DIR="${CUA_SPACES_HANS_HOME:-$HOME/.cua-spaces-hans}"
BACKUP_DIR="$STATE_DIR/backup"
# 注意：备份目录名故意不带 .app 后缀，避免 macOS LaunchServices 将备份索引为重复的 Bundle ID 导致启动约束冲突
BACKUP_APP="$BACKUP_DIR/CuaSpaces.official.backup"
UPSTREAM_DIR="$SCRIPT_DIR/upstream"
WEB_DIR="$UPSTREAM_DIR/apps/cua-spaces-web"
NATIVE_ZH_JSON="$SCRIPT_DIR/locales/native-zh-Hans.json"
SWITCHER_PATCH="$SCRIPT_DIR/patches/language-switcher.tsx"
CORE_L10N_PATCH="$SCRIPT_DIR/patches/core-l10n.ts"
VERSION_FILE="$SCRIPT_DIR/VERSION"
HANS_VERSION="$(cat "$VERSION_FILE" 2>/dev/null || echo "v0.2.0")"
SELF_REPO_API="https://api.github.com/repos/ranzong-ai/cua-spaces-hans/releases/latest"
WATCH_PLIST="$HOME/Library/LaunchAgents/com.cua-spaces-hans.watch.plist"
LSREGISTER="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"

UPSTREAM_REPO="${CUA_HANS_UPSTREAM_REPO:-https://github.com/herman-zz/cua.git}"
UPSTREAM_BRANCH="${CUA_HANS_UPSTREAM_BRANCH:-feat/cua-spaces-web-zh-hans}"
OFFICIAL_TEAM_ID="YCK386LBJ7"
DEFAULT_CERT_NAME="Cua Spaces Hans Local"
LOGIN_KEYCHAIN="$HOME/Library/Keychains/login.keychain-db"

SIGN_IDENTITY=""
REBUILD_WEB=0
WEBUI_TAR=""
NO_LAUNCH=0
DELETE_COPY=0
FORCE=0

usage() {
  cat <<'EOF'
cua-spaces-hans — Cua Spaces (macOS) 安全简体中文汉化工具

用法:
  ./cua-spaces-hans.sh <子命令> [选项]

子命令:
  patch            原地汉化 /Applications/Cua Spaces.app（推荐：系统仅保留一个 App）
                   自动通过 APFS 快照备份原版官方签名应用，随时可无损 restore
  copy             生成独立汉化副本 ~/Applications/Cua Spaces 汉化版.app（不触碰原版）
  restore          一键无损还原官方原版应用并切回原版后台登录项
  init-cert        在默认登录钥匙串创建专属本地签名证书（以后升级免重复授权）
  self-update      检查并更新 cua-spaces-hans 工具自身到最新版本
  watch            启用官方更新自动同步监听（基于 launchd WatchPaths，零后台常驻）
  unwatch          关闭官方更新自动同步监听
  status           查看当前版本、签名、备份、后台服务与监听状态

选项:
  --rebuild-web           强制拉取/同步上游前端源码并重新编译中文 WebUI
  --webui-tar <路径/URL>  使用预编译 WebUI 压缩包（免装 Node.js / npm）
  --sign <证书名>         指定本地代码签名证书（未指定时自动复用专属证书，否则用 ad-hoc `-`）
  --force                 即使检测到官方已原生内置简体中文，仍强制继续
  --no-launch             完成后不自动启动应用
  --delete-copy           在 restore 时同时删除独立汉化副本
  -h, --help              显示此帮助
EOF
}

log()  { printf "\033[1;34m[cua-spaces-hans]\033[0m %s\n" "$*"; }
ok()   { printf "\033[1;32m[✓]\033[0m %s\n" "$*"; }
warn() { printf "\033[1;33m[!]\033[0m %s\n" "$*" >&2; }
err()  { printf "\033[1;31m[✗]\033[0m %s\n" "$*" >&2; exit 1; }

app_version() {
  /usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$1/Contents/Info.plist" 2>/dev/null || echo "unknown"
}

app_team_id() {
  codesign -dv "$1" 2>&1 | awk -F= '/^TeamIdentifier=/{print $2; exit}'
}

is_official_signed() {
  # 注意：官方 DMG/Sparkle 解压后常带 com.apple.FinderInfo 扩展属性，
  # codesign --verify --strict 会因 FinderInfo 误判失败；不加 --strict 仍会完整校验签名与所有密封资源
  [[ -d "$1" ]] && [[ "$(app_team_id "$1")" == "$OFFICIAL_TEAM_ID" ]] && codesign --verify "$1" >/dev/null 2>&1
}

strip_detritus_xattrs() {
  local target="$1"
  xattr -dr com.apple.quarantine "$target" 2>/dev/null || true
  xattr -dr com.apple.FinderInfo "$target" 2>/dev/null || true
  xattr -dr com.apple.ResourceFork "$target" 2>/dev/null || true
}

official_has_native_zh() {
  local app="$1"
  is_official_signed "$app" || return 1
  grep -rq "简体中文" "$app/Contents/Resources/WebUI/assets/" 2>/dev/null
}

has_local_cert() {
  security find-identity -p codesigning "$LOGIN_KEYCHAIN" 2>/dev/null | grep -Fq "\"$DEFAULT_CERT_NAME\""
}

resolve_sign_identity() {
  if [[ -n "$SIGN_IDENTITY" ]]; then
    return 0
  fi
  if has_local_cert; then
    SIGN_IDENTITY="$DEFAULT_CERT_NAME"
    ok "检测到专属本地证书 \"${DEFAULT_CERT_NAME}\"，升级重签将自动保留系统权限"
  else
    SIGN_IDENTITY="-"
    warn "未检测到专属本地证书，本次使用临时签名（ad-hoc）。运行 ./cua-spaces-hans.sh init-cert 后可实现升级免重复授权。"
  fi
}

cmd_init_cert() {
  if has_local_cert; then
    ok "专属本地证书 \"${DEFAULT_CERT_NAME}\" 已存在于默认登录钥匙串，无需重复创建。"
    return 0
  fi

  command -v openssl >/dev/null 2>&1 || err "未检测到 openssl，无法生成本地证书。"
  [[ -f "$LOGIN_KEYCHAIN" ]] || err "未找到默认登录钥匙串：$LOGIN_KEYCHAIN"

  log "正在本机生成 10 年期专属自签名代码签名证书 \"${DEFAULT_CERT_NAME}\"（纯本地生成，绝不联网、不触碰其他钥匙串）..."
  local tmp_dir
  tmp_dir="$(mktemp -d /tmp/cua-hans-cert.XXXXXX)"

  cat > "$tmp_dir/cert.cnf" <<EOF
[req]
distinguished_name = req_dn
x509_extensions = v3_codesign
prompt = no

[req_dn]
CN = $DEFAULT_CERT_NAME
O = cua-spaces-hans Local Self-Signed

[v3_codesign]
basicConstraints = critical, CA:FALSE
keyUsage = critical, digitalSignature
extendedKeyUsage = critical, codeSigning
subjectKeyIdentifier = hash
EOF

  openssl req -x509 -newkey rsa:2048 -nodes -sha256 -days 3650 \
    -keyout "$tmp_dir/key.pem" \
    -out "$tmp_dir/cert.pem" \
    -config "$tmp_dir/cert.cnf" >/dev/null 2>&1

  local p12_pass="cua-hans-local-import"
  local legacy_flag=()
  if openssl pkcs12 -help 2>&1 | grep -q -- "-legacy"; then
    legacy_flag=(-legacy)
  fi

  openssl pkcs12 -export "${legacy_flag[@]}" \
    -inkey "$tmp_dir/key.pem" \
    -in "$tmp_dir/cert.pem" \
    -out "$tmp_dir/cert.p12" \
    -passout "pass:$p12_pass" >/dev/null 2>&1

  # 导入到默认登录钥匙串，并授权 /usr/bin/codesign 免密码使用私钥
  security import "$tmp_dir/cert.p12" \
    -k "$LOGIN_KEYCHAIN" \
    -P "$p12_pass" \
    -T /usr/bin/codesign >/dev/null

  rm -rf "$tmp_dir"

  if has_local_cert; then
    ok "专属本地证书 \"${DEFAULT_CERT_NAME}\" 已就绪（存放于默认登录钥匙串）！"
    log "以后执行 ./cua-spaces-hans.sh patch 将自动使用此证书，系统仅需授权一次，后续升级永久记住录屏与辅助功能权限。"
  else
    err "证书导入后未在登录钥匙串中检测到 \"${DEFAULT_CERT_NAME}\"。"
  fi
}

quit_cua_spaces() {
  osascript -e 'tell application id "com.trycua.spaces.macos" to quit' 2>/dev/null || true
  sleep 1
  for candidate in "$SOURCE_APP" "$COPY_APP"; do
    local bin="$candidate/Contents/MacOS/CuaSpacesMac"
    if [[ -x "$bin" ]]; then
      "$bin" --driver-helper unregister >/dev/null 2>&1 || true
      "$bin" --service-helper unregister >/dev/null 2>&1 || true
    fi
  done
  pkill -f "Cua Spaces.*\.app/Contents/MacOS/CuaSpacesMac" 2>/dev/null || true
  sleep 1
}

register_helpers_and_launch() {
  local target="$1"
  local bin="$target/Contents/MacOS/CuaSpacesMac"

  log "刷新 macOS LaunchServices 缓存..."
  "$LSREGISTER" -u "$target" >/dev/null 2>&1 || true
  "$LSREGISTER" -f "$target" >/dev/null 2>&1 || true

  # 先通过 LaunchServices 拉起新签名应用，让 macOS BTM/smd 同步最新 CDHash，再重置后台登录项，避免 Launch Constraint 冲突
  if [[ "$NO_LAUNCH" -eq 0 ]]; then
    log "正在启动 $(basename "$target") 并同步后台登录项..."
    open "$target"
    sleep 4
  fi
  "$bin" --driver-helper unregister >/dev/null 2>&1 || true
  "$bin" --service-helper unregister >/dev/null 2>&1 || true
  sleep 1
  "$bin" --service-helper register >/dev/null 2>&1 || true
  "$bin" --driver-helper register >/dev/null 2>&1 || true

  # 校验后台登录项是否真正拉起；若偶发与冷启动抢锁导致 spawn failed，自动重试一次
  sleep 2
  local uid
  uid="$(id -u)"
  if ! launchctl print "gui/${uid}/com.trycua.spaces.helper" 2>/dev/null | grep -q "job state = running"; then
    "$bin" --service-helper unregister >/dev/null 2>&1 || true
    sleep 1
    "$bin" --service-helper register >/dev/null 2>&1 || true
  fi
  if ! launchctl print "gui/${uid}/com.trycua.spaces.driver" 2>/dev/null | grep -q "job state = running"; then
    "$bin" --driver-helper unregister >/dev/null 2>&1 || true
    sleep 1
    "$bin" --driver-helper register >/dev/null 2>&1 || true
  fi
}

backup_official_app() {
  mkdir -p "$BACKUP_DIR"
  if is_official_signed "$SOURCE_APP"; then
    local cur_ver
    cur_ver="$(app_version "$SOURCE_APP")"
    log "检测到官方原版签名（v${cur_ver}），使用 APFS 零空间快照备份至 ${BACKUP_APP}..."
    rm -rf "$BACKUP_APP"
    if ! cp -cR "$SOURCE_APP" "$BACKUP_APP" 2>/dev/null; then
      ditto "$SOURCE_APP" "$BACKUP_APP"
    fi
    strip_detritus_xattrs "$BACKUP_APP"
    echo "$cur_ver" > "$BACKUP_DIR/version.txt"
    ok "官方原版备份完成（v${cur_ver}）"
  elif [[ -d "$BACKUP_APP" ]] && is_official_signed "$BACKUP_APP"; then
    ok "保留已有的官方原版备份（v$(app_version "$BACKUP_APP")），跳过覆盖"
  else
    warn "当前 $SOURCE_APP 非官方签名且未发现官方备份；将直接在其上更新汉化"
  fi
}

ensure_upstream_repo() {
  if [[ ! -d "$UPSTREAM_DIR/.git" ]]; then
    log "首次运行：稀疏拉取上游 PR #8983 前端源码..."
    rm -rf "$UPSTREAM_DIR"
    git clone --depth 1 --filter=blob:none --sparse --branch "$UPSTREAM_BRANCH" "$UPSTREAM_REPO" "$UPSTREAM_DIR"
    (
      cd "$UPSTREAM_DIR"
      git sparse-checkout set \
        apps/cua-spaces-web \
        libs/cua/typescript/src/spaces \
        libs/cua/crates/cua-spacesd-html5/web \
        legal
    )
  elif [[ "$REBUILD_WEB" -eq 1 ]]; then
    log "同步上游分支 $UPSTREAM_BRANCH..."
    (
      cd "$UPSTREAM_DIR"
      if git fetch --depth 1 "$UPSTREAM_REPO" "$UPSTREAM_BRANCH"; then
        git checkout -f -B "$UPSTREAM_BRANCH" FETCH_HEAD >/dev/null
      else
        warn "远端拉取失败，将复位本地已缓存源码至干净基线并继续构建"
        git reset --hard HEAD >/dev/null
      fi
    )
  else
    # 非 --rebuild-web 场景（如 core_bg.wasm 变更触发自动重编）也先复位跟踪文件至干净基线，避免叠打补丁
    git -C "$UPSTREAM_DIR" reset --hard HEAD >/dev/null
  fi

  local commit_sha commit_title
  commit_sha="$(git -C "$UPSTREAM_DIR" rev-parse --short=12 HEAD)"
  commit_title="$(git -C "$UPSTREAM_DIR" log -1 --format='%s' HEAD)"
  ok "上游 WebUI 源码基线：${UPSTREAM_BRANCH}@${commit_sha}（${commit_title}）"
}

apply_switcher_patch() {
  [[ -f "$SWITCHER_PATCH" ]] || err "缺少切换按钮组件：$SWITCHER_PATCH"
  [[ -f "$CORE_L10N_PATCH" ]] || err "缺少核心词条补丁：$CORE_L10N_PATCH"
  cp "$SWITCHER_PATCH" "$WEB_DIR/src/components/shell/language-switcher.tsx"
  cp "$CORE_L10N_PATCH" "$WEB_DIR/src/i18n/core-l10n.ts"

  node - \
    "$WEB_DIR/src/components/shell/top-bar.tsx" \
    "$WEB_DIR/src/i18n/languages.ts" \
    "$WEB_DIR/src/components/spaces/tree-extras.tsx" \
    "$WEB_DIR/src/lib/machines.ts" \
    "$WEB_DIR/src/components/settings/core-section.tsx" \
    "$WEB_DIR/src/components/settings/runtime-rows.tsx" \
    "$WEB_DIR/src/components/settings/general-tab.tsx" \
    "$WEB_DIR/src/routes/settings/about.tsx" \
    "$WEB_DIR/src/components/settings/connections/connectors-page.tsx" \
    "$WEB_DIR/src/components/settings/connections/agent-menu-group.tsx" \
    "$WEB_DIR/src/components/settings/connections/github-group.tsx" \
    "$WEB_DIR/src/routes/notifications/index.tsx" \
    "$WEB_DIR/src/components/keyvault/keyvault-page.tsx" <<'JS'
const fs = require("fs");
const [
  topBarPath,
  langPath,
  treeExtrasPath,
  machinesPath,
  coreSectionPath,
  runtimeRowsPath,
  generalTabPath,
  aboutPath,
  connectorsPagePath,
  agentMenuPath,
  githubGroupPath,
  notificationsPagePath,
  keyvaultPagePath,
] = process.argv.slice(2);

let topBar = fs.readFileSync(topBarPath, "utf8");
if (!topBar.includes("./language-switcher")) {
  topBar = topBar.replace(
    'import { EnvironmentTag } from "./environment-tag";',
    'import { EnvironmentTag } from "./environment-tag";\nimport { LanguageSwitcher } from "./language-switcher";'
  );
}
if (!topBar.includes("<LanguageSwitcher")) {
  topBar = topBar.replace(
    "{sidebarOpen ? null : <TopBarUpdateIndicator />}",
    "{sidebarOpen ? null : <TopBarUpdateIndicator />}\n      <LanguageSwitcher />"
  );
}
fs.writeFileSync(topBarPath, topBar, "utf8");

let langs = fs.readFileSync(langPath, "utf8");
langs = langs.replace(
  '{ code: "zh-Hans", endonym: "简体中文", status: "draft" }',
  '{ code: "zh-Hans", endonym: "简体中文", status: "reviewed" }'
);
fs.writeFileSync(langPath, langs, "utf8");

// 补齐 core_bg.wasm 直接输出的 Clouds / Connect a cloud（支持实时中英切换）
let treeExtras = fs.readFileSync(treeExtrasPath, "utf8");
if (!treeExtras.includes("@/i18n/core-l10n")) {
  treeExtras = treeExtras.replace(
    'import { useT } from "@/i18n";',
    'import { useT } from "@/i18n";\nimport { localizeCoreLabel } from "@/i18n/core-l10n";'
  );
}
if (!treeExtras.includes("localizeCoreLabel(clouds.group.title)")) {
  treeExtras = treeExtras.replace(
    "export function CloudsSection() {\n  const { view } = useMachines();",
    "export function CloudsSection() {\n  useT();\n  const { view } = useMachines();"
  );
  treeExtras = treeExtras.replace(
    '<GroupedSection title={clouds.group.title} className="mt-8" data-cloud-group="clouds">',
    '<GroupedSection title={localizeCoreLabel(clouds.group.title)} className="mt-8" data-cloud-group="clouds">'
  );
  treeExtras = treeExtras.replace(
    "{clouds.group.connectLabel}",
    "{localizeCoreLabel(clouds.group.connectLabel)}"
  );
}
fs.writeFileSync(treeExtrasPath, treeExtras, "utf8");

// 补齐 core_bg.wasm 直接输出的 Online / Offline / Not sharing 状态词
let machines = fs.readFileSync(machinesPath, "utf8");
if (!machines.includes("@/i18n/core-l10n")) {
  machines = machines.replace(
    'import { t } from "@/i18n";',
    'import { t } from "@/i18n";\nimport { localizeCoreLabel } from "@/i18n/core-l10n";'
  );
}
if (!machines.includes("localizeCoreLabel(m.status)")) {
  machines = machines.replace(
    "if (m.status) return m.status;",
    "if (m.status) return localizeCoreLabel(m.status);"
  );
}
fs.writeFileSync(machinesPath, machines, "utf8");

// 补齐设置页所有由 core_bg.wasm 驱动的 CoreSettingsSection & CoreSettingsRow
let coreSec = fs.readFileSync(coreSectionPath, "utf8");
if (!coreSec.includes("@/i18n/core-l10n")) {
  coreSec = coreSec.replace(
    'import { useT } from "@/i18n";',
    'import { useT } from "@/i18n";\nimport { localizeCoreLabel, localizeCoreRow } from "@/i18n/core-l10n";'
  );
}
if (!coreSec.includes("localizeCoreLabel(section.title)")) {
  coreSec = coreSec.replace(
    "  const folded = new Set<string>();",
    "  useT();\n  const folded = new Set<string>();"
  );
  coreSec = coreSec.replace(
    "title={section.buttonHelp ?? undefined}",
    "title={section.buttonHelp ? localizeCoreLabel(section.buttonHelp) : undefined}"
  );
  coreSec = coreSec.replace(
    "              {section.button}\n            </Button>",
    "              {localizeCoreLabel(section.button)}\n            </Button>"
  );
  coreSec = coreSec.replace(
    "        {title ?? section.title}\n      </SectionHeading>",
    "        {title ?? localizeCoreLabel(section.title)}\n      </SectionHeading>"
  );
}
if (!coreSec.includes("row = localizeCoreRow(row)")) {
  coreSec = coreSec.replace(
    "  const t = useT();\n  const { openExternal } = useSession();",
    "  const t = useT();\n  row = localizeCoreRow(row);\n  description = description ? localizeCoreLabel(description) : description;\n  const { openExternal } = useSession();"
  );
}
fs.writeFileSync(coreSectionPath, coreSec, "utf8");

// 补齐运行时检测行（runtime-rows.tsx）
let runtimeRows = fs.readFileSync(runtimeRowsPath, "utf8");
if (!runtimeRows.includes("@/i18n/core-l10n")) {
  runtimeRows = runtimeRows.replace(
    'import { useT } from "@/i18n";',
    'import { useT } from "@/i18n";\nimport { localizeCoreLabel } from "@/i18n/core-l10n";'
  );
}
if (!runtimeRows.includes("localizeCoreLabel(row.label)")) {
  runtimeRows = runtimeRows.replace(
    "<span data-row-label>{row.label}</span>",
    "<span data-row-label>{localizeCoreLabel(row.label)}</span>"
  );
  runtimeRows = runtimeRows.replace(
    "row.options.map((o) => ({ value: o.id, label: o.label }))",
    "row.options.map((o) => ({ value: o.id, label: localizeCoreLabel(o.label) }))"
  );
  runtimeRows = runtimeRows.replace(
    "        {row.label}\n      </span>",
    "        {localizeCoreLabel(row.label)}\n      </span>"
  );
  runtimeRows = runtimeRows.replace(
    'const state = editing ? t("settings.runtime.custom") : row.label;',
    'const state = editing ? t("settings.runtime.custom") : localizeCoreLabel(row.label);'
  );
}
fs.writeFileSync(runtimeRowsPath, runtimeRows, "utf8");

// 补齐通用页隐私链接标签（general-tab.tsx）
let generalTab = fs.readFileSync(generalTabPath, "utf8");
if (!generalTab.includes("@/i18n/core-l10n")) {
  generalTab = generalTab.replace(
    'import { useT } from "@/i18n";',
    'import { useT } from "@/i18n";\nimport { localizeCoreLabel } from "@/i18n/core-l10n";'
  );
}
if (!generalTab.includes("localizeCoreLabel(dataLink.linkLabel)")) {
  generalTab = generalTab.replace(
    "{dataLink.linkLabel}",
    "{localizeCoreLabel(dataLink.linkLabel)}"
  );
}
fs.writeFileSync(generalTabPath, generalTab, "utf8");

// 补齐关于页 core_bg.wasm 文本（about.tsx）
let about = fs.readFileSync(aboutPath, "utf8");
if (!about.includes("@/i18n/core-l10n")) {
  about = about.replace(
    'import { useT } from "@/i18n";',
    'import { useT } from "@/i18n";\nimport { localizeCoreLabel } from "@/i18n/core-l10n";'
  );
}
if (!about.includes("localizeCoreLabel(view.title)")) {
  about = about.replace(
    "<span data-about-title>{view.title}</span>",
    "<span data-about-title>{localizeCoreLabel(view.title)}</span>"
  );
  about = about.replace(
    "              {view.versionLine}\n            </span>",
    "              {localizeCoreLabel(view.versionLine)}\n            </span>"
  );
  about = about.replace(
    '<span data-about-link-label="">{link.label}</span>',
    '<span data-about-link-label="">{localizeCoreLabel(link.label)}</span>'
  );
}
fs.writeFileSync(aboutPath, about, "utf8");

// 补齐设置-连接页（Coding apps / Providers / Custom endpoint）
let connPage = fs.readFileSync(connectorsPagePath, "utf8");
if (!connPage.includes("@/i18n/core-l10n")) {
  connPage = connPage.replace(
    'import { useT } from "@/i18n";',
    'import { useT } from "@/i18n";\nimport { localizeCoreLabel } from "@/i18n/core-l10n";'
  );
}
if (!connPage.includes("localizeCoreLabel(view.appsTitle)")) {
  connPage = connPage.replace("title={view.appsTitle}", "title={localizeCoreLabel(view.appsTitle)}");
  connPage = connPage.replace("label={view.autoLabel}", "label={localizeCoreLabel(view.autoLabel)}");
  connPage = connPage.replace("description={view.autoHelp}", "description={localizeCoreLabel(view.autoHelp)}");
  connPage = connPage.replace(
    'title={view.providersTitle} footer={view.providersFooter}',
    'title={localizeCoreLabel(view.providersTitle)} footer={view.providersFooter ? localizeCoreLabel(view.providersFooter) : view.providersFooter}'
  );
  connPage = connPage.replace("label={view.addOtherLabel}", "label={localizeCoreLabel(view.addOtherLabel)}");
  connPage = connPage.replace("description={view.otherHelp}", "description={localizeCoreLabel(view.otherHelp)}");
  connPage = connPage.replace("placeholder={view.moreSearchLabel}", "placeholder={localizeCoreLabel(view.moreSearchLabel)}");
  connPage = connPage.replace("{view.moreEmpty}", "{localizeCoreLabel(view.moreEmpty)}");
  connPage = connPage.replace(
    "export function AppRow(",
    "export function AppRow("
  );
  connPage = connPage.replace(
    "function AppRow({ row, lit, onOpen, onConnect }: { row: ConnectorAppRow; lit: boolean; onOpen: () => void; onConnect: () => void }) {\n  const stop =",
    "function AppRow({ row, lit, onOpen, onConnect }: { row: ConnectorAppRow; lit: boolean; onOpen: () => void; onConnect: () => void }) {\n  useT();\n  const stop ="
  );
  connPage = connPage.replace("            {row.line}\n          </p>", "            {localizeCoreLabel(row.line)}\n          </p>");
  connPage = connPage.replace(
    "<CheckIcon className=\"size-3.5 text-success\" /> {row.connectedLabel}",
    "<CheckIcon className=\"size-3.5 text-success\" /> {localizeCoreLabel(row.connectedLabel)}"
  );
  connPage = connPage.replace("          {row.button.label}\n        </Button>", "          {localizeCoreLabel(row.button.label)}\n        </Button>");
  connPage = connPage.replace("<div className=\"truncate\">{row.label}</div>", "<div className=\"truncate\">{localizeCoreLabel(row.label)}</div>");
  connPage = connPage.replace("          {line}\n        </p>", "          {localizeCoreLabel(line)}\n        </p>");
  connPage = connPage.replace(
    "<CheckIcon className=\"size-3.5 text-success\" /> {row.status}",
    "<CheckIcon className=\"size-3.5 text-success\" /> {localizeCoreLabel(row.status)}"
  );
}
fs.writeFileSync(connectorsPagePath, connPage, "utf8");

// 补齐设置-连接页 Agent menu 分组
let agentMenu = fs.readFileSync(agentMenuPath, "utf8");
if (!agentMenu.includes("@/i18n/core-l10n")) {
  agentMenu = agentMenu.replace(
    'import { useT } from "@/i18n";',
    'import { useT } from "@/i18n";\nimport { localizeCoreLabel } from "@/i18n/core-l10n";'
  );
}
if (!agentMenu.includes("localizeCoreLabel(view.title)")) {
  agentMenu = agentMenu.replace("      title={view.title}", "      title={localizeCoreLabel(view.title)}");
  agentMenu = agentMenu.replace("          {view.help}", "          {localizeCoreLabel(view.help)}");
  agentMenu = agentMenu.replace("{note ? <> {note}</> : null}", "{note ? <> {localizeCoreLabel(note)}</> : null}");
  agentMenu = agentMenu.replace(
    "<p className=\"mt-px truncate text-xs text-muted-foreground\">{r.status}</p>",
    "<p className=\"mt-px truncate text-xs text-muted-foreground\">{localizeCoreLabel(r.status)}</p>"
  );
}
fs.writeFileSync(agentMenuPath, agentMenu, "utf8");

// 补齐设置-连接页 GitHub 分组
let ghGroup = fs.readFileSync(githubGroupPath, "utf8");
if (!ghGroup.includes("@/i18n/core-l10n")) {
  ghGroup = ghGroup.replace(
    'import { useT } from "@/i18n";',
    'import { useT } from "@/i18n";\nimport { localizeCoreLabel } from "@/i18n/core-l10n";'
  );
}
if (!ghGroup.includes("localizeCoreLabel(view.rescanLabel)")) {
  ghGroup = ghGroup.replace(
    "export function GithubGroup({ onPaste, saved }: { onPaste: () => void; saved: boolean }) {\n  const g =",
    "export function GithubGroup({ onPaste, saved }: { onPaste: () => void; saved: boolean }) {\n  useT();\n  const g ="
  );
  ghGroup = ghGroup.replace(
    "title={view.title} footer={view.footer}",
    "title={localizeCoreLabel(view.title)} footer={view.footer ? localizeCoreLabel(view.footer) : view.footer}"
  );
  ghGroup = ghGroup.replace("          {view.rescanLabel}", "          {localizeCoreLabel(view.rescanLabel)}");
  ghGroup = ghGroup.replace("          {row.line}\n        </p>", "          {localizeCoreLabel(row.line)}\n        </p>");
}
fs.writeFileSync(githubGroupPath, ghGroup, "utf8");

// 补齐通知页（Notifications / No notifications. / Mark all read）
let notifPage = fs.readFileSync(notificationsPagePath, "utf8");
if (!notifPage.includes("@/i18n/core-l10n")) {
  notifPage = notifPage.replace(
    'import { useT } from "@/i18n";',
    'import { useT } from "@/i18n";\nimport { localizeCoreLabel } from "@/i18n/core-l10n";'
  );
}
if (!notifPage.includes("localizeCoreLabel(view.emptyText)")) {
  notifPage = notifPage.replace(
    'title={view?.title ?? t("notifications.page.title")}',
    'title={view?.title ? localizeCoreLabel(view.title) : t("notifications.page.title")}'
  );
  notifPage = notifPage.replace(
    "                  {view.markAllLabel}",
    "                  {localizeCoreLabel(view.markAllLabel)}"
  );
  notifPage = notifPage.replace(
    "<EmptyState icon={<BellIcon />} title={view.emptyText} />",
    "<EmptyState icon={<BellIcon />} title={localizeCoreLabel(view.emptyText)} />"
  );
}
fs.writeFileSync(notificationsPagePath, notifPage, "utf8");

// 补齐 Keyvault 分类标签与未签名提示
let kvPage = fs.readFileSync(keyvaultPagePath, "utf8");
if (!kvPage.includes("@/i18n/core-l10n")) {
  kvPage = kvPage.replace(
    'import { useT } from "@/i18n";',
    'import { useT } from "@/i18n";\nimport { localizeCoreLabel } from "@/i18n/core-l10n";'
  );
}
if (!kvPage.includes("localizeCoreLabel(c.title)")) {
  kvPage = kvPage.replace("            {notice}", "            {localizeCoreLabel(notice)}");
  kvPage = kvPage.replace("            {noticeDetail}", "            {localizeCoreLabel(noticeDetail)}");
  kvPage = kvPage.replace("                    {c.title}", "                    {localizeCoreLabel(c.title)}");
}
fs.writeFileSync(keyvaultPagePath, kvPage, "utf8");
JS
}

prepare_webui_dist() {
  local wasm_source_app="$1"
  local out_dir="$STATE_DIR/webui-dist"

  # 路径 A：使用预编译 WebUI 压缩包（免 Node.js / npm）
  if [[ -n "$WEBUI_TAR" ]]; then
    log "使用预编译 WebUI 静态包：$WEBUI_TAR"
    rm -rf "$out_dir"
    mkdir -p "$out_dir"
    local archive="$WEBUI_TAR"
    if [[ "$WEBUI_TAR" =~ ^https?:// ]]; then
      archive="$(mktemp /tmp/cua-webui.XXXXXX)"
      curl -fsSL "$WEBUI_TAR" -o "$archive"
    fi
    tar -xzf "$archive" -C "$out_dir"
    if [[ "$WEBUI_TAR" =~ ^https?:// ]]; then
      rm -f "$archive"
    fi

    # 若压缩包未包含官方 core_bg.wasm，则自动从本机原版补入
    local app_assets="$wasm_source_app/Contents/Resources/WebUI/assets"
    local wasm_src
    wasm_src="$(ls "$app_assets"/core_bg-*.wasm 2>/dev/null | head -n 1 || true)"
    if [[ -n "$wasm_src" ]] && ! ls "$out_dir"/assets/core_bg-*.wasm >/dev/null 2>&1; then
      local expected_name
      expected_name="$(grep -oE 'core_bg-[A-Za-z0-9_-]+\.wasm' "$out_dir"/assets/core-*.js 2>/dev/null | head -n 1 || true)"
      [[ -n "$expected_name" ]] || expected_name="$(basename "$wasm_src")"
      cp "$wasm_src" "$out_dir/assets/$expected_name"
      ok "已从本机原版复用核心模块：$expected_name"
    fi
    WEBUI_READY_DIR="$out_dir"
    return 0
  fi

  # 路径 B：本地源码构建（仅当原版 core_bg.wasm 未变化时才复用已有 dist，避免官方升级后误用旧版核心模块）
  local app_assets="$wasm_source_app/Contents/Resources/WebUI/assets"
  local current_wasm_src current_wasm_sha cached_wasm_sha=""
  current_wasm_src="$(ls "$app_assets"/core_bg-*.wasm 2>/dev/null | head -n 1 || true)"
  if [[ -n "$current_wasm_src" ]]; then
    current_wasm_sha="$(shasum -a 256 "$current_wasm_src" | awk '{print $1}')"
  fi
  if [[ -f "$WEB_DIR/dist/.cua-source-wasm.sha256" ]]; then
    cached_wasm_sha="$(cat "$WEB_DIR/dist/.cua-source-wasm.sha256" 2>/dev/null || true)"
  fi

  if [[ "$REBUILD_WEB" -eq 0 && -d "$WEB_DIR/dist" ]] && ls "$WEB_DIR/dist/assets"/core_bg-*.wasm >/dev/null 2>&1; then
    if [[ -n "$current_wasm_sha" && "$current_wasm_sha" != "$cached_wasm_sha" ]]; then
      log "检测到官方 WebUI 核心模块已更新（core_bg.wasm 哈希变化），自动重新编译中文 WebUI..."
    else
      ok "复用已编译的中文 WebUI：$WEB_DIR/dist"
      WEBUI_READY_DIR="$WEB_DIR/dist"
      return 0
    fi
  fi

  command -v node >/dev/null 2>&1 || err "未检测到 Node.js。请先安装 Node.js（brew install node），或使用 --webui-tar 指定预编译前端包。"
  command -v npm >/dev/null 2>&1 || err "未检测到 npm。"

  [[ -n "$current_wasm_src" ]] || err "在 $wasm_source_app 中未找到原版 WebUI 核心模块（$app_assets/core_bg-*.wasm 缺失）。请先还原官方原版或重新安装官方 Cua Spaces.app。"

  ensure_upstream_repo
  apply_switcher_patch

  log "从本机原版提取 core_bg.wasm 并编译完整简体中文 WebUI..."
  mkdir -p "$WEB_DIR/src/bridge/core/wasm"

  local wasm_src core_js_src wasm_basename
  wasm_src="$current_wasm_src"
  core_js_src="$(grep -l "core_bg-" "$app_assets"/core-*.js | head -n 1)"
  wasm_basename="$(basename "$wasm_src")"

  cp "$wasm_src" "$WEB_DIR/src/bridge/core/wasm/core_bg.wasm"
  node - "$core_js_src" "$wasm_basename" "$WEB_DIR/src/bridge/core/wasm/core.js" <<'JS'
const fs = require("fs");
const [srcJs, wasmName, dstJs] = process.argv.slice(2);
let js = fs.readFileSync(srcJs, "utf8");
const oldRef = "/assets/" + wasmName;
if (!js.includes(oldRef)) {
  console.error("无法在原版 core.js 中定位 wasm 引用:", oldRef);
  process.exit(1);
}
js = js.replace(oldRef, "./core_bg.wasm");
js = js.replace("new URL(`./core_bg.wasm`,``+import.meta.url)", 'new URL("./core_bg.wasm", import.meta.url)');
fs.writeFileSync(dstJs, js, "utf8");
JS

  if [[ ! -d "$WEB_DIR/node_modules" ]]; then
    log "安装前端构建依赖（首次约需 1-2 分钟）..."
    (cd "$WEB_DIR" && npm install --no-audit --no-fund)
  fi
  (cd "$WEB_DIR" && CORE_WASM_PREBUILT=1 npm run build)
  if [[ -n "$current_wasm_sha" ]]; then
    echo "$current_wasm_sha" > "$WEB_DIR/dist/.cua-source-wasm.sha256"
  fi
  WEBUI_READY_DIR="$WEB_DIR/dist"
}

inject_localization_and_sign() {
  local target_app="$1"
  local ent_source_app="$2"

  log "写入中文 WebUI 资源（原子替换，写入失败不破坏原目录）..."
  [[ -f "$WEBUI_READY_DIR/index.html" ]] || err "中文 WebUI 构建产物不完整（缺少 $WEBUI_READY_DIR/index.html），已中止以避免损坏应用。"
  local res_dir="$target_app/Contents/Resources"
  local webui_dir="$res_dir/WebUI"
  local webui_staging="$res_dir/WebUI.hans-staging"
  local webui_prev="$res_dir/WebUI.hans-prev"
  rm -rf "$webui_staging" "$webui_prev"
  # 使用 --norsrc 跳过扩展属性/资源分叉，避免写入 /Applications 下受保护 App 时触发权限或签名杂项错误
  ditto --norsrc "$WEBUI_READY_DIR" "$webui_staging"
  rm -f "$webui_staging/.cua-source-wasm.sha256"
  [[ -f "$webui_staging/index.html" ]] || {
    rm -rf "$webui_staging"
    err "WebUI 写入暂存目录失败，已保留原 WebUI 目录未做破坏。"
  }
  if [[ -d "$webui_dir" ]]; then
    mv "$webui_dir" "$webui_prev"
  fi
  if ! mv "$webui_staging" "$webui_dir"; then
    [[ -d "$webui_prev" ]] && mv "$webui_prev" "$webui_dir" || true
    rm -rf "$webui_staging"
    err "原子替换 WebUI 失败，已自动回滚原 WebUI。"
  fi
  rm -rf "$webui_prev"

  log "写入原生 Swift 词条并启用 macOS 简体中文系统菜单栏..."
  # 1. 开启 App 与子 Bundle 的 CFBundleLocalizations (zh-Hans) 及 .lproj 目录
  local main_plist="$target_app/Contents/Info.plist"
  local kit_bundle="$target_app/Contents/Resources/CuaSpacesMac_CuaSpacesMacKit.bundle"
  local kit_plist="$kit_bundle/Info.plist"

  mkdir -p "$target_app/Contents/Resources/zh-Hans.lproj"
  : > "$target_app/Contents/Resources/zh-Hans.lproj/InfoPlist.strings"

  python3 - "$main_plist" "$kit_plist" "$kit_bundle" "$NATIVE_ZH_JSON" <<'PY'
import json, pathlib, plistlib, re, sys

main_plist_p = pathlib.Path(sys.argv[1])
kit_plist_p = pathlib.Path(sys.argv[2])
kit_bundle = pathlib.Path(sys.argv[3])
zh_json_p = pathlib.Path(sys.argv[4])

# 更新 Info.plist 声明支持 en + zh-Hans，激活 macOS 原生中文菜单栏与内置中文子包
for plist_p in (main_plist_p, kit_plist_p):
    if plist_p.exists():
        with plist_p.open("rb") as f:
            data = plistlib.load(f)
        locs = list(data.get("CFBundleLocalizations", []))
        for code in ("en", "zh-Hans"):
            if code not in locs:
                locs.append(code)
        data["CFBundleLocalizations"] = locs
        with plist_p.open("wb") as f:
            plistlib.dump(data, f, fmt=plistlib.FMT_XML)

# 注入 Localizable.xcstrings 并同时生成 zh-Hans.lproj/Localizable.strings 双保险
with zh_json_p.open("r", encoding="utf-8") as f:
    zh_map = json.load(f)

xc_path = kit_bundle / "Localizable.xcstrings"
if xc_path.exists():
    with xc_path.open("r", encoding="utf-8") as f:
        xc = json.load(f)
    strings = xc.get("strings", {})
    added = 0
    for key, zh_val in zh_map.items():
        if key not in strings:
            continue
        en_val = strings[key].get("localizations", {}).get("en", {}).get("stringUnit", {}).get("value", "")
        en_ph = sorted(re.findall(r"\{[a-zA-Z0-9_]+\}", en_val))
        zh_ph = sorted(re.findall(r"\{[a-zA-Z0-9_]+\}", zh_val))
        if en_ph != zh_ph:
            raise ValueError(f"占位符不匹配 {key}: en={en_ph}, zh={zh_ph}")
        strings[key].setdefault("localizations", {})["zh-Hans"] = {
            "stringUnit": {"state": "translated", "value": zh_val}
        }
        added += 1
    with xc_path.open("w", encoding="utf-8") as f:
        json.dump(xc, f, ensure_ascii=False, indent=2)
        f.write("\n")

    lproj = kit_bundle / "zh-Hans.lproj"
    lproj.mkdir(parents=True, exist_ok=True)
    lines = []
    for key, zh_val in zh_map.items():
        esc_k = key.replace("\\", "\\\\").replace('"', '\\"')
        esc_v = zh_val.replace("\\", "\\\\").replace('"', '\\"')
        lines.append(f'"{esc_k}" = "{esc_v}";')
    (lproj / "Localizable.strings").write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(f"已注入原生词条 {added}/{len(strings)} 条，并启用 zh-Hans.lproj 与 CFBundleLocalizations")
PY

  resolve_sign_identity
  log "执行局部保权签名（不使用 --deep，签名身份: ${SIGN_IDENTITY}）..."
  local tmp_ent
  tmp_ent="$(mktemp /tmp/cua-spaces-ent.XXXXXX)"
  codesign -d --entitlements - --xml "$ent_source_app" 2>/dev/null > "$tmp_ent"

  # 清理原版过期的公证票据、上次中断可能残留的 codesign 临时文件与隔离/FinderInfo 杂项属性
  rm -f "$target_app/Contents/CodeResources" "$target_app/Contents/MacOS/"*.cstemp
  strip_detritus_xattrs "$target_app"

  if [[ "$SIGN_IDENTITY" == "-" ]]; then
    codesign --force --sign - --entitlements "$tmp_ent" "$target_app"
  else
    # 使用固定本地证书签名（不加 --options runtime，避免本地自签与官方内嵌 libcua_sdk.dylib 触发 TeamID 库校验冲突）
    codesign --force --sign "$SIGN_IDENTITY" --entitlements "$tmp_ent" "$target_app"
  fi
  rm -f "$tmp_ent"

  codesign --verify --deep --strict "$target_app"
  ok "签名与资源完整性校验通过！"
}

cmd_patch() {
  [[ -d "$SOURCE_APP" ]] || err "未找到原版应用：$SOURCE_APP"
  mkdir -p "$STATE_DIR"

  if [[ "$FORCE" -eq 0 ]] && official_has_native_zh "$SOURCE_APP"; then
    ok "检测到官方原版 Cua Spaces (v$(app_version "$SOURCE_APP")) 已原生内置简体中文！您可直接打开官方版使用，无需打补丁（如需强行注入「文/A」快捷切换按钮，请加 --force）。"
    exit 0
  fi

  # 若之前装过独立副本，提示并清理其后台争抢
  quit_cua_spaces
  backup_official_app

  local ref_app="$SOURCE_APP"
  if [[ -d "$BACKUP_APP" ]] && is_official_signed "$BACKUP_APP"; then
    ref_app="$BACKUP_APP"
    # 每次打补丁前先从干净的官方备份还原再覆盖，确保幂等无脏残留
    log "基于官方干净备份重构 $SOURCE_APP..."
    rm -rf "$SOURCE_APP"
    if ! cp -cR "$BACKUP_APP" "$SOURCE_APP" 2>/dev/null; then
      ditto "$BACKUP_APP" "$SOURCE_APP"
    fi
  fi

  prepare_webui_dist "$ref_app"
  inject_localization_and_sign "$SOURCE_APP" "$ref_app"

  # 如果存在旧的独立副本，建议避免双副本共用 Bundle ID 冲突
  if [[ -d "$COPY_APP" ]]; then
    warn "检测到旧的独立副本：${COPY_APP}。原地模式只需保留一个 /Applications/Cua Spaces.app，建议删除该副本避免冲突。"
  fi

  register_helpers_and_launch "$SOURCE_APP"
  echo "$(app_version "$SOURCE_APP")" > "$STATE_DIR/patched-version.txt"
  ok "原地汉化完成！以后只需像往常一样启动 /Applications/Cua Spaces.app 即可。"
}

cmd_copy() {
  [[ -d "$SOURCE_APP" ]] || err "未找到原版应用：$SOURCE_APP"
  mkdir -p "$STATE_DIR" "$(dirname "$COPY_APP")"

  if [[ "$FORCE" -eq 0 ]] && official_has_native_zh "$SOURCE_APP"; then
    ok "检测到官方原版 Cua Spaces (v$(app_version "$SOURCE_APP")) 已原生内置简体中文！您可直接打开官方版使用（如需强行构建副本，请加 --force）。"
    exit 0
  fi

  quit_cua_spaces
  prepare_webui_dist "$SOURCE_APP"

  log "克隆独立副本（不动原版）-> $COPY_APP"
  rm -rf "$COPY_APP"
  if ! cp -cR "$SOURCE_APP" "$COPY_APP" 2>/dev/null; then
    ditto "$SOURCE_APP" "$COPY_APP"
  fi

  inject_localization_and_sign "$COPY_APP" "$SOURCE_APP"
  register_helpers_and_launch "$COPY_APP"
  ok "独立汉化副本已就绪：$COPY_APP"
}

cmd_restore() {
  quit_cua_spaces

  if [[ -d "$BACKUP_APP" ]] && is_official_signed "$BACKUP_APP"; then
    log "正在从官方快照无损还原 /Applications/Cua Spaces.app..."
    rm -rf "$SOURCE_APP"
    if ! cp -cR "$BACKUP_APP" "$SOURCE_APP" 2>/dev/null; then
      ditto "$BACKUP_APP" "$SOURCE_APP"
    fi
    strip_detritus_xattrs "$SOURCE_APP"
    codesign --verify --deep --strict "$SOURCE_APP"
    ok "已恢复 100% 官方签名原版（v$(app_version "$SOURCE_APP")，TeamID=$(app_team_id "$SOURCE_APP")）"
  else
    log "未发现原地备份，仅将后台登录项切回当前 /Applications/Cua Spaces.app..."
  fi

  if [[ "$DELETE_COPY" -eq 1 && -d "$COPY_APP" ]]; then
    rm -rf "$COPY_APP"
    ok "已删除独立汉化副本：$COPY_APP"
  fi

  if [[ -d "$SOURCE_APP" ]]; then
    register_helpers_and_launch "$SOURCE_APP"
  fi
  ok "已切回官方原版！"
}

cmd_watch() {
  mkdir -p "$HOME/Library/LaunchAgents" "$STATE_DIR"
  cat > "$WATCH_PLIST" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key>
  <string>com.cua-spaces-hans.watch</string>
  <key>ProgramArguments</key>
  <array>
    <string>$SCRIPT_DIR/cua-spaces-hans.sh</string>
    <string>--auto-sync-hook</string>
  </array>
  <key>WatchPaths</key>
  <array>
    <string>$SOURCE_APP/Contents/Info.plist</string>
  </array>
  <key>ThrottleInterval</key>
  <integer>15</integer>
  <key>StandardOutPath</key>
  <string>$STATE_DIR/watch.log</string>
  <key>StandardErrorPath</key>
  <string>$STATE_DIR/watch.log</string>
</dict>
</plist>
EOF
  launchctl bootout "gui/$(id -u)" "$WATCH_PLIST" 2>/dev/null || true
  launchctl bootstrap "gui/$(id -u)" "$WATCH_PLIST"
  ok "已开启官方更新事件监听（WatchPaths，零常驻内存）。当原版升级时将自动检测并通知/同步。"
}

cmd_unwatch() {
  launchctl bootout "gui/$(id -u)" "$WATCH_PLIST" 2>/dev/null || true
  rm -f "$WATCH_PLIST"
  ok "已关闭官方更新监听。"
}

cmd_auto_sync_hook() {
  # 仅在检测到原版恢复为官方签名且版本号变化时触发通知，避免循环触发
  if ! is_official_signed "$SOURCE_APP"; then
    exit 0
  fi
  local cur_ver prev_ver=""
  cur_ver="$(app_version "$SOURCE_APP")"
  [[ -f "$STATE_DIR/patched-version.txt" ]] && prev_ver="$(cat "$STATE_DIR/patched-version.txt")"
  if [[ "$cur_ver" != "$prev_ver" ]]; then
    osascript -e "display notification \"检测到 Cua Spaces 已更新至 v${cur_ver}，请运行 cua-spaces-hans 同步汉化\" with title \"Cua Spaces 汉化助手\"" 2>/dev/null || true
  fi
}

cmd_self_update() {
  log "当前工具版本: ${HANS_VERSION}，正在检查 GitHub 最新版本..."
  local latest_tag=""
  latest_tag="$(curl -fsSL -H "Accept: application/vnd.github+json" "$SELF_REPO_API" 2>/dev/null | python3 -c 'import json,sys; print(json.load(sys.stdin).get("tag_name",""))' 2>/dev/null || true)"
  if [[ -n "$latest_tag" ]]; then
    log "GitHub 最新 Release: ${latest_tag}"
  else
    warn "无法获取 GitHub Release 版本号，将直接尝试拉取主分支更新..."
  fi

  if [[ -d "$SCRIPT_DIR/.git" ]]; then
    if [[ -n "$(git -C "$SCRIPT_DIR" status --porcelain 2>/dev/null)" ]]; then
      warn "检测到本地存在未提交修改，为保护您的改动已跳过 git pull。请先提交或暂存后再更新。"
      exit 1
    fi
    git -C "$SCRIPT_DIR" pull --ff-only origin main
    local new_ver
    new_ver="$(cat "$VERSION_FILE" 2>/dev/null || echo "$HANS_VERSION")"
    if [[ "$new_ver" != "$HANS_VERSION" ]]; then
      ok "已更新至 ${new_ver}！请运行 ./cua-spaces-hans.sh patch --rebuild-web 使新版汉化生效。"
    else
      ok "当前已是最新版本 (${new_ver})。"
    fi
  else
    warn "当前目录不是 git 仓库，请前往 https://github.com/ranzong-ai/cua-spaces-hans/releases 下载最新版。"
  fi
}

cmd_status() {
  echo "=== Cua Spaces 汉化状态 (cua-spaces-hans ${HANS_VERSION}) ==="
  if [[ -d "$SOURCE_APP" ]]; then
    echo "原版路径: $SOURCE_APP (v$(app_version "$SOURCE_APP"), TeamID=$(app_team_id "$SOURCE_APP"))"
  else
    echo "原版路径: 未安装"
  fi
  if [[ -d "$COPY_APP" ]]; then
    echo "独立副本: $COPY_APP (v$(app_version "$COPY_APP"), TeamID=$(app_team_id "$COPY_APP"))"
  else
    echo "独立副本: 无"
  fi
  if [[ -d "$BACKUP_APP" ]]; then
    echo "官方快照: $BACKUP_APP (v$(app_version "$BACKUP_APP"), TeamID=$(app_team_id "$BACKUP_APP"))"
  else
    echo "官方快照: 无"
  fi
  if [[ -f "$WATCH_PLIST" ]]; then
    echo "更新监听: 已启用 (WatchPaths)"
  else
    echo "更新监听: 未启用"
  fi
  if has_local_cert; then
    echo "固定证书: 已就绪 (\"$DEFAULT_CERT_NAME\"，升级自动保留系统权限)"
  else
    echo "固定证书: 未创建（运行 ./cua-spaces-hans.sh init-cert 可避免升级重复授权）"
  fi
  echo "--- 后台登录项 ---"
  launchctl print "gui/$(id -u)/com.trycua.spaces.helper" 2>/dev/null | grep -E 'state =|parent bundle version|job state' | sed 's/^/  [helper] /' || echo "  [helper] 未注册"
  launchctl print "gui/$(id -u)/com.trycua.spaces.driver" 2>/dev/null | grep -E 'state =|parent bundle version|job state' | sed 's/^/  [driver] /' || echo "  [driver] 未注册"
}

if [[ $# -eq 0 ]]; then
  usage
  exit 0
fi

CMD="$1"
shift

while [[ $# -gt 0 ]]; do
  case "$1" in
    --rebuild-web) REBUILD_WEB=1 ;;
    --webui-tar)   WEBUI_TAR="${2:-}"; shift ;;
    --sign)        SIGN_IDENTITY="${2:-}"; shift ;;
    --force)       FORCE=1 ;;
    --no-launch)   NO_LAUNCH=1 ;;
    --delete-copy) DELETE_COPY=1 ;;
    -h|--help)     usage; exit 0 ;;
    *)             err "未知参数: $1" ;;
  esac
  shift
done

case "$CMD" in
  patch)            cmd_patch ;;
  copy)             cmd_copy ;;
  restore)          cmd_restore ;;
  init-cert)        cmd_init_cert ;;
  self-update)      cmd_self_update ;;
  watch)            cmd_watch ;;
  unwatch)          cmd_unwatch ;;
  --auto-sync-hook) cmd_auto_sync_hook ;;
  status)           cmd_status ;;
  -h|--help)        usage ;;
  *)                err "未知子命令: ${CMD}（运行 --help 查看用法）" ;;
esac

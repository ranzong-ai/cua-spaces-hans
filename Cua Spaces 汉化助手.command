#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CLI="$SCRIPT_DIR/cua-spaces-hans.sh"

CHOICE=$(osascript <<'OSA'
set actions to {¬
  "1. 原地汉化（推荐：系统只保留一个 App，含无损备份）", ¬
  "2. 独立副本试水（不改动原版，生成汉化版副本）", ¬
  "3. 强制重新编译前端并原地更新汉化", ¬
  "4. 卸载汉化（1 秒无损还原官方原版）", ¬
  "5. 创建专属本地证书（升级免重复授权，强烈推荐）", ¬
  "6. 检查并更新汉化工具 (self-update)", ¬
  "7. 开启官方更新提醒监听（零后台常驻）", ¬
  "8. 关闭官方更新提醒监听", ¬
  "9. 查看当前汉化与服务状态"¬
}
set picked to choose from list actions with title "Cua Spaces 汉化助手" with prompt "请选择要执行的操作：" default items {item 1 of actions}
if picked is false then
  return "CANCEL"
end if
return item 1 of picked
OSA
)

set +e
case "$CHOICE" in
  CANCEL)
    exit 0
    ;;
  1.*)
    "$CLI" patch
    ;;
  2.*)
    "$CLI" copy
    ;;
  3.*)
    "$CLI" patch --rebuild-web
    ;;
  4.*)
    "$CLI" restore --delete-copy
    ;;
  5.*)
    "$CLI" init-cert
    ;;
  6.*)
    "$CLI" self-update
    ;;
  7.*)
    "$CLI" watch
    ;;
  8.*)
    "$CLI" unwatch
    ;;
  9.*)
    "$CLI" status
    ;;
esac
RC=$?
set -e

echo ""
if [[ "$RC" -eq 0 ]]; then
  read -r -p "操作已成功完成，按回车键关闭窗口..."
else
  read -r -p "操作失败（退出码 ${RC}），请查看上方报错信息，按回车键关闭窗口..."
fi

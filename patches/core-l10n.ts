// SPDX-License-Identifier: MIT
// Copyright (c) 2026 cua-spaces-hans contributors

/**
 * Exact-match zh-Hans localization for fixed UI labels emitted directly by
 * core_bg.wasm (bypassing i18next catalogs), while keeping live language
 * switching intact and never touching user/machine/chat content.
 */

import i18next from "./index";

const CORE_ZH_LABELS: Readonly<Record<string, string>> = {
  Clouds: "云服务",
  "Connect a cloud": "连接云服务",
  Online: "在线",
  Offline: "离线",
  "Not sharing": "未共享",
  "Online, Default": "在线，默认",
};

export function localizeCoreLabel(label: string, lng: string = i18next.language ?? "en"): string {
  if (!lng.startsWith("zh")) return label;
  return CORE_ZH_LABELS[label] ?? label;
}

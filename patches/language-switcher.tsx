// SPDX-License-Identifier: MIT
// Copyright (c) 2026 cua-spaces-hans contributors

import { Menu as MenuPrimitive } from "@base-ui/react/menu";
import { CheckIcon, LanguagesIcon } from "lucide-react";
import { useEffect, useRef, useState } from "react";

import { Button } from "@/components/ui/button";
import { toast } from "@/components/ui/toast";
import { Tooltip } from "@/components/ui/tooltip";
import { useLocaleChoice } from "@/i18n/preference";
import { cn } from "@/lib/utils";

type EntryMode = "topbar" | "floating";
interface FloatPos {
  x: number;
  y: number;
}

const HANS_VERSION = "v0.2.1";
const REPO_SLUG = "ranzong-ai/cua-spaces-hans";
const LATEST_RELEASE_API = `https://api.github.com/repos/${REPO_SLUG}/releases/latest`;
const MODE_KEY = "cua-spaces:hans-entry-mode";
const POS_KEY = "cua-spaces:hans-float-pos";
const RESTORE_CMD = "./cua-spaces-hans.sh restore";
const SELF_UPDATE_CMD = "./cua-spaces-hans.sh self-update";

function readMode(): EntryMode {
  try {
    return localStorage.getItem(MODE_KEY) === "floating" ? "floating" : "topbar";
  } catch {
    return "topbar";
  }
}

function readPos(): FloatPos | null {
  try {
    const raw = localStorage.getItem(POS_KEY);
    if (!raw) return null;
    const p = JSON.parse(raw) as Partial<FloatPos>;
    if (typeof p.x === "number" && typeof p.y === "number") return { x: p.x, y: p.y };
  } catch {}
  return null;
}

function compareSemver(a: string, b: string): number {
  const pa = a.replace(/^v/i, "").split(".").map((n) => Number.parseInt(n, 10) || 0);
  const pb = b.replace(/^v/i, "").split(".").map((n) => Number.parseInt(n, 10) || 0);
  const len = Math.max(pa.length, pb.length);
  for (let i = 0; i < len; i++) {
    const diff = (pa[i] ?? 0) - (pb[i] ?? 0);
    if (diff !== 0) return diff;
  }
  return 0;
}

async function copyText(text: string): Promise<boolean> {
  try {
    await navigator.clipboard.writeText(text);
    return true;
  } catch {
    return false;
  }
}

export function LanguageSwitcher() {
  const { current, setChoice } = useLocaleChoice();
  const isZh = current.startsWith("zh");
  const [mode, setMode] = useState<EntryMode>(readMode);
  const [pos, setPos] = useState<FloatPos | null>(readPos);
  const [menuOpen, setMenuOpen] = useState(false);
  const [checkingUpdate, setCheckingUpdate] = useState(false);

  const dragRef = useRef<{
    startX: number;
    startY: number;
    origX: number;
    origY: number;
    moved: boolean;
  } | null>(null);
  const suppressClickRef = useRef(false);

  const updateMode = (next: EntryMode) => {
    setMode(next);
    setMenuOpen(false);
    try {
      localStorage.setItem(MODE_KEY, next);
    } catch {}
  };

  const handleCheckUpdate = () => {
    if (checkingUpdate) return;
    setMenuOpen(false);
    setCheckingUpdate(true);
    toast(isZh ? "正在检查汉化更新…" : "Checking for localization updates…", {
      type: "info",
      group: "cua-spaces-hans-update",
    });

    void fetch(LATEST_RELEASE_API, {
      headers: { Accept: "application/vnd.github+json" },
    })
      .then(async (res) => {
        if (!res.ok) throw new Error(`HTTP ${res.status}`);
        const data = (await res.json()) as { tag_name?: string };
        const latest = (data.tag_name ?? "").trim();
        if (!latest) throw new Error("empty release tag");
        if (compareSemver(latest, HANS_VERSION) > 0) {
          await copyText(SELF_UPDATE_CMD);
          toast(
            isZh ? `发现新版本 ${latest}` : `New version ${latest} available`,
            {
              description: isZh
                ? `当前为 ${HANS_VERSION}。已复制更新命令：${SELF_UPDATE_CMD}（在 cua-spaces-hans 目录执行即可更新）。`
                : `Current: ${HANS_VERSION}. Copied "${SELF_UPDATE_CMD}" to clipboard.`,
              type: "info",
              group: "cua-spaces-hans-update",
            },
          );
        } else {
          toast(
            isZh ? `当前已是最新版本 (${HANS_VERSION})` : `You're up to date (${HANS_VERSION})`,
            {
              description: isZh
                ? "如官方 Cua Spaces 有大版本更新，可运行 ./cua-spaces-hans.sh patch --rebuild-web 同步。"
                : "After official Cua Spaces updates, run ./cua-spaces-hans.sh patch --rebuild-web.",
              type: "success",
              group: "cua-spaces-hans-update",
            },
          );
        }
      })
      .catch(() => {
        toast(isZh ? "检查更新失败" : "Update check failed", {
          description: isZh
            ? `无法连接 GitHub，请检查网络或手动运行：${SELF_UPDATE_CMD}`
            : `Could not reach GitHub. Try running "${SELF_UPDATE_CMD}" manually.`,
          type: "error",
          group: "cua-spaces-hans-update",
        });
      })
      .finally(() => {
        setCheckingUpdate(false);
      });
  };

  const handleAbout = () => {
    setMenuOpen(false);
    toast(`cua-spaces-hans ${HANS_VERSION}`, {
      description: isZh
        ? "基于官方 i18next 与社区 PR trycua/cua#8983 构建，100% 正文隔离，支持 APFS 无损还原官方原版。"
        : "Built on Cua Spaces native i18next & community PR trycua/cua#8983. Content-isolated with lossless APFS backup.",
      type: "info",
      group: "cua-spaces-hans",
    });
  };

  const handleRestoreGuide = () => {
    setMenuOpen(false);
    void copyText(RESTORE_CMD).then((copied) => {
      toast(
        isZh
          ? copied
            ? "已复制卸载汉化命令"
            : "卸载汉化方法"
          : copied
            ? "Uninstall command copied"
            : "How to uninstall localization",
        {
          description: isZh
            ? `可在 cua-spaces-hans 目录执行：${RESTORE_CMD}，或双击「Cua Spaces 汉化助手.command」选「卸载汉化」，将 1 秒无损还原官方签名原版，不删除任何账号与 Space 数据。`
            : `Run "${RESTORE_CMD}" in cua-spaces-hans, or double-click "Cua Spaces 汉化助手.command" to restore the official signed app losslessly without touching your data.`,
          type: "info",
          group: "cua-spaces-hans",
        },
      );
    });
  };

  useEffect(() => {
    if (mode !== "floating") return;
    const onResize = () => {
      setPos((prev) => {
        if (!prev) return prev;
        return {
          x: Math.min(Math.max(12, prev.x), Math.max(12, window.innerWidth - 56)),
          y: Math.min(Math.max(44, prev.y), Math.max(44, window.innerHeight - 56)),
        };
      });
    };
    window.addEventListener("resize", onResize);
    return () => window.removeEventListener("resize", onResize);
  }, [mode]);

  const rowClass =
    "flex cursor-default items-center justify-between gap-3 rounded-lg px-2.5 py-1.5 text-[13px] outline-none data-highlighted:bg-accent";

  const popup = (
    <MenuPrimitive.Portal>
      <MenuPrimitive.Positioner sideOffset={6} align="end" className="z-50 outline-none">
        <MenuPrimitive.Popup className="glass min-w-52 origin-(--transform-origin) rounded-xl border p-1.5 text-popover-foreground shadow-float outline-none transition-[opacity,scale] data-ending-style:scale-95 data-ending-style:opacity-0 data-starting-style:scale-95 data-starting-style:opacity-0">
          <div className="px-2.5 py-1 text-[11px] font-medium text-muted-foreground">
            {isZh ? "界面语言" : "Interface Language"}
          </div>
          <MenuPrimitive.Item
            onClick={() => void setChoice("zh-Hans")}
            className={cn(rowClass, isZh && "font-medium")}
          >
            <span>简体中文</span>
            {isZh ? <CheckIcon className="size-3.5 shrink-0 text-foreground" /> : null}
          </MenuPrimitive.Item>
          <MenuPrimitive.Item
            onClick={() => void setChoice("en")}
            className={cn(rowClass, !isZh && "font-medium")}
          >
            <span>English</span>
            {!isZh ? <CheckIcon className="size-3.5 shrink-0 text-foreground" /> : null}
          </MenuPrimitive.Item>

          <MenuPrimitive.Separator className="my-1.5 h-px bg-border" />

          <div className="px-2.5 py-1 text-[11px] font-medium text-muted-foreground">
            {isZh ? "入口位置" : "Button Placement"}
          </div>
          <MenuPrimitive.Item
            onClick={() => updateMode("topbar")}
            className={cn(rowClass, mode === "topbar" && "font-medium")}
          >
            <span>{isZh ? "标题栏图标" : "Titlebar Icon"}</span>
            {mode === "topbar" ? <CheckIcon className="size-3.5 shrink-0 text-foreground" /> : null}
          </MenuPrimitive.Item>
          <MenuPrimitive.Item
            onClick={() => updateMode("floating")}
            className={cn(rowClass, mode === "floating" && "font-medium")}
          >
            <span>{isZh ? "悬浮圆钮（中 / EN）" : "Floating Button (中 / EN)"}</span>
            {mode === "floating" ? <CheckIcon className="size-3.5 shrink-0 text-foreground" /> : null}
          </MenuPrimitive.Item>

          <MenuPrimitive.Separator className="my-1.5 h-px bg-border" />

          <MenuPrimitive.Item onClick={handleCheckUpdate} disabled={checkingUpdate} className={rowClass}>
            <span>{isZh ? "检查汉化更新" : "Check for Updates"}</span>
            <span className="text-[11px] text-muted-foreground">{HANS_VERSION}</span>
          </MenuPrimitive.Item>
          <MenuPrimitive.Item onClick={handleAbout} className={rowClass}>
            <span>{isZh ? "关于 cua-spaces-hans" : "About cua-spaces-hans"}</span>
          </MenuPrimitive.Item>

          <MenuPrimitive.Separator className="my-1.5 h-px bg-border" />

          <MenuPrimitive.Item
            onClick={handleRestoreGuide}
            className={cn(rowClass, "text-destructive data-highlighted:text-destructive")}
          >
            <span>{isZh ? "卸载汉化…" : "Uninstall Localization…"}</span>
          </MenuPrimitive.Item>
        </MenuPrimitive.Popup>
      </MenuPrimitive.Positioner>
    </MenuPrimitive.Portal>
  );

  if (mode === "topbar") {
    return (
      <MenuPrimitive.Root open={menuOpen} onOpenChange={setMenuOpen}>
        <Tooltip content={isZh ? "切换界面语言（中 / EN）" : "Switch language (中 / EN)"}>
          <MenuPrimitive.Trigger
            render={
              <Button
                variant="ghost"
                size="icon-sm"
                aria-label={isZh ? "切换界面语言" : "Switch language"}
              >
                <LanguagesIcon className="text-muted-foreground" strokeWidth={1.75} />
              </Button>
            }
          />
        </Tooltip>
        {popup}
      </MenuPrimitive.Root>
    );
  }

  const floatStyle = pos
    ? { left: `${pos.x}px`, top: `${pos.y}px` }
    : { right: "20px", bottom: "20px" };

  return (
    <div className="fixed z-50" style={floatStyle}>
      <MenuPrimitive.Root
        open={menuOpen}
        onOpenChange={(next) => {
          if (suppressClickRef.current) {
            suppressClickRef.current = false;
            return;
          }
          setMenuOpen(next);
        }}
      >
        <MenuPrimitive.Trigger
          render={
            <button
              type="button"
              title={isZh ? "点击切换语言，拖拽移动位置" : "Click to switch language, drag to move"}
              onPointerDown={(e) => {
                if (e.button !== 0) return;
                const rect = e.currentTarget.getBoundingClientRect();
                dragRef.current = {
                  startX: e.clientX,
                  startY: e.clientY,
                  origX: rect.left,
                  origY: rect.top,
                  moved: false,
                };
                e.currentTarget.setPointerCapture(e.pointerId);
              }}
              onPointerMove={(e) => {
                const d = dragRef.current;
                if (!d) return;
                const dx = e.clientX - d.startX;
                const dy = e.clientY - d.startY;
                if (!d.moved && Math.hypot(dx, dy) < 5) return;
                d.moved = true;
                const x = Math.min(Math.max(12, d.origX + dx), Math.max(12, window.innerWidth - 52));
                const y = Math.min(Math.max(44, d.origY + dy), Math.max(44, window.innerHeight - 52));
                setPos({ x, y });
              }}
              onPointerUp={(e) => {
                const d = dragRef.current;
                dragRef.current = null;
                if (!d) return;
                if (d.moved) {
                  suppressClickRef.current = true;
                  const rect = e.currentTarget.getBoundingClientRect();
                  try {
                    localStorage.setItem(POS_KEY, JSON.stringify({ x: Math.round(rect.left), y: Math.round(rect.top) }));
                  } catch {}
                }
              }}
              className="glass flex size-10 select-none items-center justify-center rounded-full border text-xs font-semibold text-foreground shadow-float transition-transform hover:scale-105 active:scale-95"
            >
              {isZh ? "中" : "EN"}
            </button>
          }
        />
        {popup}
      </MenuPrimitive.Root>
    </div>
  );
}

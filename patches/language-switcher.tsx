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

const HANS_VERSION = "v0.1.0";
const MODE_KEY = "cua-spaces:hans-entry-mode";
const POS_KEY = "cua-spaces:hans-float-pos";
const RESTORE_CMD = "./cua-spaces-hans.sh restore";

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

  const handleAbout = () => {
    setMenuOpen(false);
    toast(isZh ? `cua-spaces-hans ${HANS_VERSION}` : `cua-spaces-hans ${HANS_VERSION}`, {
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

          <MenuPrimitive.Item onClick={handleAbout} className={rowClass}>
            <span>{isZh ? "关于 cua-spaces-hans" : "About cua-spaces-hans"}</span>
            <span className="text-[11px] text-muted-foreground">{HANS_VERSION}</span>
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

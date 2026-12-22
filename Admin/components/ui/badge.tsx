import * as React from "react";
import { cn } from "@/lib/utilities/format";

export type BadgeTone =
  | "neutral"
  | "green"
  | "gold"
  | "red"
  | "blue"
  | "gray";

const TONE_CLASSES: Record<BadgeTone, string> = {
  neutral: "bg-[#F8F9F7] text-[#202820] border-[#E5E9E5]",
  green: "bg-[#218653]/10 text-[#0E4B30] border-[#218653]/25",
  gold: "bg-[#D99B26]/12 text-[#8F610C] border-[#D99B26]/30",
  red: "bg-[#D64545]/10 text-[#B42B2B] border-[#D64545]/25",
  blue: "bg-[#3478B9]/10 text-[#225C94] border-[#3478B9]/25",
  gray: "bg-[#E9ECE9]/70 text-[#737B75] border-[#E5E9E5]",
};

export function Badge({
  tone = "neutral",
  className,
  children,
}: {
  tone?: BadgeTone;
  className?: string;
  children: React.ReactNode;
}) {
  return (
    <span
      className={cn(
        "inline-flex items-center rounded-full border px-2.5 py-0.5 text-xs font-medium capitalize whitespace-nowrap",
        TONE_CLASSES[tone],
        className
      )}
    >
      {children}
    </span>
  );
}

export function statusTone(status: string | undefined | null): BadgeTone {
  const s = (status ?? "").toLowerCase();
  if (
    ["active", "approved", "successful", "delivered", "completed", "resolved", "credit"].includes(s)
  ) {
    return "green";
  }
  if (["pending", "processing", "investigating", "draft", "open"].includes(s)) {
    return "gold";
  }
  if (
    ["rejected", "failed", "suspended", "cancelled", "deleted", "debit", "posting_fee"].includes(s)
  ) {
    return "red";
  }
  if (["confirmed", "shipped", "refunded"].includes(s)) {
    return "blue";
  }
  return "gray";
}

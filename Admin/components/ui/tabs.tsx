"use client";

import * as React from "react";
import { cn } from "@/lib/utilities/format";

export interface TabOption {
  value: string;
  label: string;
  count?: number;
}

export function FilterTabs({
  tabs,
  value,
  onChange,
  className,
}: {
  tabs: TabOption[];
  value: string;
  onChange: (value: string) => void;
  className?: string;
}) {
  return (
    <div
      className={cn(
        "inline-flex flex-wrap items-center gap-1 rounded-xl border border-[#E5E9E5] bg-[#F8F9F7] p-1",
        className
      )}
    >
      {tabs.map((tab) => {
        const active = tab.value === value;
        return (
          <button
            key={tab.value}
            type="button"
            onClick={() => onChange(tab.value)}
            className={cn(
              "inline-flex items-center gap-1.5 rounded-lg px-3 py-1.5 text-xs font-medium transition-colors cursor-pointer",
              active
                ? "bg-white text-[#0E4B30] shadow-xs font-semibold"
                : "text-[#737B75] hover:text-[#202820]"
            )}
          >
            <span>{tab.label}</span>
            {tab.count !== undefined ? (
              <span
                className={cn(
                  "rounded-full px-1.5 py-0.5 text-[10px]",
                  active
                    ? "bg-[#0E4B30]/10 text-[#0E4B30]"
                    : "bg-[#E9ECE9] text-[#737B75]"
                )}
              >
                {tab.count}
              </span>
            ) : null}
          </button>
        );
      })}
    </div>
  );
}

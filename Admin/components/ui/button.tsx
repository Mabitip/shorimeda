"use client";

import * as React from "react";
import { Loader2 } from "lucide-react";
import { cn } from "@/lib/utilities/format";

export interface ButtonProps
  extends React.ButtonHTMLAttributes<HTMLButtonElement> {
  variant?: "primary" | "secondary" | "outline" | "ghost" | "danger" | "gold";
  size?: "sm" | "md" | "lg" | "icon";
  loading?: boolean;
}

const VARIANT_CLASSES: Record<NonNullable<ButtonProps["variant"]>, string> = {
  primary:
    "bg-[#0E4B30] text-white hover:bg-[#0A3824] focus-visible:ring-[#0E4B30]/30 shadow-xs",
  gold:
    "bg-[#D99B26] text-white hover:bg-[#C1871B] focus-visible:ring-[#D99B26]/30 shadow-xs",
  secondary:
    "bg-[#F8F9F7] text-[#202820] border border-[#E5E9E5] hover:bg-[#EFF2EE] focus-visible:ring-[#0E4B30]/20",
  outline:
    "bg-white text-[#0E4B30] border border-[#0E4B30] hover:bg-[#0E4B30]/5 focus-visible:ring-[#0E4B30]/25",
  ghost:
    "bg-transparent text-[#202820] hover:bg-[#F8F9F7] focus-visible:ring-[#0E4B30]/20",
  danger:
    "bg-[#D64545] text-white hover:bg-[#BC3737] focus-visible:ring-[#D64545]/30 shadow-xs",
};

const SIZE_CLASSES: Record<NonNullable<ButtonProps["size"]>, string> = {
  sm: "h-9 px-3 text-xs rounded-lg",
  md: "h-10 px-4 text-sm rounded-xl",
  lg: "h-12 px-5 text-sm rounded-xl",
  icon: "h-9 w-9 rounded-lg p-0",
};

export const Button = React.forwardRef<HTMLButtonElement, ButtonProps>(
  (
    {
      className,
      variant = "primary",
      size = "md",
      loading = false,
      disabled,
      children,
      type = "button",
      ...props
    },
    ref
  ) => {
    return (
      <button
        ref={ref}
        type={type}
        disabled={disabled || loading}
        className={cn(
          "inline-flex items-center justify-center gap-2 font-semibold transition-colors focus-visible:outline-none focus-visible:ring-2 disabled:pointer-events-none disabled:opacity-55 cursor-pointer",
          VARIANT_CLASSES[variant],
          SIZE_CLASSES[size],
          className
        )}
        {...props}
      >
        {loading ? <Loader2 className="h-4 w-4 animate-spin" /> : null}
        {children}
      </button>
    );
  }
);
Button.displayName = "Button";

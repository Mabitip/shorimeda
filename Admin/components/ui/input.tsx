import * as React from "react";
import { cn } from "@/lib/utilities/format";

export type InputProps = React.InputHTMLAttributes<HTMLInputElement>;

export const Input = React.forwardRef<HTMLInputElement, InputProps>(
  ({ className, type = "text", ...props }, ref) => {
    return (
      <input
        ref={ref}
        type={type}
        className={cn(
          "flex h-10 w-full rounded-xl border border-[#E5E9E5] bg-[#F7F8F6] px-3.5 py-2 text-sm text-[#202820] placeholder:text-[#737B75] transition-colors focus:border-[#0E4B30] focus:bg-white focus:outline-none focus:ring-2 focus:ring-[#0E4B30]/15 disabled:cursor-not-allowed disabled:opacity-60",
          className
        )}
        {...props}
      />
    );
  }
);
Input.displayName = "Input";

export type TextareaProps = React.TextareaHTMLAttributes<HTMLTextAreaElement>;

export const Textarea = React.forwardRef<HTMLTextAreaElement, TextareaProps>(
  ({ className, ...props }, ref) => {
    return (
      <textarea
        ref={ref}
        className={cn(
          "flex min-h-[96px] w-full rounded-xl border border-[#E5E9E5] bg-[#F7F8F6] px-3.5 py-2.5 text-sm text-[#202820] placeholder:text-[#737B75] transition-colors focus:border-[#0E4B30] focus:bg-white focus:outline-none focus:ring-2 focus:ring-[#0E4B30]/15 disabled:cursor-not-allowed disabled:opacity-60",
          className
        )}
        {...props}
      />
    );
  }
);
Textarea.displayName = "Textarea";

import * as React from "react";
import { cn } from "@/lib/utilities/format";

export type SelectProps = React.SelectHTMLAttributes<HTMLSelectElement>;

export const Select = React.forwardRef<HTMLSelectElement, SelectProps>(
  ({ className, children, ...props }, ref) => {
    return (
      <select
        ref={ref}
        className={cn(
          "flex h-10 w-full rounded-xl border border-[#E5E9E5] bg-[#F7F8F6] px-3 py-2 text-sm text-[#202820] transition-colors focus:border-[#0E4B30] focus:bg-white focus:outline-none focus:ring-2 focus:ring-[#0E4B30]/15 disabled:cursor-not-allowed disabled:opacity-60",
          className
        )}
        {...props}
      >
        {children}
      </select>
    );
  }
);
Select.displayName = "Select";

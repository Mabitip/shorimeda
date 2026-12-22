import { cn } from "@/lib/utilities/format";

export function Skeleton({ className }: { className?: string }) {
  return (
    <div
      className={cn("animate-pulse rounded-xl bg-[#E9ECE9]/80", className)}
    />
  );
}

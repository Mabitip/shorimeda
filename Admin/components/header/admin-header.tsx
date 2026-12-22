"use client";

import * as React from "react";
import Link from "next/link";
import { usePathname, useRouter } from "next/navigation";
import { Bell, LogOut, Menu, Search, Sun } from "lucide-react";
import { ADMIN_NAV_ITEMS } from "@/components/sidebar/admin-sidebar";
import { ADMIN_ROLE_LABELS } from "@/lib/permissions/rbac";
import { Input } from "@/components/ui/input";
import { Button } from "@/components/ui/button";
import { Badge } from "@/components/ui/badge";
import type { AdminUser } from "@/types/admin";

export function AdminHeader({
  user,
  onOpenMobileMenu,
  onLogout,
}: {
  user: AdminUser;
  onOpenMobileMenu: () => void;
  onLogout: () => void;
}) {
  const pathname = usePathname();
  const router = useRouter();
  const [globalQuery, setGlobalQuery] = React.useState("");

  const currentNav = ADMIN_NAV_ITEMS.find(
    (item) => pathname === item.href || pathname.startsWith(`${item.href}/`)
  );
  const pageTitle = currentNav?.label ?? "Admin Console";

  const segments = pathname.split("/").filter(Boolean);

  const handleGlobalSearch = (e: React.FormEvent) => {
    e.preventDefault();
    const q = globalQuery.trim();
    if (!q) return;
    router.push(`/products?search=${encodeURIComponent(q)}`);
  };

  return (
    <header className="sticky top-0 z-30 border-b border-[#E5E9E5] bg-white/95 backdrop-blur-xs">
      <div className="flex h-16 items-center justify-between gap-4 px-4 sm:px-6">
        <div className="flex items-center gap-3 min-w-0">
          <button
            type="button"
            onClick={onOpenMobileMenu}
            className="rounded-lg p-2 text-[#202820] hover:bg-[#F8F9F7] lg:hidden"
            aria-label="Open menu"
          >
            <Menu className="h-5 w-5" />
          </button>

          <div className="min-w-0">
            <h1 className="truncate text-base font-semibold text-[#202820] sm:text-lg">
              {pageTitle}
            </h1>
            <nav
              aria-label="Breadcrumb"
              className="hidden items-center gap-1.5 text-[11px] text-[#737B75] sm:flex"
            >
              <Link href="/dashboard" className="hover:text-[#0E4B30]">
                Shiromeda
              </Link>
              {segments.map((seg, idx) => (
                <React.Fragment key={`${seg}-${idx}`}>
                  <span>/</span>
                  <span className="capitalize text-[#202820]">
                    {seg.replace(/-/g, " ")}
                  </span>
                </React.Fragment>
              ))}
            </nav>
          </div>
        </div>

        <form
          onSubmit={handleGlobalSearch}
          className="hidden max-w-xs flex-1 md:block"
        >
          <div className="relative">
            <Search className="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-[#737B75]" />
            <Input
              value={globalQuery}
              onChange={(e) => setGlobalQuery(e.target.value)}
              placeholder="Search products or listings..."
              className="h-9 pl-9 text-xs"
            />
          </div>
        </form>

        <div className="flex items-center gap-2 sm:gap-3">
          <Link
            href="/settings"
            title="Theme & System Settings (Light Default)"
            className="hidden rounded-xl border border-[#E5E9E5] bg-[#F8F9F7] p-2 text-[#737B75] hover:text-[#0E4B30] sm:inline-flex"
          >
            <Sun className="h-4 w-4" />
          </Link>

          <Link
            href="/notifications"
            title="Notifications"
            className="rounded-xl border border-[#E5E9E5] bg-[#F8F9F7] p-2 text-[#0E4B30] hover:bg-[#EFF2EE]"
          >
            <Bell className="h-4 w-4" />
          </Link>

          <div className="hidden items-center gap-2.5 border-l border-[#E9ECE9] pl-3 sm:flex">
            <div className="text-right">
              <p className="text-xs font-semibold text-[#202820]">
                {user.fullName}
              </p>
              <Badge tone="gold" className="mt-0.5 text-[10px]">
                {ADMIN_ROLE_LABELS[user.role]}
              </Badge>
            </div>
          </div>

          <Button
            variant="secondary"
            size="sm"
            onClick={onLogout}
            title="Log out"
          >
            <LogOut className="h-3.5 w-3.5" />
            <span className="hidden sm:inline">Logout</span>
          </Button>
        </div>
      </div>
    </header>
  );
}

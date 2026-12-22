"use client";

import * as React from "react";
import Link from "next/link";
import { usePathname } from "next/navigation";
import {
  LayoutDashboard,
  Users,
  ShoppingBag,
  CheckSquare,
  FolderTree,
  PackageCheck,
  Wallet,
  CreditCard,
  Coins,
  MapPin,
  Flag,
  MessageSquareWarning,
  Bell,
  Megaphone,
  FileText,
  ShieldCheck,
  History,
  Settings,
  ChevronDown,
  ChevronLeft,
  ChevronRight,
  X,
} from "lucide-react";
import { cn } from "@/lib/utilities/format";
import { hasPermission } from "@/lib/permissions/rbac";
import type { AdminPermission, AdminUser } from "@/types/admin";

export interface NavSubItem {
  label: string;
  href: string;
}

export interface NavItem {
  label: string;
  href: string;
  icon: React.ComponentType<{ className?: string }>;
  permission: AdminPermission;
  children?: NavSubItem[];
}

export const ADMIN_NAV_ITEMS: NavItem[] = [
  { label: "Dashboard", href: "/dashboard", icon: LayoutDashboard, permission: "dashboard:view" },
  { label: "Users", href: "/users", icon: Users, permission: "users:read" },
  { label: "Products", href: "/products", icon: ShoppingBag, permission: "products:read" },
  { label: "Pending Approvals", href: "/approvals", icon: CheckSquare, permission: "products:approve" },
  { label: "Categories", href: "/categories", icon: FolderTree, permission: "categories:read" },
  { label: "Orders", href: "/orders", icon: PackageCheck, permission: "orders:read" },
  { label: "Wallet Management", href: "/wallets", icon: Wallet, permission: "wallets:read" },
  { label: "Payments", href: "/payments", icon: CreditCard, permission: "payments:read" },
  { label: "Posting Fees", href: "/posting-fees", icon: Coins, permission: "posting_fees:read" },
  { label: "Locations", href: "/locations", icon: MapPin, permission: "locations:read" },
  { label: "Reports & Moderation", href: "/reports", icon: Flag, permission: "reports:read" },
  { label: "Messaging Moderation", href: "/messaging", icon: MessageSquareWarning, permission: "reports:read" },
  { label: "Notifications", href: "/notifications", icon: Bell, permission: "notifications:read" },
  {
    label: "Advertisement Management",
    href: "/advertisements",
    icon: Megaphone,
    permission: "content:read",
    children: [
      { label: "Advertisement Overview", href: "/advertisements" },
      { label: "Create Advertisement", href: "/advertisements/create" },
      { label: "All Advertisements", href: "/advertisements?status=all" },
      { label: "Active Advertisements", href: "/advertisements?status=active" },
      { label: "Scheduled Advertisements", href: "/advertisements?status=scheduled" },
      { label: "Expired Advertisements", href: "/advertisements?status=expired" },
      { label: "Draft Advertisements", href: "/advertisements?status=draft" },
      { label: "Advertisement Analytics", href: "/advertisements/analytics" },
      { label: "Advertisement Settings", href: "/advertisements/settings" },
    ],
  },
  { label: "Content Management", href: "/content", icon: FileText, permission: "content:read" },
  { label: "Admin Users & Roles", href: "/administrators", icon: ShieldCheck, permission: "admins:read" },
  { label: "Audit Logs", href: "/audit-logs", icon: History, permission: "audit_logs:read" },
  { label: "System Settings", href: "/settings", icon: Settings, permission: "settings:read" },
];

export function AdminSidebar({
  user,
  collapsed,
  onToggleCollapse,
  mobileOpen,
  onCloseMobile,
}: {
  user: AdminUser;
  collapsed: boolean;
  onToggleCollapse: () => void;
  mobileOpen: boolean;
  onCloseMobile: () => void;
}) {
  const pathname = usePathname();
  const [openMenus, setOpenMenus] = React.useState<Record<string, boolean>>({
    "/advertisements": pathname.startsWith("/advertisements"),
  });

  React.useEffect(() => {
    if (pathname.startsWith("/advertisements")) {
      setOpenMenus((prev) => ({ ...prev, "/advertisements": true }));
    }
  }, [pathname]);

  const allowedItems = ADMIN_NAV_ITEMS.filter((item) =>
    hasPermission(user.role, user.permissions, item.permission)
  );

  const navContent = (
    <div className="flex h-full flex-col border-r border-[#E5E9E5] bg-white">
      <div className="flex h-16 items-center justify-between border-b border-[#E9ECE9] px-4">
        <Link
          href="/dashboard"
          className="flex items-center gap-2.5 overflow-hidden"
          onClick={onCloseMobile}
        >
          <img
            src="/logos/shiromeda-mark.png"
            alt="Shiromeda"
            className="h-9 w-9 shrink-0 rounded-lg object-contain"
          />
          {!collapsed ? (
            <div className="min-w-0">
              <p className="truncate text-sm font-bold tracking-tight text-[#0E4B30]">
                SHIROMEDA
              </p>
              <p className="truncate text-[11px] font-medium text-[#D99B26]">
                Admin Console
              </p>
            </div>
          ) : null}
        </Link>

        <button
          type="button"
          onClick={onToggleCollapse}
          className="hidden rounded-lg p-1.5 text-[#737B75] hover:bg-[#F8F9F7] hover:text-[#202820] lg:inline-flex cursor-pointer"
          aria-label={collapsed ? "Expand sidebar" : "Collapse sidebar"}
        >
          {collapsed ? (
            <ChevronRight className="h-4 w-4" />
          ) : (
            <ChevronLeft className="h-4 w-4" />
          )}
        </button>

        <button
          type="button"
          onClick={onCloseMobile}
          className="rounded-lg p-1.5 text-[#737B75] hover:bg-[#F8F9F7] lg:hidden"
          aria-label="Close navigation menu"
        >
          <X className="h-4 w-4" />
        </button>
      </div>

      <nav className="flex-1 space-y-1 overflow-y-auto px-2.5 py-3">
        {allowedItems.map((item) => {
          const Icon = item.icon;
          const active =
            pathname === item.href || pathname.startsWith(`${item.href}/`);
          const hasChildren = Boolean(item.children?.length);
          const isOpen = Boolean(openMenus[item.href]);

          if (hasChildren && !collapsed) {
            return (
              <div key={item.href} className="space-y-1">
                <button
                  type="button"
                  onClick={() =>
                    setOpenMenus((prev) => ({
                      ...prev,
                      [item.href]: !prev[item.href],
                    }))
                  }
                  className={cn(
                    "flex w-full items-center justify-between rounded-xl px-3 py-2.5 text-sm font-medium transition-colors cursor-pointer",
                    active
                      ? "bg-[#0E4B30] text-white shadow-xs"
                      : "text-[#202820] hover:bg-[#F8F9F7] hover:text-[#0E4B30]"
                  )}
                >
                  <span className="flex min-w-0 items-center gap-3">
                    <Icon
                      className={cn(
                        "h-4 w-4 shrink-0",
                        active ? "text-[#D99B26]" : "text-[#0E4B30]"
                      )}
                    />
                    <span className="truncate">{item.label}</span>
                  </span>
                  <ChevronDown
                    className={cn(
                      "h-4 w-4 shrink-0 transition-transform",
                      isOpen ? "rotate-180" : ""
                    )}
                  />
                </button>
                {isOpen ? (
                  <div className="ml-4 space-y-0.5 border-l border-[#E5E9E5] pl-3">
                    {item.children?.map((sub) => {
                      const subActive = pathname === sub.href;
                      return (
                        <Link
                          key={sub.href}
                          href={sub.href}
                          onClick={onCloseMobile}
                          className={cn(
                            "block rounded-lg px-2.5 py-1.5 text-xs font-medium transition-colors",
                            subActive
                              ? "bg-[#0E4B30]/10 font-semibold text-[#0E4B30]"
                              : "text-[#737B75] hover:bg-[#F8F9F7] hover:text-[#202820]"
                          )}
                        >
                          {sub.label}
                        </Link>
                      );
                    })}
                  </div>
                ) : null}
              </div>
            );
          }

          return (
            <Link
              key={item.href}
              href={item.href}
              onClick={onCloseMobile}
              title={collapsed ? item.label : undefined}
              className={cn(
                "flex items-center gap-3 rounded-xl px-3 py-2.5 text-sm font-medium transition-colors",
                active
                  ? "bg-[#0E4B30] text-white shadow-xs"
                  : "text-[#202820] hover:bg-[#F8F9F7] hover:text-[#0E4B30]",
                collapsed ? "justify-center px-2" : ""
              )}
            >
              <Icon
                className={cn(
                  "h-4 w-4 shrink-0",
                  active ? "text-[#D99B26]" : "text-[#0E4B30]"
                )}
              />
              {!collapsed ? <span className="truncate">{item.label}</span> : null}
            </Link>
          );
        })}
      </nav>
    </div>
  );

  return (
    <>
      {/* Desktop persistent sidebar */}
      <aside
        className={cn(
          "hidden shrink-0 transition-all duration-200 lg:block",
          collapsed ? "w-[72px]" : "w-64"
        )}
      >
        <div className="sticky top-0 h-screen">{navContent}</div>
      </aside>

      {/* Mobile slide-over drawer */}
      {mobileOpen ? (
        <div className="fixed inset-0 z-50 lg:hidden">
          <div
            className="fixed inset-0 bg-[#202820]/40"
            onClick={onCloseMobile}
          />
          <aside className="fixed inset-y-0 left-0 z-50 w-72">
            {navContent}
          </aside>
        </div>
      ) : null}
    </>
  );
}

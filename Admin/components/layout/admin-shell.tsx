"use client";

import * as React from "react";
import { AdminSidebar } from "@/components/sidebar/admin-sidebar";
import { AdminHeader } from "@/components/header/admin-header";
import { useAdminAuth } from "@/hooks/use-admin-auth";
import type { AdminUser } from "@/types/admin";

export function AdminShell({
  initialUser,
  children,
}: {
  initialUser: AdminUser;
  children: React.ReactNode;
}) {
  const { user, logout } = useAdminAuth(initialUser);
  const [collapsed, setCollapsed] = React.useState(false);
  const [mobileOpen, setMobileOpen] = React.useState(false);

  const activeUser = user ?? initialUser;

  return (
    <div className="flex min-h-screen bg-[#F8F9F7]">
      <AdminSidebar
        user={activeUser}
        collapsed={collapsed}
        onToggleCollapse={() => setCollapsed((prev) => !prev)}
        mobileOpen={mobileOpen}
        onCloseMobile={() => setMobileOpen(false)}
      />
      <div className="flex min-w-0 flex-1 flex-col">
        <AdminHeader
          user={activeUser}
          onOpenMobileMenu={() => setMobileOpen(true)}
          onLogout={logout}
        />
        <main className="flex-1 p-4 sm:p-6">{children}</main>
      </div>
    </div>
  );
}

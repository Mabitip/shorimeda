"use client";

import * as React from "react";
import { useQuery, useQueryClient } from "@tanstack/react-query";
import { useRouter } from "next/navigation";
import { adminApiFetch } from "@/lib/api/client";
import { hasPermission } from "@/lib/permissions/rbac";
import type { AdminPermission, AdminUser } from "@/types/admin";

export function useAdminAuth(initialUser?: AdminUser | null) {
  const router = useRouter();
  const queryClient = useQueryClient();

  const sessionQuery = useQuery({
    queryKey: ["admin-session"],
    queryFn: async () => {
      const data = await adminApiFetch<{ user: AdminUser }>(
        "/api/admin/auth/session"
      );
      return data.user;
    },
    initialData: initialUser ?? undefined,
    staleTime: 60_000,
    retry: false,
  });

  const user = sessionQuery.data ?? initialUser ?? null;

  const can = React.useCallback(
    (perm: AdminPermission) =>
      hasPermission(user?.role, user?.permissions, perm),
    [user]
  );

  const logout = React.useCallback(async () => {
    try {
      await adminApiFetch("/api/admin/auth/logout", { method: "POST" });
    } finally {
      queryClient.clear();
      router.replace("/login");
      router.refresh();
    }
  }, [queryClient, router]);

  return {
    user,
    isLoading: sessionQuery.isLoading,
    can,
    logout,
  };
}

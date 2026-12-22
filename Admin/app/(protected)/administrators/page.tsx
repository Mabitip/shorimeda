"use client";

import * as React from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { useForm } from "react-hook-form";
import { zodResolver } from "@hookform/resolvers/zod";
import { Ban, CheckCircle, Pencil, Plus } from "lucide-react";
import { adminApiFetch, AdminApiError } from "@/lib/api/client";
import {
  ADMIN_ROLE_LABELS,
  ROLE_DEFAULT_PERMISSIONS,
} from "@/lib/permissions/rbac";
import {
  adminAccountSchema,
  type AdminAccountInput,
} from "@/lib/validation/schemas";
import { formatDateTime } from "@/lib/utilities/format";
import { DataTable, type DataColumn } from "@/components/tables/data-table";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Select } from "@/components/ui/select";
import { Badge, statusTone } from "@/components/ui/badge";
import { Dialog, DialogContent } from "@/components/ui/dialog";
import { ConfirmDialog } from "@/components/dialogs/confirm-dialog";
import { useToast } from "@/components/ui/toast";
import type { AdminRole, AdminUser, PaginatedResponse } from "@/types/admin";

export default function AdministratorsPage() {
  const { notify } = useToast();
  const queryClient = useQueryClient();

  const [page, setPage] = React.useState(1);
  const [search, setSearch] = React.useState("");
  const [modalOpen, setModalOpen] = React.useState(false);
  const [editing, setEditing] = React.useState<AdminUser | null>(null);
  const [statusTarget, setStatusTarget] = React.useState<AdminUser | null>(null);

  const query = useQuery({
    queryKey: ["admin-administrators", page, search],
    queryFn: () =>
      adminApiFetch<PaginatedResponse<AdminUser>>("/api/admin/administrators", {
        params: { page, limit: 20, search },
      }),
  });

  const form = useForm<AdminAccountInput>({
    resolver: zodResolver(adminAccountSchema),
    defaultValues: {
      fullName: "",
      email: "",
      role: "customer_support",
      password: "",
      status: "active",
    },
  });

  const openCreate = () => {
    setEditing(null);
    form.reset({
      fullName: "",
      email: "",
      role: "customer_support",
      password: "",
      status: "active",
    });
    setModalOpen(true);
  };

  const openEdit = (adm: AdminUser) => {
    setEditing(adm);
    form.reset({
      fullName: adm.fullName,
      email: adm.email,
      role: adm.role,
      password: "",
      status: adm.status,
    });
    setModalOpen(true);
  };

  const saveMutation = useMutation({
    mutationFn: (vals: AdminAccountInput) => {
      const payload = {
        ...vals,
        permissions: ROLE_DEFAULT_PERMISSIONS[vals.role as AdminRole],
      };
      return editing
        ? adminApiFetch(`/api/admin/administrators/${editing.id}`, {
            method: "PATCH",
            body: JSON.stringify(payload),
          })
        : adminApiFetch("/api/admin/administrators", {
            method: "POST",
            body: JSON.stringify(payload),
          });
    },
    onSuccess: () => {
      notify({
        title: editing ? "Administrator updated" : "Administrator provisioned",
        variant: "success",
      });
      setModalOpen(false);
      queryClient.invalidateQueries({ queryKey: ["admin-administrators"] });
    },
    onError: (err) => {
      notify({
        title: "Operation failed",
        description: err instanceof AdminApiError ? err.message : "Error",
        variant: "error",
      });
    },
  });

  const toggleStatusMutation = useMutation({
    mutationFn: (adm: AdminUser) =>
      adminApiFetch(`/api/admin/administrators/${adm.id}`, {
        method: "PATCH",
        body: JSON.stringify({
          status: adm.status === "suspended" ? "active" : "suspended",
        }),
      }),
    onSuccess: () => {
      notify({ title: "Administrator access updated", variant: "success" });
      setStatusTarget(null);
      queryClient.invalidateQueries({ queryKey: ["admin-administrators"] });
    },
    onError: (err) => {
      notify({
        title: "Update failed",
        description: err instanceof AdminApiError ? err.message : "Error",
        variant: "error",
      });
    },
  });

  const columns: DataColumn<AdminUser>[] = [
    {
      key: "fullName",
      header: "Administrator",
      render: (a) => (
        <div>
          <p className="font-semibold text-[#202820]">{a.fullName}</p>
          <p className="text-xs text-[#737B75]">{a.email}</p>
        </div>
      ),
      exportValue: (a) => `${a.fullName} (${a.email})`,
    },
    {
      key: "role",
      header: "Role",
      render: (a) => (
        <Badge tone="gold">{ADMIN_ROLE_LABELS[a.role] ?? a.role}</Badge>
      ),
      exportValue: (a) => a.role,
    },
    {
      key: "status",
      header: "Status",
      render: (a) => <Badge tone={statusTone(a.status)}>{a.status}</Badge>,
      exportValue: (a) => a.status,
    },
    {
      key: "lastLoginAt",
      header: "Last Login",
      render: (a) => (
        <span className="text-xs">
          {a.lastLoginAt ? formatDateTime(a.lastLoginAt) : "Never"}
        </span>
      ),
      exportValue: (a) => a.lastLoginAt ?? "",
    },
    {
      key: "actions",
      header: "Actions",
      render: (a) => (
        <div className="flex items-center gap-1.5">
          <Button size="sm" variant="secondary" onClick={() => openEdit(a)}>
            <Pencil className="h-3.5 w-3.5" />
          </Button>
          <Button
            size="sm"
            variant="secondary"
            onClick={() => setStatusTarget(a)}
          >
            {a.status === "suspended" ? (
              <CheckCircle className="h-3.5 w-3.5 text-[#218653]" />
            ) : (
              <Ban className="h-3.5 w-3.5 text-[#D64545]" />
            )}
          </Button>
        </div>
      ),
    },
  ];

  const apiErr = query.error as AdminApiError | null;
  const selectedRole = form.watch("role") as AdminRole;

  return (
    <div className="space-y-4">
      <div className="flex flex-col gap-3 sm:flex-row sm:items-center sm:justify-between">
        <div>
          <h2 className="text-lg font-semibold text-[#202820]">
            Administrator Accounts &amp; RBAC Roles
          </h2>
          <p className="text-xs text-[#737B75]">
            Super Admins manage administrator access across Product, Finance, Support, and Content roles.
          </p>
        </div>
        <Button onClick={openCreate}>
          <Plus className="h-4 w-4" />
          Add Administrator
        </Button>
      </div>

      <DataTable
        columns={columns}
        rows={query.data?.items ?? []}
        total={query.data?.total ?? 0}
        page={page}
        limit={20}
        onPageChange={setPage}
        search={search}
        onSearchChange={setSearch}
        searchPlaceholder="Search administrators..."
        loading={query.isLoading}
        error={
          apiErr
            ? { message: apiErr.message, endpointMissing: apiErr.endpointMissing }
            : null
        }
        onRetry={() => query.refetch()}
        exportFilename="shiromeda-administrators.csv"
      />

      <Dialog open={modalOpen} onOpenChange={setModalOpen}>
        <DialogContent
          title={editing ? "Edit Administrator" : "Create Administrator"}
          description="Role permissions are strictly enforced on the backend API."
        >
          <form
            onSubmit={form.handleSubmit((vals) => saveMutation.mutate(vals))}
            className="space-y-3"
          >
            <div>
              <label className="mb-1 block text-xs font-semibold">Full Name</label>
              <Input {...form.register("fullName")} />
            </div>
            <div>
              <label className="mb-1 block text-xs font-semibold">Email</label>
              <Input type="email" {...form.register("email")} />
            </div>
            <div>
              <label className="mb-1 block text-xs font-semibold">RBAC Role</label>
              <Select {...form.register("role")}>
                <option value="super_admin">Super Admin</option>
                <option value="administrator">Administrator</option>
                <option value="product_manager">Product Manager</option>
                <option value="customer_support">Customer Support</option>
                <option value="finance_manager">Finance Manager</option>
                <option value="content_manager">Content Manager</option>
              </Select>
            </div>

            <div className="rounded-xl border border-[#E9ECE9] bg-[#F8F9F7] p-3">
              <p className="mb-1.5 text-[11px] font-semibold text-[#202820]">
                Granted Permissions for {ADMIN_ROLE_LABELS[selectedRole]}:
              </p>
              <div className="flex flex-wrap gap-1">
                {ROLE_DEFAULT_PERMISSIONS[selectedRole].map((perm) => (
                  <Badge key={perm} tone="neutral" className="text-[10px]">
                    {perm}
                  </Badge>
                ))}
              </div>
            </div>

            <div>
              <label className="mb-1 block text-xs font-semibold">
                {editing ? "New Password (Optional)" : "Temporary Password"}
              </label>
              <Input type="password" {...form.register("password")} />
            </div>

            <div className="flex justify-end gap-2 pt-2">
              <Button variant="secondary" onClick={() => setModalOpen(false)}>
                Cancel
              </Button>
              <Button type="submit" loading={saveMutation.isPending}>
                Save Administrator
              </Button>
            </div>
          </form>
        </DialogContent>
      </Dialog>

      <ConfirmDialog
        open={Boolean(statusTarget)}
        onOpenChange={(o) => !o && setStatusTarget(null)}
        title={
          statusTarget?.status === "suspended"
            ? "Restore Administrator Access"
            : "Suspend Administrator Access"
        }
        description={`Change console access status for ${statusTarget?.fullName}?`}
        confirmLabel={
          statusTarget?.status === "suspended" ? "Restore Access" : "Suspend Admin"
        }
        destructive={statusTarget?.status !== "suspended"}
        loading={toggleStatusMutation.isPending}
        onConfirm={() => {
          if (statusTarget) toggleStatusMutation.mutate(statusTarget);
        }}
      />
    </div>
  );
}

"use client";

import * as React from "react";
import Link from "next/link";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { useForm } from "react-hook-form";
import { zodResolver } from "@hookform/resolvers/zod";
import { Eye, Plus, Trash2, Ban, CheckCircle } from "lucide-react";
import { adminApiFetch, AdminApiError } from "@/lib/api/client";
import { createUserSchema, type CreateUserInput } from "@/lib/validation/schemas";
import { formatDate, formatEtb } from "@/lib/utilities/format";
import { DataTable, type DataColumn } from "@/components/tables/data-table";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Select } from "@/components/ui/select";
import { Badge, statusTone } from "@/components/ui/badge";
import { Dialog, DialogContent } from "@/components/ui/dialog";
import { ConfirmDialog } from "@/components/dialogs/confirm-dialog";
import { useToast } from "@/components/ui/toast";
import type { MarketplaceUser, PaginatedResponse } from "@/types/admin";

export default function UsersPage() {
  const { notify } = useToast();
  const queryClient = useQueryClient();

  const [page, setPage] = React.useState(1);
  const [search, setSearch] = React.useState("");
  const [statusFilter, setStatusFilter] = React.useState("");
  const [createOpen, setCreateOpen] = React.useState(false);
  const [deleteTarget, setDeleteTarget] = React.useState<MarketplaceUser | null>(null);
  const [suspendTarget, setSuspendTarget] = React.useState<MarketplaceUser | null>(null);

  const query = useQuery({
    queryKey: ["admin-users", page, search, statusFilter],
    queryFn: () =>
      adminApiFetch<PaginatedResponse<MarketplaceUser>>("/api/admin/users", {
        params: { page, limit: 20, search, status: statusFilter },
      }),
  });

  const form = useForm<CreateUserInput>({
    resolver: zodResolver(createUserSchema),
    defaultValues: { fullName: "", email: "", phone: "", password: "" },
  });

  const createMutation = useMutation({
    mutationFn: (payload: CreateUserInput) =>
      adminApiFetch("/api/admin/users", {
        method: "POST",
        body: JSON.stringify(payload),
      }),
    onSuccess: () => {
      notify({ title: "User created", variant: "success" });
      setCreateOpen(false);
      form.reset();
      queryClient.invalidateQueries({ queryKey: ["admin-users"] });
    },
    onError: (err) => {
      notify({
        title: "Failed to create user",
        description: err instanceof AdminApiError ? err.message : "Server error",
        variant: "error",
      });
    },
  });

  const statusMutation = useMutation({
    mutationFn: ({ id, status }: { id: string; status: string }) =>
      adminApiFetch(`/api/admin/users/${id}/status`, {
        method: "PATCH",
        body: JSON.stringify({ status }),
      }),
    onSuccess: () => {
      notify({ title: "User status updated", variant: "success" });
      setSuspendTarget(null);
      queryClient.invalidateQueries({ queryKey: ["admin-users"] });
    },
    onError: (err) => {
      notify({
        title: "Status update failed",
        description: err instanceof AdminApiError ? err.message : "Server error",
        variant: "error",
      });
    },
  });

  const deleteMutation = useMutation({
    mutationFn: (id: string) =>
      adminApiFetch(`/api/admin/users/${id}`, { method: "DELETE" }),
    onSuccess: () => {
      notify({ title: "User account removed", variant: "success" });
      setDeleteTarget(null);
      queryClient.invalidateQueries({ queryKey: ["admin-users"] });
    },
    onError: (err) => {
      notify({
        title: "Deletion failed",
        description: err instanceof AdminApiError ? err.message : "Server error",
        variant: "error",
      });
    },
  });

  const columns: DataColumn<MarketplaceUser>[] = [
    {
      key: "fullName",
      header: "User",
      render: (u) => (
        <div>
          <p className="font-semibold text-[#202820]">{u.fullName}</p>
          <p className="text-xs text-[#737B75]">{u.email}</p>
        </div>
      ),
      exportValue: (u) => `${u.fullName} (${u.email})`,
    },
    {
      key: "phone",
      header: "Phone",
      render: (u) => <span className="text-xs">{u.phone}</span>,
      exportValue: (u) => u.phone,
    },
    {
      key: "status",
      header: "Status",
      render: (u) => <Badge tone={statusTone(u.status)}>{u.status}</Badge>,
      exportValue: (u) => u.status,
    },
    {
      key: "walletBalance",
      header: "Wallet",
      render: (u) => (
        <span className="font-medium text-[#0E4B30]">
          {formatEtb(u.walletBalanceEtb)}
        </span>
      ),
      exportValue: (u) => u.walletBalanceEtb,
    },
    {
      key: "totalProducts",
      header: "Products / Orders",
      render: (u) => (
        <span className="text-xs text-[#737B75]">
          {u.totalProducts} listings · {u.totalOrders} orders
        </span>
      ),
      exportValue: (u) => `${u.totalProducts} / ${u.totalOrders}`,
    },
    {
      key: "createdAt",
      header: "Registered",
      render: (u) => <span className="text-xs">{formatDate(u.createdAt)}</span>,
      exportValue: (u) => u.createdAt,
    },
    {
      key: "actions",
      header: "Actions",
      render: (u) => (
        <div className="flex items-center gap-1.5">
          <Link href={`/users/${u.id}`}>
            <Button variant="secondary" size="sm" title="View details">
              <Eye className="h-3.5 w-3.5" />
            </Button>
          </Link>
          <Button
            variant="secondary"
            size="sm"
            title={u.status === "suspended" ? "Reactivate user" : "Suspend user"}
            onClick={() => setSuspendTarget(u)}
          >
            {u.status === "suspended" ? (
              <CheckCircle className="h-3.5 w-3.5 text-[#218653]" />
            ) : (
              <Ban className="h-3.5 w-3.5 text-[#D99B26]" />
            )}
          </Button>
          <Button
            variant="secondary"
            size="sm"
            title="Delete user"
            onClick={() => setDeleteTarget(u)}
          >
            <Trash2 className="h-3.5 w-3.5 text-[#D64545]" />
          </Button>
        </div>
      ),
    },
  ];

  const apiErr = query.error as AdminApiError | null;

  return (
    <div className="space-y-4">
      <div className="flex flex-col gap-3 sm:flex-row sm:items-center sm:justify-between">
        <div>
          <h2 className="text-lg font-semibold text-[#202820]">
            Registered Marketplace Users
          </h2>
          <p className="text-xs text-[#737B75]">
            Inspect user profiles, suspend violating accounts, or create authorized accounts.
          </p>
        </div>
        <Button onClick={() => setCreateOpen(true)}>
          <Plus className="h-4 w-4" />
          Add User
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
        onSearchChange={(val) => {
          setPage(1);
          setSearch(val);
        }}
        searchPlaceholder="Search by name, email, or phone..."
        loading={query.isLoading}
        error={
          apiErr
            ? { message: apiErr.message, endpointMissing: apiErr.endpointMissing }
            : null
        }
        onRetry={() => query.refetch()}
        exportFilename="shiromeda-users.csv"
        toolbarExtra={
          <Select
            value={statusFilter}
            onChange={(e) => {
              setPage(1);
              setStatusFilter(e.target.value);
            }}
            className="w-40"
          >
            <option value="">All Statuses</option>
            <option value="active">Active</option>
            <option value="pending">Pending Verification</option>
            <option value="suspended">Suspended</option>
          </Select>
        }
      />

      <Dialog open={createOpen} onOpenChange={setCreateOpen}>
        <DialogContent
          title="Create Marketplace User"
          description="Only authorized administrators can provision new customer/seller accounts."
        >
          <form
            onSubmit={form.handleSubmit((vals) => createMutation.mutate(vals))}
            className="space-y-3"
          >
            <div>
              <label className="mb-1 block text-xs font-semibold">Full Name</label>
              <Input {...form.register("fullName")} />
              {form.formState.errors.fullName ? (
                <p className="mt-1 text-xs text-[#D64545]">
                  {form.formState.errors.fullName.message}
                </p>
              ) : null}
            </div>
            <div>
              <label className="mb-1 block text-xs font-semibold">Email</label>
              <Input type="email" {...form.register("email")} />
              {form.formState.errors.email ? (
                <p className="mt-1 text-xs text-[#D64545]">
                  {form.formState.errors.email.message}
                </p>
              ) : null}
            </div>
            <div>
              <label className="mb-1 block text-xs font-semibold">Phone</label>
              <Input placeholder="+2519..." {...form.register("phone")} />
              {form.formState.errors.phone ? (
                <p className="mt-1 text-xs text-[#D64545]">
                  {form.formState.errors.phone.message}
                </p>
              ) : null}
            </div>
            <div>
              <label className="mb-1 block text-xs font-semibold">
                Initial Password
              </label>
              <Input type="password" {...form.register("password")} />
              {form.formState.errors.password ? (
                <p className="mt-1 text-xs text-[#D64545]">
                  {form.formState.errors.password.message}
                </p>
              ) : null}
            </div>
            <div className="flex justify-end gap-2 pt-2">
              <Button
                variant="secondary"
                onClick={() => setCreateOpen(false)}
              >
                Cancel
              </Button>
              <Button type="submit" loading={createMutation.isPending}>
                Create User
              </Button>
            </div>
          </form>
        </DialogContent>
      </Dialog>

      <ConfirmDialog
        open={Boolean(suspendTarget)}
        onOpenChange={(open) => !open && setSuspendTarget(null)}
        title={
          suspendTarget?.status === "suspended"
            ? "Reactivate User Account"
            : "Suspend User Account"
        }
        description={
          suspendTarget?.status === "suspended"
            ? `Restore full marketplace access for ${suspendTarget.fullName}?`
            : `Suspend ${suspendTarget?.fullName}? They will no longer be able to log in or publish listings.`
        }
        confirmLabel={
          suspendTarget?.status === "suspended" ? "Reactivate" : "Suspend User"
        }
        destructive={suspendTarget?.status !== "suspended"}
        loading={statusMutation.isPending}
        onConfirm={() => {
          if (!suspendTarget) return;
          statusMutation.mutate({
            id: suspendTarget.id,
            status:
              suspendTarget.status === "suspended" ? "active" : "suspended",
          });
        }}
      />

      <ConfirmDialog
        open={Boolean(deleteTarget)}
        onOpenChange={(open) => !open && setDeleteTarget(null)}
        title="Delete Marketplace User"
        description={`Permanently delete or deactivate ${deleteTarget?.fullName} in accordance with data retention rules?`}
        confirmLabel="Delete Account"
        destructive
        loading={deleteMutation.isPending}
        onConfirm={() => {
          if (deleteTarget) deleteMutation.mutate(deleteTarget.id);
        }}
      />
    </div>
  );
}

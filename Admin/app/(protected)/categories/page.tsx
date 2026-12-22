"use client";

import * as React from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { useForm } from "react-hook-form";
import { zodResolver } from "@hookform/resolvers/zod";
import { Pencil, Plus, Trash2 } from "lucide-react";
import { adminApiFetch, AdminApiError } from "@/lib/api/client";
import { categorySchema, type CategoryInput } from "@/lib/validation/schemas";
import { DataTable, type DataColumn } from "@/components/tables/data-table";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Switch } from "@/components/ui/switch";
import { Badge } from "@/components/ui/badge";
import { Dialog, DialogContent } from "@/components/ui/dialog";
import { ConfirmDialog } from "@/components/dialogs/confirm-dialog";
import { useToast } from "@/components/ui/toast";
import type { CategoryItem, PaginatedResponse } from "@/types/admin";

export default function CategoriesPage() {
  const { notify } = useToast();
  const queryClient = useQueryClient();

  const [page, setPage] = React.useState(1);
  const [search, setSearch] = React.useState("");
  const [modalOpen, setModalOpen] = React.useState(false);
  const [editing, setEditing] = React.useState<CategoryItem | null>(null);
  const [deleteTarget, setDeleteTarget] = React.useState<CategoryItem | null>(null);

  const query = useQuery({
    queryKey: ["admin-categories", page, search],
    queryFn: () =>
      adminApiFetch<PaginatedResponse<CategoryItem>>("/api/admin/categories", {
        params: { page, limit: 30, search },
      }),
  });

  const form = useForm<CategoryInput>({
    resolver: zodResolver(categorySchema),
    defaultValues: {
      name: "",
      slug: "",
      nameAm: "",
      nameOm: "",
      nameTi: "",
      icon: "",
      sortOrder: 0,
      isActive: true,
    },
  });

  const openCreate = () => {
    setEditing(null);
    form.reset({
      name: "",
      slug: "",
      nameAm: "",
      nameOm: "",
      nameTi: "",
      icon: "",
      sortOrder: 0,
      isActive: true,
    });
    setModalOpen(true);
  };

  const openEdit = (cat: CategoryItem) => {
    setEditing(cat);
    form.reset({
      name: cat.name,
      slug: cat.slug,
      nameAm: cat.nameAm ?? "",
      nameOm: cat.nameOm ?? "",
      nameTi: cat.nameTi ?? "",
      icon: cat.icon ?? "",
      sortOrder: cat.sortOrder,
      isActive: cat.isActive,
    });
    setModalOpen(true);
  };

  const saveMutation = useMutation({
    mutationFn: (vals: CategoryInput) =>
      editing
        ? adminApiFetch(`/api/admin/categories/${editing.id}`, {
            method: "PATCH",
            body: JSON.stringify(vals),
          })
        : adminApiFetch("/api/admin/categories", {
            method: "POST",
            body: JSON.stringify(vals),
          }),
    onSuccess: () => {
      notify({
        title: editing ? "Category updated" : "Category created",
        variant: "success",
      });
      setModalOpen(false);
      queryClient.invalidateQueries({ queryKey: ["admin-categories"] });
    },
    onError: (err) => {
      notify({
        title: "Save failed",
        description: err instanceof AdminApiError ? err.message : "Error",
        variant: "error",
      });
    },
  });

  const deleteMutation = useMutation({
    mutationFn: (id: string) =>
      adminApiFetch(`/api/admin/categories/${id}`, { method: "DELETE" }),
    onSuccess: () => {
      notify({ title: "Category deleted", variant: "success" });
      setDeleteTarget(null);
      queryClient.invalidateQueries({ queryKey: ["admin-categories"] });
    },
    onError: (err) => {
      notify({
        title: "Cannot delete category",
        description: err instanceof AdminApiError ? err.message : "Error",
        variant: "error",
      });
    },
  });

  const columns: DataColumn<CategoryItem>[] = [
    {
      key: "name",
      header: "Category (EN / AM / OM / TI)",
      render: (c) => (
        <div>
          <p className="font-semibold text-[#202820]">{c.name}</p>
          <p className="text-xs text-[#737B75]">
            {[c.nameAm, c.nameOm, c.nameTi].filter(Boolean).join(" · ") || "—"}
          </p>
        </div>
      ),
      exportValue: (c) => c.name,
    },
    {
      key: "sortOrder",
      header: "Order",
      render: (c) => <span>{c.sortOrder}</span>,
      exportValue: (c) => c.sortOrder,
    },
    {
      key: "productCount",
      header: "Assigned Products",
      render: (c) => <Badge tone="neutral">{c.productCount} products</Badge>,
      exportValue: (c) => c.productCount,
    },
    {
      key: "isActive",
      header: "Status",
      render: (c) => (
        <Badge tone={c.isActive ? "green" : "gray"}>
          {c.isActive ? "Active" : "Inactive"}
        </Badge>
      ),
      exportValue: (c) => (c.isActive ? "Active" : "Inactive"),
    },
    {
      key: "actions",
      header: "Actions",
      render: (c) => (
        <div className="flex items-center gap-1.5">
          <Button variant="secondary" size="sm" onClick={() => openEdit(c)}>
            <Pencil className="h-3.5 w-3.5" />
          </Button>
          <Button
            variant="secondary"
            size="sm"
            disabled={c.productCount > 0}
            title={
              c.productCount > 0
                ? "Reassign products before deleting category"
                : "Delete category"
            }
            onClick={() => setDeleteTarget(c)}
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
            Category Management
          </h2>
          <p className="text-xs text-[#737B75]">
            Organize Habesha fashion categories with multilingual labels and safeguard orphan products.
          </p>
        </div>
        <Button onClick={openCreate}>
          <Plus className="h-4 w-4" />
          New Category
        </Button>
      </div>

      <DataTable
        columns={columns}
        rows={query.data?.items ?? []}
        total={query.data?.total ?? 0}
        page={page}
        limit={30}
        onPageChange={setPage}
        search={search}
        onSearchChange={setSearch}
        searchPlaceholder="Search categories..."
        loading={query.isLoading}
        error={
          apiErr
            ? { message: apiErr.message, endpointMissing: apiErr.endpointMissing }
            : null
        }
        onRetry={() => query.refetch()}
        exportFilename="shiromeda-categories.csv"
      />

      <Dialog open={modalOpen} onOpenChange={setModalOpen}>
        <DialogContent
          title={editing ? "Edit Category" : "Create Category"}
          description="Supports English, Amharic, Afaan Oromo, and Tigrinya translations."
        >
          <form
            onSubmit={form.handleSubmit((vals) => saveMutation.mutate(vals))}
            className="space-y-3"
          >
            <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
              <div>
                <label className="mb-1 block text-xs font-semibold">English Name</label>
                <Input placeholder="Habesha Kemis" {...form.register("name")} />
              </div>
              <div>
                <label className="mb-1 block text-xs font-semibold">URL Slug</label>
                <Input placeholder="habesha-kemis" {...form.register("slug")} />
              </div>
            </div>
            <div className="grid grid-cols-1 gap-3 sm:grid-cols-3">
              <div>
                <label className="mb-1 block text-xs font-semibold">Amharic (አማርኛ)</label>
                <Input placeholder="የሐበሻ ቀሚስ" {...form.register("nameAm")} />
              </div>
              <div>
                <label className="mb-1 block text-xs font-semibold">Afaan Oromo</label>
                <Input {...form.register("nameOm")} />
              </div>
              <div>
                <label className="mb-1 block text-xs font-semibold">Tigrinya</label>
                <Input {...form.register("nameTi")} />
              </div>
            </div>
            <div className="grid grid-cols-2 gap-3">
              <div>
                <label className="mb-1 block text-xs font-semibold">Sort Order</label>
                <Input type="number" {...form.register("sortOrder")} />
              </div>
              <div className="flex items-end gap-2 pb-2">
                <Switch
                  checked={form.watch("isActive")}
                  onCheckedChange={(v) => form.setValue("isActive", v)}
                />
                <span className="text-xs font-medium">Active Category</span>
              </div>
            </div>
            <div className="flex justify-end gap-2 pt-2">
              <Button variant="secondary" onClick={() => setModalOpen(false)}>
                Cancel
              </Button>
              <Button type="submit" loading={saveMutation.isPending}>
                Save Category
              </Button>
            </div>
          </form>
        </DialogContent>
      </Dialog>

      <ConfirmDialog
        open={Boolean(deleteTarget)}
        onOpenChange={(o) => !o && setDeleteTarget(null)}
        title="Delete Category"
        description={`Delete "${deleteTarget?.name}"? Only categories with zero assigned products can be removed.`}
        confirmLabel="Delete"
        destructive
        loading={deleteMutation.isPending}
        onConfirm={() => {
          if (deleteTarget) deleteMutation.mutate(deleteTarget.id);
        }}
      />
    </div>
  );
}

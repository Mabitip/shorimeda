"use client";

import * as React from "react";
import { useSearchParams } from "next/navigation";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { useForm } from "react-hook-form";
import { zodResolver } from "@hookform/resolvers/zod";
import { Pencil, Plus, Trash2, Upload } from "lucide-react";
import { adminApiFetch, AdminApiError } from "@/lib/api/client";
import { productFormSchema, type ProductFormInput } from "@/lib/validation/schemas";
import { formatDate, formatEtb } from "@/lib/utilities/format";
import { DataTable, type DataColumn } from "@/components/tables/data-table";
import { Button } from "@/components/ui/button";
import { Input, Textarea } from "@/components/ui/input";
import { Select } from "@/components/ui/select";
import { Badge, statusTone } from "@/components/ui/badge";
import { Dialog, DialogContent } from "@/components/ui/dialog";
import { FilterTabs } from "@/components/ui/tabs";
import { ConfirmDialog } from "@/components/dialogs/confirm-dialog";
import { useToast } from "@/components/ui/toast";
import type { CategoryItem, MarketplaceProduct, PaginatedResponse } from "@/types/admin";

function ProductsPageInner() {
  const searchParams = useSearchParams();
  const { notify } = useToast();
  const queryClient = useQueryClient();

  const [page, setPage] = React.useState(1);
  const [search, setSearch] = React.useState(searchParams.get("search") ?? "");
  const [statusTab, setStatusTab] = React.useState("all");
  const [listingTypeFilter, setListingTypeFilter] = React.useState("");
  const [categoryFilter, setCategoryFilter] = React.useState("");
  const [locationFilter, setLocationFilter] = React.useState("");
  const [minPrice, setMinPrice] = React.useState("");
  const [maxPrice, setMaxPrice] = React.useState("");
  const [selectedIds, setSelectedIds] = React.useState<string[]>([]);

  const [modalOpen, setModalOpen] = React.useState(false);
  const [editing, setEditing] = React.useState<MarketplaceProduct | null>(null);
  const [imageUrls, setImageUrls] = React.useState<string[]>([]);
  const [uploading, setUploading] = React.useState(false);
  const [deleteTarget, setDeleteTarget] = React.useState<MarketplaceProduct | null>(null);

  const productsQuery = useQuery({
    queryKey: [
      "admin-products",
      page,
      search,
      statusTab,
      listingTypeFilter,
      categoryFilter,
      locationFilter,
      minPrice,
      maxPrice,
    ],
    queryFn: () =>
      adminApiFetch<PaginatedResponse<MarketplaceProduct>>("/api/admin/products", {
        params: {
          page,
          limit: 20,
          search,
          status: statusTab === "all" ? "" : statusTab,
          listingType: listingTypeFilter,
          categoryId: categoryFilter,
          location: locationFilter,
          minPrice,
          maxPrice,
        },
      }),
  });

  const categoriesQuery = useQuery({
    queryKey: ["admin-categories-list"],
    queryFn: () =>
      adminApiFetch<PaginatedResponse<CategoryItem>>("/api/admin/categories", {
        params: { limit: 100 },
      }),
  });

  const form = useForm<ProductFormInput>({
    resolver: zodResolver(productFormSchema),
    defaultValues: {
      title: "",
      description: "",
      priceEtb: 0,
      listingType: "buy",
      rentPeriod: "day",
      categoryId: "",
      condition: "New",
      location: "",
      status: "active",
      quantity: 1,
    },
  });

  const openCreate = () => {
    setEditing(null);
    setImageUrls([]);
    form.reset({
      title: "",
      description: "",
      priceEtb: 0,
      listingType: "buy",
      categoryId: categoriesQuery.data?.items[0]?.id ?? "",
      condition: "New",
      location: "",
      status: "active",
      quantity: 1,
    });
    setModalOpen(true);
  };

  const openEdit = (p: MarketplaceProduct) => {
    setEditing(p);
    setImageUrls(p.images ?? []);
    form.reset({
      title: p.title,
      description: p.description,
      priceEtb: p.priceEtb,
      listingType: p.listingType ?? "buy",
      rentPeriod: p.rentPeriod ?? "day",
      securityDeposit: p.securityDeposit ?? 0,
      minimumRentalDuration: p.minimumRentalDuration ?? "1 day",
      rentalTerms: p.rentalTerms ?? "",
      deliveryOptions: p.deliveryOptions ?? "Pickup & Delivery",
      categoryId: p.categoryId,
      condition: p.condition ?? "New",
      location: p.location,
      status: p.status,
      quantity: p.quantity ?? 1,
    });
    setModalOpen(true);
  };

  const handleImageUpload = async (files: FileList | null) => {
    if (!files?.length) return;
    setUploading(true);
    try {
      const fd = new FormData();
      Array.from(files).forEach((f) => fd.append("images", f));
      const res = await adminApiFetch<{ urls?: string[]; images?: string[] }>(
        "/api/admin/uploads/images",
        { method: "POST", body: fd }
      );
      const added = res.urls ?? res.images ?? [];
      setImageUrls((prev) => [...prev, ...added]);
      notify({ title: `${added.length} image(s) uploaded`, variant: "success" });
    } catch (err) {
      notify({
        title: "Upload failed",
        description: err instanceof AdminApiError ? err.message : "Error uploading image",
        variant: "error",
      });
    } finally {
      setUploading(false);
    }
  };

  const saveMutation = useMutation({
    mutationFn: (vals: ProductFormInput) =>
      editing
        ? adminApiFetch(`/api/admin/products/${editing.id}`, {
            method: "PATCH",
            body: JSON.stringify({ ...vals, images: imageUrls }),
          })
        : adminApiFetch("/api/admin/products", {
            method: "POST",
            body: JSON.stringify({ ...vals, images: imageUrls }),
          }),
    onSuccess: () => {
      notify({
        title: editing ? "Product updated" : "Product created",
        variant: "success",
      });
      setModalOpen(false);
      queryClient.invalidateQueries({ queryKey: ["admin-products"] });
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
      adminApiFetch(`/api/admin/products/${id}`, { method: "DELETE" }),
    onSuccess: () => {
      notify({ title: "Product deleted", variant: "success" });
      setDeleteTarget(null);
      queryClient.invalidateQueries({ queryKey: ["admin-products"] });
    },
    onError: (err) => {
      notify({
        title: "Delete failed",
        description: err instanceof AdminApiError ? err.message : "Error",
        variant: "error",
      });
    },
  });

  const bulkStatusMutation = useMutation({
    mutationFn: (status: string) =>
      adminApiFetch("/api/admin/products/bulk-status", {
        method: "POST",
        body: JSON.stringify({ productIds: selectedIds, status }),
      }),
    onSuccess: () => {
      notify({ title: "Bulk status updated", variant: "success" });
      setSelectedIds([]);
      queryClient.invalidateQueries({ queryKey: ["admin-products"] });
    },
    onError: (err) => {
      notify({
        title: "Bulk update failed",
        description: err instanceof AdminApiError ? err.message : "Error",
        variant: "error",
      });
    },
  });

  const columns: DataColumn<MarketplaceProduct>[] = [
    {
      key: "title",
      header: "Product",
      render: (p) => (
        <div className="flex items-center gap-3">
          <div className="h-10 w-10 shrink-0 overflow-hidden rounded-lg border border-[#E5E9E5] bg-[#F8F9F7]">
            {(p.images?.[0] || p.thumbnailUrl) ? (
              <img
                src={(() => {
                  const raw = p.images?.[0] || p.thumbnailUrl || "";
                  return raw.startsWith("assets/") ? `/${raw}` : raw;
                })()}
                alt={p.title}
                className="h-full w-full object-cover"
              />
            ) : null}
          </div>
          <div className="min-w-0">
            <p className="truncate font-semibold text-[#202820] max-w-[210px]">{p.title}</p>
            <p className="text-xs text-[#737B75]">{p.categoryName} · {p.sellerName}</p>
          </div>
        </div>
      ),
      exportValue: (p) => `${p.title} (${p.sellerName})`,
    },
    {
      key: "listingType",
      header: "Type",
      render: (p) => (
        <Badge tone={p.listingType === "rent" ? "green" : "gold"}>
          {p.listingType === "rent" ? "Rent" : "Buy"}
        </Badge>
      ),
      exportValue: (p) => (p.listingType === "rent" ? "RENT" : "SALE"),
    },
    {
      key: "priceEtb",
      header: "Price",
      render: (p) => (
        <span className="font-semibold text-[#0E4B30]">
          {formatEtb(p.priceEtb)}
          {p.listingType === "rent" ? ` / ${p.rentPeriod || "day"}` : ""}
        </span>
      ),
      exportValue: (p) => p.priceEtb,
    },
    {
      key: "location",
      header: "Location",
      render: (p) => <span className="text-xs">{p.location}</span>,
      exportValue: (p) => p.location,
    },
    {
      key: "status",
      header: "Status",
      render: (p) => (
        <Badge tone={statusTone(p.status)}>{p.status.replace(/_/g, " ")}</Badge>
      ),
      exportValue: (p) => p.status,
    },
    {
      key: "createdAt",
      header: "Published",
      render: (p) => <span className="text-xs">{formatDate(p.createdAt)}</span>,
      exportValue: (p) => p.createdAt,
    },
    {
      key: "actions",
      header: "Actions",
      render: (p) => (
        <div className="flex items-center gap-1.5">
          <Button variant="secondary" size="sm" onClick={() => openEdit(p)}>
            <Pencil className="h-3.5 w-3.5" />
          </Button>
          <Button variant="secondary" size="sm" onClick={() => setDeleteTarget(p)}>
            <Trash2 className="h-3.5 w-3.5 text-[#D64545]" />
          </Button>
        </div>
      ),
    },
  ];

  const apiErr = productsQuery.error as AdminApiError | null;

  return (
    <div className="space-y-4">
      <div className="flex flex-col gap-3 sm:flex-row sm:items-center sm:justify-between">
        <div>
          <h2 className="text-lg font-semibold text-[#202820]">
            Marketplace Products
          </h2>
          <p className="text-xs text-[#737B75]">
            Create, edit, filter, suspend, or remove Habesha fashion &amp; cultural listings.
          </p>
        </div>
        <Button onClick={openCreate}>
          <Plus className="h-4 w-4" />
          Create Product
        </Button>
      </div>

      <FilterTabs
        value={statusTab}
        onChange={(v) => {
          setPage(1);
          setStatusTab(v);
        }}
        tabs={[
          { value: "all", label: "All" },
          { value: "active", label: "Active" },
          { value: "pending", label: "Pending" },
          { value: "rejected", label: "Rejected" },
          { value: "sold", label: "Sold Out" },
          { value: "expired", label: "Expired" },
          { value: "suspended", label: "Suspended" },
        ]}
      />

      <DataTable
        columns={columns}
        rows={productsQuery.data?.items ?? []}
        total={productsQuery.data?.total ?? 0}
        page={page}
        limit={20}
        onPageChange={setPage}
        search={search}
        onSearchChange={(v) => {
          setPage(1);
          setSearch(v);
        }}
        searchPlaceholder="Search product title or seller..."
        loading={productsQuery.isLoading}
        error={
          apiErr
            ? { message: apiErr.message, endpointMissing: apiErr.endpointMissing }
            : null
        }
        onRetry={() => productsQuery.refetch()}
        exportFilename="shiromeda-products.csv"
        selectable
        selectedIds={selectedIds}
        onSelectedIdsChange={setSelectedIds}
        bulkActions={
          <Button
            size="sm"
            variant="danger"
            loading={bulkStatusMutation.isPending}
            onClick={() => bulkStatusMutation.mutate("suspended")}
          >
            Suspend Selected
          </Button>
        }
        toolbarExtra={
          <div className="flex flex-wrap items-center gap-2">
            <Select
              value={listingTypeFilter}
              onChange={(e) => {
                setPage(1);
                setListingTypeFilter(e.target.value);
              }}
              className="w-36"
            >
              <option value="">All Types</option>
              <option value="rent">Rent Listings</option>
              <option value="buy">Sale / Buy Listings</option>
            </Select>
            <Select
              value={categoryFilter}
              onChange={(e) => {
                setPage(1);
                setCategoryFilter(e.target.value);
              }}
              className="w-40"
            >
              <option value="">All Categories</option>
              {(categoriesQuery.data?.items ?? []).map((c) => (
                <option key={c.id} value={c.id}>
                  {c.name}
                </option>
              ))}
            </Select>
            <Input
              value={locationFilter}
              onChange={(e) => {
                setPage(1);
                setLocationFilter(e.target.value);
              }}
              placeholder="Location..."
              className="w-32"
            />
            <Input
              type="number"
              value={minPrice}
              onChange={(e) => setMinPrice(e.target.value)}
              placeholder="Min ETB"
              className="w-24"
            />
            <Input
              type="number"
              value={maxPrice}
              onChange={(e) => setMaxPrice(e.target.value)}
              placeholder="Max ETB"
              className="w-24"
            />
          </div>
        }
      />

      <Dialog open={modalOpen} onOpenChange={setModalOpen}>
        <DialogContent
          className="max-w-2xl"
          title={editing ? "Edit Product" : "Create New Product"}
          description="Product updates persist through the authenticated backend API."
        >
          <form
            onSubmit={form.handleSubmit((vals) => saveMutation.mutate(vals))}
            className="space-y-3"
          >
            <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
              <div className="sm:col-span-2">
                <label className="mb-1 block text-xs font-semibold">Title</label>
                <Input {...form.register("title")} />
                {form.formState.errors.title ? (
                  <p className="mt-1 text-xs text-[#D64545]">
                    {form.formState.errors.title.message}
                  </p>
                ) : null}
              </div>

              <div>
                <label className="mb-1 block text-xs font-semibold">Listing Type</label>
                <Select {...form.register("listingType")}>
                  <option value="buy">Sell / Buy Product</option>
                  <option value="rent">Rent Product</option>
                </Select>
              </div>

              <div>
                <label className="mb-1 block text-xs font-semibold">Category</label>
                <Select {...form.register("categoryId")}>
                  <option value="">Select category</option>
                  {(categoriesQuery.data?.items ?? []).map((c) => (
                    <option key={c.id} value={c.id}>
                      {c.name}
                    </option>
                  ))}
                </Select>
              </div>

              <div>
                <label className="mb-1 block text-xs font-semibold">
                  {form.watch("listingType") === "rent" ? "Rental Price (ETB)" : "Selling Price (ETB)"}
                </label>
                <Input type="number" step="0.01" {...form.register("priceEtb")} />
              </div>

              {form.watch("listingType") === "rent" ? (
                <>
                  <div>
                    <label className="mb-1 block text-xs font-semibold">Rental Period</label>
                    <Select {...form.register("rentPeriod")}>
                      <option value="hour">Per Hour</option>
                      <option value="day">Per Day</option>
                      <option value="week">Per Week</option>
                      <option value="month">Per Month</option>
                    </Select>
                  </div>
                  <div>
                    <label className="mb-1 block text-xs font-semibold">Security Deposit (ETB)</label>
                    <Input type="number" {...form.register("securityDeposit")} />
                  </div>
                  <div>
                    <label className="mb-1 block text-xs font-semibold">Min Rental Duration</label>
                    <Input placeholder="e.g. 1 day" {...form.register("minimumRentalDuration")} />
                  </div>
                </>
              ) : null}

              <div>
                <label className="mb-1 block text-xs font-semibold">Location</label>
                <Input placeholder="Addis Ababa, Bole" {...form.register("location")} />
              </div>

              <div>
                <label className="mb-1 block text-xs font-semibold">Status</label>
                <Select {...form.register("status")}>
                  <option value="active">Active</option>
                  <option value="pending">Pending</option>
                  <option value="draft">Draft</option>
                  <option value="sold">Sold Out</option>
                  <option value="suspended">Suspended</option>
                </Select>
              </div>

              <div>
                <label className="mb-1 block text-xs font-semibold">Condition</label>
                <Input {...form.register("condition")} />
              </div>

              <div>
                <label className="mb-1 block text-xs font-semibold">Quantity</label>
                <Input type="number" {...form.register("quantity")} />
              </div>

              <div className="sm:col-span-2">
                <label className="mb-1 block text-xs font-semibold">Description</label>
                <Textarea {...form.register("description")} />
              </div>

              <div className="sm:col-span-2 space-y-2">
                <div className="flex items-center justify-between">
                  <label className="text-xs font-semibold">Product Images</label>
                  <label className="inline-flex cursor-pointer items-center gap-1.5 rounded-lg border border-[#0E4B30] px-2.5 py-1 text-xs font-semibold text-[#0E4B30] hover:bg-[#0E4B30]/5">
                    <Upload className="h-3.5 w-3.5" />
                    {uploading ? "Uploading..." : "Upload Images"}
                    <input
                      type="file"
                      multiple
                      accept="image/*"
                      className="hidden"
                      onChange={(e) => handleImageUpload(e.target.files)}
                    />
                  </label>
                </div>
                <div className="flex flex-wrap gap-2">
                  {imageUrls.map((url, idx) => (
                    <div
                      key={`${url}-${idx}`}
                      className="relative h-16 w-16 overflow-hidden rounded-lg border border-[#E5E9E5]"
                    >
                      <img
                        src={url.startsWith("assets/") ? `/${url}` : url}
                        alt="Uploaded"
                        className="h-full w-full object-cover"
                      />
                      <button
                        type="button"
                        onClick={() =>
                          setImageUrls((prev) => prev.filter((_, i) => i !== idx))
                        }
                        className="absolute right-0.5 top-0.5 rounded bg-white/90 px-1 text-[10px] text-[#D64545]"
                      >
                        ×
                      </button>
                    </div>
                  ))}
                </div>
              </div>
            </div>

            <div className="flex justify-end gap-2 pt-3">
              <Button variant="secondary" onClick={() => setModalOpen(false)}>
                Cancel
              </Button>
              <Button type="submit" loading={saveMutation.isPending}>
                {editing ? "Save Changes" : "Publish Product"}
              </Button>
            </div>
          </form>
        </DialogContent>
      </Dialog>

      <ConfirmDialog
        open={Boolean(deleteTarget)}
        onOpenChange={(o) => !o && setDeleteTarget(null)}
        title="Delete Product Listing"
        description={`Remove "${deleteTarget?.title}" from Shiromeda? Audit records will be preserved.`}
        confirmLabel="Delete Product"
        destructive
        loading={deleteMutation.isPending}
        onConfirm={() => {
          if (deleteTarget) deleteMutation.mutate(deleteTarget.id);
        }}
      />
    </div>
  );
}

export default function ProductsPage() {
  return (
    <React.Suspense fallback={<div className="text-sm text-[#737B75]">Loading products...</div>}>
      <ProductsPageInner />
    </React.Suspense>
  );
}

"use client";

import * as React from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { useForm } from "react-hook-form";
import { zodResolver } from "@hookform/resolvers/zod";
import { Pencil, Plus } from "lucide-react";
import { adminApiFetch, AdminApiError } from "@/lib/api/client";
import { locationSchema, type LocationInput } from "@/lib/validation/schemas";
import { DataTable, type DataColumn } from "@/components/tables/data-table";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Select } from "@/components/ui/select";
import { Switch } from "@/components/ui/switch";
import { Badge } from "@/components/ui/badge";
import { Dialog, DialogContent } from "@/components/ui/dialog";
import { useToast } from "@/components/ui/toast";
import type { LocationItem, PaginatedResponse } from "@/types/admin";

export default function LocationsPage() {
  const { notify } = useToast();
  const queryClient = useQueryClient();

  const [page, setPage] = React.useState(1);
  const [search, setSearch] = React.useState("");
  const [levelFilter, setLevelFilter] = React.useState("");
  const [modalOpen, setModalOpen] = React.useState(false);
  const [editing, setEditing] = React.useState<LocationItem | null>(null);

  const query = useQuery({
    queryKey: ["admin-locations", page, search, levelFilter],
    queryFn: () =>
      adminApiFetch<PaginatedResponse<LocationItem>>("/api/admin/locations", {
        params: { page, limit: 30, search, level: levelFilter },
      }),
  });

  const form = useForm<LocationInput>({
    resolver: zodResolver(locationSchema),
    defaultValues: { name: "", level: "region", parentId: "", isActive: true },
  });

  const openCreate = () => {
    setEditing(null);
    form.reset({ name: "", level: "region", parentId: "", isActive: true });
    setModalOpen(true);
  };

  const openEdit = (loc: LocationItem) => {
    setEditing(loc);
    form.reset({
      name: loc.name,
      level: loc.level,
      parentId: loc.parentId ?? "",
      isActive: loc.isActive,
    });
    setModalOpen(true);
  };

  const saveMutation = useMutation({
    mutationFn: (vals: LocationInput) =>
      editing
        ? adminApiFetch(`/api/admin/locations/${editing.id}`, {
            method: "PATCH",
            body: JSON.stringify(vals),
          })
        : adminApiFetch("/api/admin/locations", {
            method: "POST",
            body: JSON.stringify(vals),
          }),
    onSuccess: () => {
      notify({
        title: editing ? "Location updated" : "Location added",
        variant: "success",
      });
      setModalOpen(false);
      queryClient.invalidateQueries({ queryKey: ["admin-locations"] });
    },
    onError: (err) => {
      notify({
        title: "Save failed",
        description: err instanceof AdminApiError ? err.message : "Error",
        variant: "error",
      });
    },
  });

  const columns: DataColumn<LocationItem>[] = [
    {
      key: "name",
      header: "Location Name",
      render: (l) => (
        <div>
          <p className="font-semibold text-[#202820]">{l.name}</p>
          {l.parentName ? (
            <p className="text-xs text-[#737B75]">Parent: {l.parentName}</p>
          ) : null}
        </div>
      ),
      exportValue: (l) => l.name,
    },
    {
      key: "level",
      header: "Level",
      render: (l) => <Badge tone="neutral">{l.level.replace(/_/g, " ")}</Badge>,
      exportValue: (l) => l.level,
    },
    {
      key: "productCount",
      header: "Products",
      render: (l) => <span>{l.productCount}</span>,
      exportValue: (l) => l.productCount,
    },
    {
      key: "isActive",
      header: "Status",
      render: (l) => (
        <Badge tone={l.isActive ? "green" : "gray"}>
          {l.isActive ? "Active" : "Disabled"}
        </Badge>
      ),
      exportValue: (l) => (l.isActive ? "Active" : "Disabled"),
    },
    {
      key: "actions",
      header: "Actions",
      render: (l) => (
        <Button size="sm" variant="secondary" onClick={() => openEdit(l)}>
          <Pencil className="h-3.5 w-3.5" />
        </Button>
      ),
    },
  ];

  const apiErr = query.error as AdminApiError | null;

  return (
    <div className="space-y-4">
      <div className="flex flex-col gap-3 sm:flex-row sm:items-center sm:justify-between">
        <div>
          <h2 className="text-lg font-semibold text-[#202820]">
            Ethiopian Administrative Locations
          </h2>
          <p className="text-xs text-[#737B75]">
            Manage Regions, Cities, Towns, Sub-cities, and Neighborhoods used by Shiromeda sellers.
          </p>
        </div>
        <Button onClick={openCreate}>
          <Plus className="h-4 w-4" />
          Add Location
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
        searchPlaceholder="Search Ethiopian regions, cities, or sub-cities..."
        loading={query.isLoading}
        error={
          apiErr
            ? { message: apiErr.message, endpointMissing: apiErr.endpointMissing }
            : null
        }
        onRetry={() => query.refetch()}
        exportFilename="shiromeda-locations.csv"
        toolbarExtra={
          <Select
            value={levelFilter}
            onChange={(e) => {
              setPage(1);
              setLevelFilter(e.target.value);
            }}
            className="w-40"
          >
            <option value="">All Levels</option>
            <option value="region">Region</option>
            <option value="city">City / Town</option>
            <option value="sub_city">Sub-city</option>
            <option value="neighborhood">Neighborhood</option>
          </Select>
        }
      />

      <Dialog open={modalOpen} onOpenChange={setModalOpen}>
        <DialogContent
          title={editing ? "Edit Location" : "Add Location"}
          description="Follows Ethiopia's latest regional and municipal administrative hierarchy."
        >
          <form
            onSubmit={form.handleSubmit((vals) => saveMutation.mutate(vals))}
            className="space-y-3"
          >
            <div>
              <label className="mb-1 block text-xs font-semibold">Location Name</label>
              <Input placeholder="e.g. Addis Ababa / Bole" {...form.register("name")} />
            </div>
            <div>
              <label className="mb-1 block text-xs font-semibold">Hierarchy Level</label>
              <Select {...form.register("level")}>
                <option value="region">Region</option>
                <option value="city">City / Town</option>
                <option value="sub_city">Sub-city</option>
                <option value="neighborhood">Neighborhood</option>
              </Select>
            </div>
            <div>
              <label className="mb-1 block text-xs font-semibold">Parent Location ID (Optional)</label>
              <Input placeholder="loc_..." {...form.register("parentId")} />
            </div>
            <div className="flex items-center gap-2 pt-1">
              <Switch
                checked={form.watch("isActive")}
                onCheckedChange={(v) => form.setValue("isActive", v)}
              />
              <span className="text-xs font-medium">Available for Seller Selection</span>
            </div>
            <div className="flex justify-end gap-2 pt-2">
              <Button variant="secondary" onClick={() => setModalOpen(false)}>
                Cancel
              </Button>
              <Button type="submit" loading={saveMutation.isPending}>
                Save Location
              </Button>
            </div>
          </form>
        </DialogContent>
      </Dialog>
    </div>
  );
}

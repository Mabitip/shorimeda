"use client";

import * as React from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { Eye } from "lucide-react";
import { adminApiFetch, AdminApiError } from "@/lib/api/client";
import { formatDateTime, formatEtb } from "@/lib/utilities/format";
import { DataTable, type DataColumn } from "@/components/tables/data-table";
import { FilterTabs } from "@/components/ui/tabs";
import { Button } from "@/components/ui/button";
import { Badge, statusTone } from "@/components/ui/badge";
import { Select } from "@/components/ui/select";
import { Textarea } from "@/components/ui/input";
import { Dialog, DialogContent } from "@/components/ui/dialog";
import { useToast } from "@/components/ui/toast";
import type { OrderItemRecord, PaginatedResponse } from "@/types/admin";

export default function OrdersPage() {
  const { notify } = useToast();
  const queryClient = useQueryClient();

  const [page, setPage] = React.useState(1);
  const [search, setSearch] = React.useState("");
  const [statusTab, setStatusTab] = React.useState("all");
  const [selectedOrder, setSelectedOrder] = React.useState<OrderItemRecord | null>(null);
  const [nextStatus, setNextStatus] = React.useState("confirmed");
  const [internalNote, setInternalNote] = React.useState("");

  const query = useQuery({
    queryKey: ["admin-orders", page, search, statusTab],
    queryFn: () =>
      adminApiFetch<PaginatedResponse<OrderItemRecord>>("/api/admin/orders", {
        params: {
          page,
          limit: 20,
          search,
          status: statusTab === "all" ? "" : statusTab,
        },
      }),
  });

  const updateOrderMutation = useMutation({
    mutationFn: () => {
      if (!selectedOrder) throw new Error("No order selected");
      return adminApiFetch(`/api/admin/orders/${selectedOrder.id}`, {
        method: "PATCH",
        body: JSON.stringify({ status: nextStatus, note: internalNote }),
      });
    },
    onSuccess: () => {
      notify({ title: "Order updated with audit entry", variant: "success" });
      setSelectedOrder(null);
      setInternalNote("");
      queryClient.invalidateQueries({ queryKey: ["admin-orders"] });
    },
    onError: (err) => {
      notify({
        title: "Order update failed",
        description: err instanceof AdminApiError ? err.message : "Error",
        variant: "error",
      });
    },
  });

  const columns: DataColumn<OrderItemRecord>[] = [
    {
      key: "orderNumber",
      header: "Order #",
      render: (o) => <span className="font-semibold text-[#0E4B30]">{o.orderNumber}</span>,
      exportValue: (o) => o.orderNumber,
    },
    {
      key: "customerName",
      header: "Customer / Seller",
      render: (o) => (
        <div>
          <p className="text-sm font-medium">{o.customerName}</p>
          <p className="text-xs text-[#737B75]">Seller: {o.sellerName}</p>
        </div>
      ),
      exportValue: (o) => `${o.customerName} <- ${o.sellerName}`,
    },
    {
      key: "quantity",
      header: "Product / Qty",
      render: (o) => (
        <span className="text-xs">
          {o.productTitle} (×{o.quantity})
        </span>
      ),
      exportValue: (o) => `${o.productTitle} x${o.quantity}`,
    },
    {
      key: "totalPriceEtb",
      header: "Total",
      render: (o) => <span className="font-semibold">{formatEtb(o.totalPriceEtb)}</span>,
      exportValue: (o) => o.totalPriceEtb,
    },
    {
      key: "paymentStatus",
      header: "Payment",
      render: (o) => (
        <Badge tone={statusTone(o.paymentStatus)}>{o.paymentStatus}</Badge>
      ),
      exportValue: (o) => o.paymentStatus,
    },
    {
      key: "orderStatus",
      header: "Order Status",
      render: (o) => <Badge tone={statusTone(o.orderStatus)}>{o.orderStatus}</Badge>,
      exportValue: (o) => o.orderStatus,
    },
    {
      key: "createdAt",
      header: "Date",
      render: (o) => <span className="text-xs">{formatDateTime(o.createdAt)}</span>,
      exportValue: (o) => o.createdAt,
    },
    {
      key: "actions",
      header: "Manage",
      render: (o) => (
        <Button
          size="sm"
          variant="secondary"
          onClick={() => {
            setSelectedOrder(o);
            setNextStatus(o.orderStatus);
            setInternalNote(o.internalNotes ?? "");
          }}
        >
          <Eye className="h-3.5 w-3.5" />
          Details
        </Button>
      ),
    },
  ];

  const apiErr = query.error as AdminApiError | null;

  return (
    <div className="space-y-4">
      <div>
        <h2 className="text-lg font-semibold text-[#202820]">Order Management</h2>
        <p className="text-xs text-[#737B75]">
          Review order fulfillment stages, payment confirmation, and authorized cancellations.
        </p>
      </div>

      <FilterTabs
        value={statusTab}
        onChange={(v) => {
          setPage(1);
          setStatusTab(v);
        }}
        tabs={[
          { value: "all", label: "All Orders" },
          { value: "pending", label: "Pending" },
          { value: "confirmed", label: "Confirmed" },
          { value: "processing", label: "Processing" },
          { value: "shipped", label: "Shipped" },
          { value: "delivered", label: "Delivered" },
          { value: "cancelled", label: "Cancelled" },
          { value: "refunded", label: "Refunded" },
        ]}
      />

      <DataTable
        columns={columns}
        rows={query.data?.items ?? []}
        total={query.data?.total ?? 0}
        page={page}
        limit={20}
        onPageChange={setPage}
        search={search}
        onSearchChange={(v) => {
          setPage(1);
          setSearch(v);
        }}
        searchPlaceholder="Search by order #, customer, or seller..."
        loading={query.isLoading}
        error={
          apiErr
            ? { message: apiErr.message, endpointMissing: apiErr.endpointMissing }
            : null
        }
        onRetry={() => query.refetch()}
        exportFilename="shiromeda-orders.csv"
      />

      <Dialog
        open={Boolean(selectedOrder)}
        onOpenChange={(o) => !o && setSelectedOrder(null)}
      >
        <DialogContent
          title={`Order ${selectedOrder?.orderNumber ?? ""}`}
          description="Status updates are validated and audited by the Next.js backend."
        >
          {selectedOrder ? (
            <div className="space-y-4">
              <div className="rounded-xl border border-[#E9ECE9] bg-[#F8F9F7] p-3 text-xs space-y-1">
                <p>
                  <strong>Customer:</strong> {selectedOrder.customerName}
                </p>
                <p>
                  <strong>Seller:</strong> {selectedOrder.sellerName}
                </p>
                <p>
                  <strong>Total:</strong> {formatEtb(selectedOrder.totalPriceEtb)} (Payment:{" "}
                  {selectedOrder.paymentStatus})
                </p>
              </div>
              <div>
                <label className="mb-1 block text-xs font-semibold">Order Status</label>
                <Select
                  value={nextStatus}
                  onChange={(e) => setNextStatus(e.target.value)}
                >
                  <option value="pending">Pending</option>
                  <option value="confirmed">Confirmed</option>
                  <option value="processing">Processing</option>
                  <option value="shipped">Shipped</option>
                  <option value="delivered">Delivered</option>
                  <option value="cancelled">Cancelled</option>
                  <option value="refunded">Refunded</option>
                </Select>
              </div>
              <div>
                <label className="mb-1 block text-xs font-semibold">
                  Internal Investigation / Audit Note
                </label>
                <Textarea
                  value={internalNote}
                  onChange={(e) => setInternalNote(e.target.value)}
                  placeholder="Document reason for status change or refund check..."
                />
              </div>
              <div className="flex justify-end gap-2">
                <Button variant="secondary" onClick={() => setSelectedOrder(null)}>
                  Close
                </Button>
                <Button
                  loading={updateOrderMutation.isPending}
                  onClick={() => updateOrderMutation.mutate()}
                >
                  Update Order
                </Button>
              </div>
            </div>
          ) : null}
        </DialogContent>
      </Dialog>
    </div>
  );
}

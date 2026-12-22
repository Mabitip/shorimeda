"use client";

import * as React from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { Check, X, MapPin } from "lucide-react";
import { adminApiFetch, AdminApiError } from "@/lib/api/client";
import { formatDateTime, formatEtb } from "@/lib/utilities/format";
import { Card, CardContent } from "@/components/ui/card";
import { Button } from "@/components/ui/button";
import { Textarea } from "@/components/ui/input";
import { Badge } from "@/components/ui/badge";
import { Dialog, DialogContent } from "@/components/ui/dialog";
import { EmptyState, ErrorState } from "@/components/ui/state-view";
import { Skeleton } from "@/components/ui/skeleton";
import { FilterTabs } from "@/components/ui/tabs";
import { useToast } from "@/components/ui/toast";
import type { MarketplaceProduct, PaginatedResponse } from "@/types/admin";

export default function ApprovalsPage() {
  const { notify } = useToast();
  const queryClient = useQueryClient();
  const [listingTypeTab, setListingTypeTab] = React.useState("all");
  const [rejectTarget, setRejectTarget] = React.useState<MarketplaceProduct | null>(null);
  const [reason, setReason] = React.useState("");

  const query = useQuery({
    queryKey: ["admin-approvals", listingTypeTab],
    queryFn: () =>
      adminApiFetch<PaginatedResponse<MarketplaceProduct>>("/api/admin/approvals", {
        params: {
          status: "pending",
          listingType: listingTypeTab === "all" ? "" : listingTypeTab,
          limit: 30,
        },
      }),
  });

  const approveMutation = useMutation({
    mutationFn: (id: string) =>
      adminApiFetch(`/api/admin/approvals/${id}/approve`, { method: "POST" }),
    onSuccess: () => {
      notify({ title: "Product approved & published", variant: "success" });
      queryClient.invalidateQueries({ queryKey: ["admin-approvals"] });
    },
    onError: (err) => {
      notify({
        title: "Approval failed",
        description: err instanceof AdminApiError ? err.message : "Error",
        variant: "error",
      });
    },
  });

  const rejectMutation = useMutation({
    mutationFn: ({ id, rejectionReason }: { id: string; rejectionReason: string }) =>
      adminApiFetch(`/api/admin/approvals/${id}/reject`, {
        method: "POST",
        body: JSON.stringify({ reason: rejectionReason }),
      }),
    onSuccess: () => {
      notify({ title: "Product rejected & seller notified", variant: "info" });
      setRejectTarget(null);
      setReason("");
      queryClient.invalidateQueries({ queryKey: ["admin-approvals"] });
    },
    onError: (err) => {
      notify({
        title: "Rejection failed",
        description: err instanceof AdminApiError ? err.message : "Error",
        variant: "error",
      });
    },
  });

  const apiErr = query.error as AdminApiError | null;

  return (
    <div className="space-y-4">
      <div>
        <h2 className="text-lg font-semibold text-[#202820]">
          Pending Product Approvals
        </h2>
        <p className="text-xs text-[#737B75]">
          Inspect submitted Habesha listings, photos, pricing, and locations before approving public visibility.
        </p>
      </div>

      <FilterTabs
        value={listingTypeTab}
        onChange={setListingTypeTab}
        tabs={[
          { value: "all", label: "All Pending" },
          { value: "rent", label: "Pending Rentals" },
          { value: "buy", label: "Pending Sales" },
        ]}
      />

      {apiErr ? (
        <ErrorState
          message={apiErr.message}
          endpointMissing={apiErr.endpointMissing}
          onRetry={() => query.refetch()}
        />
      ) : query.isLoading ? (
        <div className="grid grid-cols-1 gap-4 md:grid-cols-2">
          {Array.from({ length: 4 }).map((_, i) => (
            <Skeleton key={i} className="h-56 w-full" />
          ))}
        </div>
      ) : (query.data?.items?.length ?? 0) === 0 ? (
        <EmptyState
          title="Approval queue is clear"
          description="All submitted products have been reviewed."
        />
      ) : (
        <div className="grid grid-cols-1 gap-4 md:grid-cols-2">
          {query.data?.items.map((product) => (
            <Card key={product.id}>
              <CardContent className="space-y-4 p-5">
                <div className="flex gap-3 overflow-x-auto pb-1">
                  {product.images?.length ? (
                    product.images.map((img, i) => (
                      <img
                        key={`${product.id}-img-${i}`}
                        src={img.startsWith("assets/") ? `/${img}` : img}
                        alt={product.title}
                        className="h-24 w-24 shrink-0 rounded-xl border border-[#E5E9E5] object-cover"
                      />
                    ))
                  ) : (
                    <div className="flex h-24 w-24 items-center justify-center rounded-xl border border-[#E5E9E5] bg-[#F8F9F7] text-xs text-[#737B75]">
                      No Photo
                    </div>
                  )}
                </div>

                <div className="flex items-start justify-between gap-3">
                  <div>
                    <h3 className="text-base font-semibold text-[#202820]">
                      {product.title}
                    </h3>
                    <p className="text-xs text-[#737B75]">
                      {product.categoryName} · Seller: {product.sellerName}
                    </p>
                  </div>
                  <div className="flex items-center gap-1.5">
                    <Badge tone={product.listingType === "rent" ? "green" : "gold"}>
                      {product.listingType === "rent" ? "Rent" : "Buy"}
                    </Badge>
                    <Badge tone="gold">Pending</Badge>
                  </div>
                </div>

                <p className="line-clamp-3 text-xs text-[#202820]">
                  {product.description}
                </p>

                <div className="flex flex-wrap items-center justify-between gap-2 border-t border-[#E9ECE9] pt-3 text-xs">
                  <span className="text-sm font-bold text-[#0E4B30]">
                    {formatEtb(product.priceEtb)}
                    {product.listingType === "rent" ? ` / ${product.rentPeriod || "day"}` : ""}
                  </span>
                  <span className="inline-flex items-center gap-1 text-[#737B75]">
                    <MapPin className="h-3.5 w-3.5 text-[#0E4B30]" />
                    {product.location}
                  </span>
                  <span className="text-[#737B75]">
                    {formatDateTime(product.createdAt)}
                  </span>
                </div>

                <div className="flex items-center gap-2">
                  <Button
                    className="flex-1"
                    loading={approveMutation.isPending}
                    onClick={() => approveMutation.mutate(product.id)}
                  >
                    <Check className="h-4 w-4" />
                    Approve Listing
                  </Button>
                  <Button
                    variant="danger"
                    className="flex-1"
                    onClick={() => {
                      setRejectTarget(product);
                      setReason("");
                    }}
                  >
                    <X className="h-4 w-4" />
                    Reject
                  </Button>
                </div>
              </CardContent>
            </Card>
          ))}
        </div>
      )}

      <Dialog
        open={Boolean(rejectTarget)}
        onOpenChange={(o) => !o && setRejectTarget(null)}
      >
        <DialogContent
          title="Reject Product Submission"
          description={`Provide a clear reason sent to ${rejectTarget?.sellerName} via notification.`}
        >
          <div className="space-y-3">
            <Textarea
              value={reason}
              onChange={(e) => setReason(e.target.value)}
              placeholder="Explain what needs correction (e.g., unclear garment photos, prohibited item, inaccurate pricing)..."
            />
            <div className="flex justify-end gap-2">
              <Button variant="secondary" onClick={() => setRejectTarget(null)}>
                Cancel
              </Button>
              <Button
                variant="danger"
                disabled={reason.trim().length < 5}
                loading={rejectMutation.isPending}
                onClick={() => {
                  if (!rejectTarget) return;
                  rejectMutation.mutate({
                    id: rejectTarget.id,
                    rejectionReason: reason.trim(),
                  });
                }}
              >
                Send Rejection
              </Button>
            </div>
          </div>
        </DialogContent>
      </Dialog>
    </div>
  );
}

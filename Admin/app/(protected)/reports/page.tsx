"use client";

import * as React from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { ShieldAlert } from "lucide-react";
import { adminApiFetch, AdminApiError } from "@/lib/api/client";
import { formatDateTime } from "@/lib/utilities/format";
import { DataTable, type DataColumn } from "@/components/tables/data-table";
import { FilterTabs } from "@/components/ui/tabs";
import { Button } from "@/components/ui/button";
import { Select } from "@/components/ui/select";
import { Textarea } from "@/components/ui/input";
import { Badge, statusTone } from "@/components/ui/badge";
import { Dialog, DialogContent } from "@/components/ui/dialog";
import { useToast } from "@/components/ui/toast";
import type { ModerationReport, PaginatedResponse } from "@/types/admin";

export default function ReportsPage() {
  const { notify } = useToast();
  const queryClient = useQueryClient();

  const [page, setPage] = React.useState(1);
  const [search, setSearch] = React.useState("");
  const [statusTab, setStatusTab] = React.useState("open");
  const [selected, setSelected] = React.useState<ModerationReport | null>(null);
  const [actionType, setActionType] = React.useState("investigating");
  const [resolutionNotes, setResolutionNotes] = React.useState("");

  const query = useQuery({
    queryKey: ["admin-reports", page, search, statusTab],
    queryFn: () =>
      adminApiFetch<PaginatedResponse<ModerationReport>>("/api/admin/reports", {
        params: {
          page,
          limit: 20,
          search,
          status: statusTab === "all" ? "" : statusTab,
        },
      }),
  });

  const resolveMutation = useMutation({
    mutationFn: () => {
      if (!selected) throw new Error("No report selected");
      return adminApiFetch(`/api/admin/reports/${selected.id}`, {
        method: "PATCH",
        body: JSON.stringify({
          action: actionType,
          resolutionNotes,
        }),
      });
    },
    onSuccess: () => {
      notify({ title: "Moderation action recorded", variant: "success" });
      setSelected(null);
      setResolutionNotes("");
      queryClient.invalidateQueries({ queryKey: ["admin-reports"] });
    },
    onError: (err) => {
      notify({
        title: "Moderation action failed",
        description: err instanceof AdminApiError ? err.message : "Error",
        variant: "error",
      });
    },
  });

  const columns: DataColumn<ModerationReport>[] = [
    {
      key: "targetTitle",
      header: "Reported Target",
      render: (r) => (
        <div>
          <p className="font-semibold text-[#202820]">{r.targetTitle}</p>
          <p className="text-xs text-[#737B75]">
            {r.targetType} · ID: {r.targetId}
          </p>
        </div>
      ),
      exportValue: (r) => `${r.targetTitle} (${r.targetType})`,
    },
    {
      key: "reason",
      header: "Reason",
      render: (r) => <span className="text-xs">{r.reason}</span>,
      exportValue: (r) => r.reason,
    },
    {
      key: "reporterName",
      header: "Reporter",
      render: (r) => <span className="text-xs">{r.reporterName}</span>,
      exportValue: (r) => r.reporterName,
    },
    {
      key: "status",
      header: "Status",
      render: (r) => <Badge tone={statusTone(r.status)}>{r.status}</Badge>,
      exportValue: (r) => r.status,
    },
    {
      key: "createdAt",
      header: "Submitted",
      render: (r) => <span className="text-xs">{formatDateTime(r.createdAt)}</span>,
      exportValue: (r) => r.createdAt,
    },
    {
      key: "actions",
      header: "Moderation",
      render: (r) => (
        <Button
          size="sm"
          variant="outline"
          onClick={() => {
            setSelected(r);
            setActionType("investigating");
            setResolutionNotes(r.internalNotes ?? "");
          }}
        >
          <ShieldAlert className="h-3.5 w-3.5" />
          Review
        </Button>
      ),
    },
  ];

  const apiErr = query.error as AdminApiError | null;

  return (
    <div className="space-y-4">
      <div>
        <h2 className="text-lg font-semibold text-[#202820]">
          Reports &amp; Trust Moderation
        </h2>
        <p className="text-xs text-[#737B75]">
          Investigate fake listings, fraudulent sellers, and inappropriate imagery with full moderation logs.
        </p>
      </div>

      <FilterTabs
        value={statusTab}
        onChange={(v) => {
          setPage(1);
          setStatusTab(v);
        }}
        tabs={[
          { value: "open", label: "Open" },
          { value: "investigating", label: "Investigating" },
          { value: "resolved", label: "Resolved" },
          { value: "dismissed", label: "Dismissed" },
          { value: "all", label: "All" },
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
        onSearchChange={setSearch}
        searchPlaceholder="Search reports..."
        loading={query.isLoading}
        error={
          apiErr
            ? { message: apiErr.message, endpointMissing: apiErr.endpointMissing }
            : null
        }
        onRetry={() => query.refetch()}
        exportFilename="shiromeda-moderation-reports.csv"
      />

      <Dialog open={Boolean(selected)} onOpenChange={(o) => !o && setSelected(null)}>
        <DialogContent
          title="Moderation Review"
          description="Every enforcement decision is recorded in the admin audit trail."
        >
          {selected ? (
            <div className="space-y-4">
              <div className="rounded-xl border border-[#E9ECE9] bg-[#F8F9F7] p-3 text-xs space-y-1">
                <p><strong>Target:</strong> {selected.targetTitle} ({selected.targetType})</p>
                <p><strong>Reason:</strong> {selected.reason}</p>
                {selected.details ? <p><strong>Details:</strong> {selected.details}</p> : null}
              </div>
              <div>
                <label className="mb-1 block text-xs font-semibold">Enforcement Action</label>
                <Select
                  value={actionType}
                  onChange={(e) => setActionType(e.target.value)}
                >
                  <option value="investigating">Mark Investigating</option>
                  <option value="suspend_product">Suspend Reported Product &amp; Close</option>
                  <option value="suspend_user">Suspend Seller Account &amp; Close</option>
                  <option value="resolved">Resolve Without Suspension</option>
                  <option value="dismissed">Dismiss Report</option>
                </Select>
              </div>
              <div>
                <label className="mb-1 block text-xs font-semibold">
                  Investigation Notes
                </label>
                <Textarea
                  value={resolutionNotes}
                  onChange={(e) => setResolutionNotes(e.target.value)}
                  placeholder="Document evidence and enforcement summary..."
                />
              </div>
              <div className="flex justify-end gap-2">
                <Button variant="secondary" onClick={() => setSelected(null)}>
                  Cancel
                </Button>
                <Button
                  loading={resolveMutation.isPending}
                  onClick={() => resolveMutation.mutate()}
                >
                  Apply Decision
                </Button>
              </div>
            </div>
          ) : null}
        </DialogContent>
      </Dialog>
    </div>
  );
}

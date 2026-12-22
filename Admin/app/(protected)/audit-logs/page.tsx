"use client";

import * as React from "react";
import { useQuery } from "@tanstack/react-query";
import { Eye } from "lucide-react";
import { adminApiFetch, AdminApiError } from "@/lib/api/client";
import { formatDateTime } from "@/lib/utilities/format";
import { DataTable, type DataColumn } from "@/components/tables/data-table";
import { Button } from "@/components/ui/button";
import { Badge } from "@/components/ui/badge";
import { Select } from "@/components/ui/select";
import { Dialog, DialogContent } from "@/components/ui/dialog";
import type { AuditLogItem, PaginatedResponse } from "@/types/admin";

export default function AuditLogsPage() {
  const [page, setPage] = React.useState(1);
  const [search, setSearch] = React.useState("");
  const [actionFilter, setActionFilter] = React.useState("");
  const [inspectLog, setInspectLog] = React.useState<AuditLogItem | null>(null);

  const query = useQuery({
    queryKey: ["admin-audit-logs", page, search, actionFilter],
    queryFn: () =>
      adminApiFetch<PaginatedResponse<AuditLogItem>>("/api/admin/audit-logs", {
        params: { page, limit: 30, search, action: actionFilter },
      }),
  });

  const columns: DataColumn<AuditLogItem>[] = [
    {
      key: "adminName",
      header: "Administrator",
      render: (l) => (
        <div>
          <p className="font-semibold text-[#202820]">{l.adminName}</p>
          <p className="text-xs text-[#737B75]">{l.adminRole}</p>
        </div>
      ),
      exportValue: (l) => `${l.adminName} (${l.adminRole})`,
    },
    {
      key: "action",
      header: "Action",
      render: (l) => <Badge tone="gold">{l.action}</Badge>,
      exportValue: (l) => l.action,
    },
    {
      key: "target",
      header: "Target Record",
      render: (l) => (
        <span className="font-mono text-xs">
          {l.targetType}:{l.targetId}
        </span>
      ),
      exportValue: (l) => `${l.targetType}:${l.targetId}`,
    },
    {
      key: "reason",
      header: "Reason",
      render: (l) => (
        <span className="text-xs text-[#737B75]">{l.reason ?? "—"}</span>
      ),
      exportValue: (l) => l.reason ?? "",
    },
    {
      key: "ipAddress",
      header: "IP Address",
      render: (l) => (
        <span className="font-mono text-xs text-[#737B75]">
          {l.ipAddress ?? "—"}
        </span>
      ),
      exportValue: (l) => l.ipAddress ?? "",
    },
    {
      key: "timestamp",
      header: "Timestamp",
      render: (l) => <span className="text-xs">{formatDateTime(l.timestamp)}</span>,
      exportValue: (l) => l.timestamp,
    },
    {
      key: "inspect",
      header: "Diff",
      render: (l) => (
        <Button size="sm" variant="secondary" onClick={() => setInspectLog(l)}>
          <Eye className="h-3.5 w-3.5" />
        </Button>
      ),
    },
  ];

  const apiErr = query.error as AdminApiError | null;

  return (
    <div className="space-y-4">
      <div>
        <h2 className="text-lg font-semibold text-[#202820]">
          Immutable Administrative Audit Trail
        </h2>
        <p className="text-xs text-[#737B75]">
          Tamper-protected log of product approvals, deletions, suspensions, wallet adjustments, and role changes.
        </p>
      </div>

      <DataTable
        columns={columns}
        rows={query.data?.items ?? []}
        total={query.data?.total ?? 0}
        page={page}
        limit={30}
        onPageChange={setPage}
        search={search}
        onSearchChange={(v) => {
          setPage(1);
          setSearch(v);
        }}
        searchPlaceholder="Search by admin, target ID, or reason..."
        loading={query.isLoading}
        error={
          apiErr
            ? { message: apiErr.message, endpointMissing: apiErr.endpointMissing }
            : null
        }
        onRetry={() => query.refetch()}
        exportFilename="shiromeda-audit-logs.csv"
        toolbarExtra={
          <Select
            value={actionFilter}
            onChange={(e) => {
              setPage(1);
              setActionFilter(e.target.value);
            }}
            className="w-48"
          >
            <option value="">All Actions</option>
            <option value="product.approve">Product Approve</option>
            <option value="product.reject">Product Reject</option>
            <option value="product.delete">Product Delete</option>
            <option value="user.suspend">User Suspend</option>
            <option value="wallet.adjust">Wallet Adjust</option>
            <option value="order.update">Order Update</option>
            <option value="admin.role_update">Role Update</option>
            <option value="settings.update">Settings Change</option>
          </Select>
        }
      />

      <Dialog
        open={Boolean(inspectLog)}
        onOpenChange={(o) => !o && setInspectLog(null)}
      >
        <DialogContent
          className="max-w-2xl"
          title="Audit Change Snapshot"
          description={
            inspectLog
              ? `${inspectLog.action} by ${inspectLog.adminName} at ${formatDateTime(inspectLog.timestamp)}`
              : undefined
          }
        >
          {inspectLog ? (
            <div className="grid grid-cols-1 gap-3 text-xs sm:grid-cols-2">
              <div>
                <p className="mb-1 font-semibold text-[#737B75]">Previous Value</p>
                <pre className="max-h-64 overflow-auto rounded-xl border border-[#E5E9E5] bg-[#F8F9F7] p-3">
                  {inspectLog.previousValue
                    ? JSON.stringify(inspectLog.previousValue, null, 2)
                    : "None"}
                </pre>
              </div>
              <div>
                <p className="mb-1 font-semibold text-[#0E4B30]">New Value</p>
                <pre className="max-h-64 overflow-auto rounded-xl border border-[#E5E9E5] bg-white p-3">
                  {inspectLog.newValue
                    ? JSON.stringify(inspectLog.newValue, null, 2)
                    : "None"}
                </pre>
              </div>
            </div>
          ) : null}
        </DialogContent>
      </Dialog>
    </div>
  );
}

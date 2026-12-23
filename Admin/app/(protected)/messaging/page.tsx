"use client";

import * as React from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { ShieldAlert, Lock } from "lucide-react";
import { adminApiFetch, AdminApiError } from "@/lib/api/client";
import { formatDateTime } from "@/lib/utilities/format";
import { Card, CardContent } from "@/components/ui/card";
import { DataTable, type DataColumn } from "@/components/tables/data-table";
import { FilterTabs } from "@/components/ui/tabs";
import { Button } from "@/components/ui/button";
import { Select } from "@/components/ui/select";
import { Textarea } from "@/components/ui/input";
import { Badge, statusTone } from "@/components/ui/badge";
import { Dialog, DialogContent } from "@/components/ui/dialog";
import { ErrorState } from "@/components/ui/state-view";
import { useToast } from "@/components/ui/toast";
import type { PaginatedResponse } from "@/types/admin";

interface MessagingOverview {
  totalConversations: number;
  totalMessages: number;
  messagesLast24h: number;
  openReports: number;
}

interface MessageReportItem {
  id: string;
  conversationId: string;
  messageId?: string | null;
  reportedUserId: string;
  reportedUserName: string;
  reporterName: string;
  reason: string;
  details?: string | null;
  status: string;
  resolutionNotes?: string | null;
  createdAt: string;
}

interface InspectedReport {
  id: string;
  reason: string;
  details?: string | null;
  reportedMessageText?: string | null;
  reportedMessageAt?: string | null;
  messageDeleted?: boolean;
  productTitle?: string | null;
}

export default function MessagingModerationPage() {
  const { notify } = useToast();
  const queryClient = useQueryClient();

  const [page, setPage] = React.useState(1);
  const [convPage, setConvPage] = React.useState(1);
  const [convSearch, setConvSearch] = React.useState("");
  const [search, setSearch] = React.useState("");
  const [statusTab, setStatusTab] = React.useState("open");
  const [activeReport, setActiveReport] = React.useState<MessageReportItem | null>(
    null
  );
  const [inspected, setInspected] = React.useState<InspectedReport | null>(null);
  const [action, setAction] = React.useState("investigating");
  const [notes, setNotes] = React.useState("");

  const overviewQuery = useQuery({
    queryKey: ["admin-messaging-overview"],
    queryFn: () =>
      adminApiFetch<MessagingOverview>("/api/admin/messaging/overview"),
  });

  const reportsQuery = useQuery({
    queryKey: ["admin-messaging-reports", page, search, statusTab],
    queryFn: () =>
      adminApiFetch<PaginatedResponse<MessageReportItem>>(
        "/api/admin/messaging/reports",
        {
          params: {
            page,
            limit: 20,
            search,
            status: statusTab === "all" ? "" : statusTab,
          },
        }
      ),
  });

  const conversationsQuery = useQuery({
    queryKey: ["admin-messaging-conversations", convPage, convSearch],
    queryFn: () =>
      adminApiFetch<
        PaginatedResponse<{
          id: string;
          buyerName: string;
          vendorName: string;
          productTitle?: string | null;
          listingType?: string | null;
          messageCount: number;
          isBlocked: boolean;
          lastMessageAt: string;
        }>
      >("/api/admin/messaging/conversations", {
        params: { page: convPage, limit: 15, search: convSearch || undefined },
      }),
  });

  const inspectMutation = useMutation({
    mutationFn: (report: MessageReportItem) =>
      adminApiFetch<InspectedReport>(
        `/api/admin/messaging/reports/${report.id}/inspect`
      ),
    onSuccess: (data, report) => {
      setActiveReport(report);
      setInspected(data);
      setAction("investigating");
      setNotes(report.resolutionNotes ?? "");
    },
    onError: (err) => {
      notify({
        title: "Unable to open moderation record",
        description: err instanceof AdminApiError ? err.message : "Error",
        variant: "error",
      });
    },
  });

  const applyMutation = useMutation({
    mutationFn: () => {
      if (!activeReport) throw new Error("No report selected");
      return adminApiFetch(`/api/admin/messaging/reports/${activeReport.id}`, {
        method: "PATCH",
        body: JSON.stringify({ action, resolutionNotes: notes }),
      });
    },
    onSuccess: () => {
      notify({
        title: "Messaging moderation action audited & applied",
        variant: "success",
      });
      setActiveReport(null);
      setInspected(null);
      queryClient.invalidateQueries({ queryKey: ["admin-messaging-overview"] });
      queryClient.invalidateQueries({ queryKey: ["admin-messaging-reports"] });
    },
    onError: (err) => {
      notify({
        title: "Action failed",
        description: err instanceof AdminApiError ? err.message : "Error",
        variant: "error",
      });
    },
  });

  const columns: DataColumn<MessageReportItem>[] = [
    {
      key: "reportedUserName",
      header: "Reported Account",
      render: (r) => (
        <div>
          <p className="font-semibold text-[#202820]">{r.reportedUserName}</p>
          <p className="text-xs text-[#737B75]">Reported by {r.reporterName}</p>
        </div>
      ),
      exportValue: (r) => `${r.reportedUserName} (by ${r.reporterName})`,
    },
    {
      key: "reason",
      header: "Reason",
      render: (r) => <span className="text-xs">{r.reason}</span>,
      exportValue: (r) => r.reason,
    },
    {
      key: "status",
      header: "Status",
      render: (r) => <Badge tone={statusTone(r.status)}>{r.status}</Badge>,
      exportValue: (r) => r.status,
    },
    {
      key: "createdAt",
      header: "Reported At",
      render: (r) => <span className="text-xs">{formatDateTime(r.createdAt)}</span>,
      exportValue: (r) => r.createdAt,
    },
    {
      key: "actions",
      header: "Review",
      render: (r) => (
        <Button
          size="sm"
          variant="outline"
          loading={inspectMutation.isPending}
          onClick={() => inspectMutation.mutate(r)}
        >
          <ShieldAlert className="h-3.5 w-3.5" />
          Inspect Case
        </Button>
      ),
    },
  ];

  const ovErr = overviewQuery.error as AdminApiError | null;
  const repErr = reportsQuery.error as AdminApiError | null;

  return (
    <div className="space-y-5">
      <div className="flex flex-col gap-2">
        <h2 className="text-lg font-semibold text-[#202820]">
          Messaging Activity &amp; Moderation
        </h2>
        <div className="flex items-center gap-2 rounded-xl border border-[#0E4B30]/20 bg-[#0E4B30]/5 px-3.5 py-2 text-xs text-[#0E4B30]">
          <Lock className="h-4 w-4 shrink-0" />
          <span>
            Privacy protection: Administrators only view reported message content for authorized moderation cases. Every view and action is logged in Audit Logs.
          </span>
        </div>
      </div>

      {ovErr ? (
        <ErrorState
          message={ovErr.message}
          endpointMissing={ovErr.endpointMissing}
          onRetry={() => overviewQuery.refetch()}
        />
      ) : overviewQuery.data ? (
        <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 lg:grid-cols-4">
          <Card>
            <CardContent className="p-4">
              <p className="text-xs text-[#737B75]">Total Conversations</p>
              <p className="mt-1 text-2xl font-bold text-[#0E4B30]">
                {overviewQuery.data.totalConversations.toLocaleString()}
              </p>
            </CardContent>
          </Card>
          <Card>
            <CardContent className="p-4">
              <p className="text-xs text-[#737B75]">Total Messages</p>
              <p className="mt-1 text-2xl font-bold text-[#202820]">
                {overviewQuery.data.totalMessages.toLocaleString()}
              </p>
            </CardContent>
          </Card>
          <Card>
            <CardContent className="p-4">
              <p className="text-xs text-[#737B75]">Messages (Last 24h)</p>
              <p className="mt-1 text-2xl font-bold text-[#0E4B30]">
                {overviewQuery.data.messagesLast24h.toLocaleString()}
              </p>
            </CardContent>
          </Card>
          <Card>
            <CardContent className="p-4">
              <p className="text-xs text-[#737B75]">Open Abuse Reports</p>
              <p className="mt-1 text-2xl font-bold text-[#D99B26]">
                {overviewQuery.data.openReports.toLocaleString()}
              </p>
            </CardContent>
          </Card>
        </div>
      ) : null}

      <FilterTabs
        value={statusTab}
        onChange={(v) => {
          setPage(1);
          setStatusTab(v);
        }}
        tabs={[
          { value: "open", label: "Open Reports" },
          { value: "investigating", label: "Investigating" },
          { value: "resolved", label: "Resolved" },
          { value: "dismissed", label: "Dismissed" },
          { value: "all", label: "All" },
        ]}
      />

      <DataTable
        columns={columns}
        rows={reportsQuery.data?.items ?? []}
        total={reportsQuery.data?.total ?? 0}
        page={page}
        limit={20}
        onPageChange={setPage}
        search={search}
        onSearchChange={setSearch}
        searchPlaceholder="Search reported user or reason..."
        loading={reportsQuery.isLoading}
        error={
          repErr
            ? { message: repErr.message, endpointMissing: repErr.endpointMissing }
            : null
        }
        onRetry={() => reportsQuery.refetch()}
        exportFilename="shiromeda-message-reports.csv"
      />

      <div className="space-y-3 pt-2">
        <div>
          <h3 className="text-sm font-semibold text-[#202820]">
            Conversation Metadata Directory
          </h3>
          <p className="text-xs text-[#737B75]">
            Inspect participant pairing, product references, and volume without viewing private message text.
          </p>
        </div>
        <DataTable
          columns={[
            {
              key: "participants",
              header: "Participants",
              render: (c) => (
                <div className="text-xs">
                  <span className="font-semibold text-[#202820]">{c.buyerName}</span>
                  <span className="mx-1.5 text-[#737B75]">→</span>
                  <span className="font-semibold text-[#0E4B30]">{c.vendorName}</span>
                </div>
              ),
            },
            {
              key: "product",
              header: "Product",
              render: (c) => (
                <span className="text-xs text-[#202820]">
                  {c.productTitle || "Marketplace Chat"}
                </span>
              ),
            },
            {
              key: "listingType",
              header: "Type",
              render: (c) => (
                <Badge tone={c.listingType === "rent" ? "green" : "gold"}>
                  {c.listingType === "rent" ? "RENT" : "BUY"}
                </Badge>
              ),
            },
            {
              key: "messageCount",
              header: "Messages",
              render: (c) => <span className="text-xs font-medium">{c.messageCount}</span>,
            },
            {
              key: "status",
              header: "Status",
              render: (c) => (
                <Badge tone={c.isBlocked ? "red" : "green"}>
                  {c.isBlocked ? "Blocked" : "Active"}
                </Badge>
              ),
            },
            {
              key: "lastMessageAt",
              header: "Last Activity",
              render: (c) => (
                <span className="text-xs text-[#737B75]">
                  {formatDateTime(c.lastMessageAt)}
                </span>
              ),
            },
          ]}
          rows={conversationsQuery.data?.items ?? []}
          total={conversationsQuery.data?.total ?? 0}
          page={convPage}
          limit={15}
          onPageChange={setConvPage}
          search={convSearch}
          onSearchChange={(v) => {
            setConvSearch(v);
            setConvPage(1);
          }}
          searchPlaceholder="Search buyer, vendor, or product..."
          loading={conversationsQuery.isLoading}
          onRetry={() => conversationsQuery.refetch()}
        />
      </div>

      <Dialog
        open={Boolean(activeReport)}
        onOpenChange={(o) => {
          if (!o) {
            setActiveReport(null);
            setInspected(null);
          }
        }}
      >
        <DialogContent
          title="Audited Message Report Review"
          description="This inspection has been recorded in the immutable audit log."
        >
          {activeReport && inspected ? (
            <div className="space-y-4">
              <div className="space-y-1.5 rounded-xl border border-[#E9ECE9] bg-[#F8F9F7] p-3 text-xs">
                <p>
                  <strong>Reported User:</strong> {activeReport.reportedUserName}
                </p>
                {inspected.productTitle ? (
                  <p>
                    <strong>Product Context:</strong> {inspected.productTitle}
                  </p>
                ) : null}
                <p>
                  <strong>Reason:</strong> {inspected.reason}
                </p>
                {inspected.reportedMessageText ? (
                  <div className="mt-2 rounded-lg border border-[#E5E9E5] bg-white p-2.5">
                    <p className="text-[11px] font-semibold text-[#737B75]">
                      Reported Message Content:
                    </p>
                    <p className="mt-1 text-sm text-[#202820]">
                      {inspected.messageDeleted
                        ? "[Message already removed]"
                        : inspected.reportedMessageText}
                    </p>
                  </div>
                ) : null}
              </div>

              <div>
                <label className="mb-1 block text-xs font-semibold">
                  Moderation Action
                </label>
                <Select value={action} onChange={(e) => setAction(e.target.value)}>
                  <option value="investigating">Mark Investigating</option>
                  <option value="delete_message">
                    Delete Reported Message &amp; Resolve
                  </option>
                  <option value="suspend_user">
                    Suspend Reported Account &amp; Resolve
                  </option>
                  <option value="resolved">Resolve Report</option>
                  <option value="dismissed">Dismiss Report</option>
                </Select>
              </div>

              <div>
                <label className="mb-1 block text-xs font-semibold">
                  Moderation Notes (Audited)
                </label>
                <Textarea
                  value={notes}
                  onChange={(e) => setNotes(e.target.value)}
                  placeholder="Document decision reason..."
                />
              </div>

              <div className="flex justify-end gap-2">
                <Button
                  variant="secondary"
                  onClick={() => {
                    setActiveReport(null);
                    setInspected(null);
                  }}
                >
                  Close
                </Button>
                <Button
                  loading={applyMutation.isPending}
                  onClick={() => applyMutation.mutate()}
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

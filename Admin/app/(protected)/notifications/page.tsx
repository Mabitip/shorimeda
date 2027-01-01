"use client";

import * as React from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { useForm } from "react-hook-form";
import { zodResolver } from "@hookform/resolvers/zod";
import {
  BellRing,
  CheckCircle2,
  Clock,
  Eye,
  Pencil,
  Play,
  RefreshCw,
  Send,
  Smartphone,
  Trash2,
  XCircle,
} from "lucide-react";
import { adminApiFetch, AdminApiError } from "@/lib/api/client";
import {
  notificationSendSchema,
  type NotificationSendInput,
} from "@/lib/validation/schemas";
import { formatDateTime } from "@/lib/utilities/format";
import {
  Card,
  CardContent,
  CardDescription,
  CardHeader,
  CardTitle,
} from "@/components/ui/card";
import { DataTable, type DataColumn } from "@/components/tables/data-table";
import { Button } from "@/components/ui/button";
import { Input, Textarea } from "@/components/ui/input";
import { Select } from "@/components/ui/select";
import { Badge, statusTone } from "@/components/ui/badge";
import { Dialog, DialogContent } from "@/components/ui/dialog";
import { ConfirmDialog } from "@/components/dialogs/confirm-dialog";
import { useToast } from "@/components/ui/toast";
import type {
  AdminNotificationCampaign,
  AdminNotificationOverview,
  PaginatedResponse,
} from "@/types/admin";

const BROADCAST_AUDIENCES = new Set([
  "all_users",
  "buyers",
  "renters",
  "vendors",
  "rental_vendors",
  "sale_vendors",
]);

export default function NotificationsPage() {
  const { notify } = useToast();
  const queryClient = useQueryClient();

  const [page, setPage] = React.useState(1);
  const [recordsPage, setRecordsPage] = React.useState(1);
  const [recordsSearch, setRecordsSearch] = React.useState("");
  const [recordsCategory, setRecordsCategory] = React.useState("all");
  const [confirmBroadcast, setConfirmBroadcast] =
    React.useState<NotificationSendInput | null>(null);
  const [previewOpen, setPreviewOpen] = React.useState(false);
  const [editingCampaign, setEditingCampaign] =
    React.useState<AdminNotificationCampaign | null>(null);
  const [editTitle, setEditTitle] = React.useState("");
  const [editMessage, setEditMessage] = React.useState("");
  const [editDeepLink, setEditDeepLink] = React.useState("");
  const [editScheduledAt, setEditScheduledAt] = React.useState("");
  const [editRecurrence, setEditRecurrence] = React.useState<"none" | "daily" | "weekly" | "monthly">("none");
  const [inAppChannel, setInAppChannel] = React.useState(true);
  const [pushChannel, setPushChannel] = React.useState(true);

  const overviewQuery = useQuery({
    queryKey: ["admin-notifications-overview"],
    queryFn: () =>
      adminApiFetch<AdminNotificationOverview>("/api/admin/notifications/overview"),
  });

  const historyQuery = useQuery({
    queryKey: ["admin-notifications", page],
    queryFn: () =>
      adminApiFetch<PaginatedResponse<AdminNotificationCampaign>>(
        "/api/admin/notifications",
        { params: { page, limit: 20 } }
      ),
  });

  const recordsQuery = useQuery({
    queryKey: ["admin-notification-records", recordsPage, recordsSearch, recordsCategory],
    queryFn: () =>
      adminApiFetch<
        PaginatedResponse<{
          id: string;
          userId: string;
          userName: string;
          userEmail: string;
          type: string;
          category: string;
          priority: string;
          title: string;
          body: string;
          isRead: boolean;
          pushDeliveryStatus: string;
          createdAt: string;
        }>
      >("/api/admin/notifications/records", {
        params: {
          page: recordsPage,
          limit: 15,
          search: recordsSearch || undefined,
          category: recordsCategory !== "all" ? recordsCategory : undefined,
        },
      }),
  });

  const form = useForm<NotificationSendInput>({
    resolver: zodResolver(notificationSendSchema),
    defaultValues: {
      title: "",
      message: "",
      audience: "single_user",
      targetUserIdsRaw: "",
      locationFilter: "",
      accountStatusFilter: "active",
      deepLink: "/notifications",
      imageUrl: "",
      priority: "normal",
      type: "announcement",
      scheduledAt: "",
      expiresAt: "",
      recurrenceRule: "none",
    },
  });

  const sendMutation = useMutation({
    mutationFn: (vals: NotificationSendInput) =>
      adminApiFetch("/api/admin/notifications", {
        method: "POST",
        body: JSON.stringify({
          ...vals,
          channels: [
            ...(inAppChannel ? ["in_app"] : []),
            ...(pushChannel ? ["push"] : []),
          ],
          targetUserIds: vals.targetUserIdsRaw
            ? vals.targetUserIdsRaw
                .split(",")
                .map((s: string) => s.trim())
                .filter(Boolean)
            : [],
        }),
      }),
    onSuccess: () => {
      notify({ title: "Notification campaign saved & dispatched", variant: "success" });
      setConfirmBroadcast(null);
      form.reset();
      queryClient.invalidateQueries({ queryKey: ["admin-notifications"] });
      queryClient.invalidateQueries({ queryKey: ["admin-notifications-overview"] });
    },
    onError: (err) => {
      notify({
        title: "Dispatch failed",
        description: err instanceof AdminApiError ? err.message : "Error",
        variant: "error",
      });
    },
  });

  const campaignActionMutation = useMutation({
    mutationFn: async (params: {
      id: string;
      kind: "cancel" | "send_now" | "retry" | "delete";
    }) => {
      if (params.kind === "delete") {
        return adminApiFetch(`/api/admin/notifications/${params.id}`, {
          method: "DELETE",
        });
      }
      if (params.kind === "retry") {
        return adminApiFetch(`/api/admin/notifications/${params.id}/retry`, {
          method: "POST",
        });
      }
      return adminApiFetch(`/api/admin/notifications/${params.id}`, {
        method: "PATCH",
        body: JSON.stringify({ action: params.kind }),
      });
    },
    onSuccess: () => {
      notify({ title: "Campaign updated", variant: "success" });
      queryClient.invalidateQueries({ queryKey: ["admin-notifications"] });
      queryClient.invalidateQueries({ queryKey: ["admin-notifications-overview"] });
    },
    onError: (err) => {
      notify({
        title: "Campaign action failed",
        description: err instanceof AdminApiError ? err.message : "Error",
        variant: "error",
      });
    },
  });

  const editCampaignMutation = useMutation({
    mutationFn: (payload: {
      id: string;
      title: string;
      message: string;
      deepLink: string;
      scheduledAt: string;
      recurrenceRule: string;
    }) =>
      adminApiFetch(`/api/admin/notifications/${payload.id}`, {
        method: "PATCH",
        body: JSON.stringify({
          title: payload.title,
          message: payload.message,
          deepLink: payload.deepLink,
          scheduledAt: payload.scheduledAt || null,
          recurrenceRule: payload.recurrenceRule,
        }),
      }),
    onSuccess: () => {
      notify({ title: "Scheduled campaign updated", variant: "success" });
      setEditingCampaign(null);
      queryClient.invalidateQueries({ queryKey: ["admin-notifications"] });
    },
    onError: (err) => {
      notify({
        title: "Update failed",
        description: err instanceof AdminApiError ? err.message : "Error",
        variant: "error",
      });
    },
  });

  const processScheduledMutation = useMutation({
    mutationFn: () =>
      adminApiFetch<{ processedCount: number }>(
        "/api/admin/notifications/process-scheduled",
        { method: "POST" }
      ),
    onSuccess: (res) => {
      notify({
        title: `Processed ${res.processedCount} due scheduled campaign(s)`,
        variant: "success",
      });
      queryClient.invalidateQueries({ queryKey: ["admin-notifications"] });
      queryClient.invalidateQueries({ queryKey: ["admin-notifications-overview"] });
    },
  });

  const onFormSubmit = (vals: NotificationSendInput) => {
    if (BROADCAST_AUDIENCES.has(vals.audience)) {
      setConfirmBroadcast(vals);
      return;
    }
    sendMutation.mutate(vals);
  };

  const columns: DataColumn<AdminNotificationCampaign>[] = [
    {
      key: "title",
      header: "Campaign",
      render: (n) => (
        <div>
          <p className="font-semibold text-[#202820]">{n.title}</p>
          <p className="line-clamp-1 text-xs text-[#737B75]">{n.message}</p>
          {n.deepLink ? (
            <p className="font-mono text-[10.5px] text-[#0E4B30]">{n.deepLink}</p>
          ) : null}
        </div>
      ),
      exportValue: (n) => n.title,
    },
    {
      key: "audience",
      header: "Audience",
      render: (n) => (
        <Badge tone="neutral">{n.audience.replace(/_/g, " ")}</Badge>
      ),
      exportValue: (n) => n.audience,
    },
    {
      key: "type",
      header: "Category",
      render: (n) => <Badge tone="gold">{n.type}</Badge>,
      exportValue: (n) => n.type,
    },
    {
      key: "stats",
      header: "Delivered / Opened",
      render: (n) => (
        <span className="text-xs font-medium text-[#202820]">
          {n.sentCount ?? 0} sent · {n.openedCount ?? 0} opened · {n.failedCount ?? 0} failed
        </span>
      ),
      exportValue: (n) => `${n.sentCount ?? 0}/${n.openedCount ?? 0}/${n.failedCount ?? 0}`,
    },
    {
      key: "deliveryStatus",
      header: "Status",
      render: (n) => (
        <div className="flex flex-wrap items-center gap-1">
          <Badge tone={statusTone(n.deliveryStatus)}>{n.deliveryStatus}</Badge>
          {n.recurrenceRule && n.recurrenceRule !== "none" ? (
            <Badge tone="neutral">{n.recurrenceRule}</Badge>
          ) : null}
        </div>
      ),
      exportValue: (n) => n.deliveryStatus,
    },
    {
      key: "createdAt",
      header: "Schedule / Created",
      render: (n) => (
        <span className="text-xs">
          {formatDateTime(n.scheduledAt || n.createdAt)}
        </span>
      ),
      exportValue: (n) => n.scheduledAt || n.createdAt,
    },
    {
      key: "actions",
      header: "Actions",
      render: (n) => (
        <div className="flex items-center gap-1">
          {n.deliveryStatus === "scheduled" || n.deliveryStatus === "queued" ? (
            <>
              <Button
                size="sm"
                variant="outline"
                title="Edit Scheduled Campaign"
                onClick={() => {
                  setEditingCampaign(n);
                  setEditTitle(n.title);
                  setEditMessage(n.message);
                  setEditDeepLink(n.deepLink || "");
                  setEditScheduledAt(
                    n.scheduledAt ? new Date(n.scheduledAt).toISOString().slice(0, 16) : ""
                  );
                  setEditRecurrence(n.recurrenceRule || "none");
                }}
              >
                <Pencil className="h-3.5 w-3.5" />
              </Button>
              <Button
                size="sm"
                variant="outline"
                title="Send Immediately"
                onClick={() =>
                  campaignActionMutation.mutate({ id: n.id, kind: "send_now" })
                }
              >
                <Play className="h-3.5 w-3.5" />
              </Button>
              <Button
                size="sm"
                variant="secondary"
                title="Cancel Schedule"
                onClick={() =>
                  campaignActionMutation.mutate({ id: n.id, kind: "cancel" })
                }
              >
                <XCircle className="h-3.5 w-3.5 text-[#D99B26]" />
              </Button>
            </>
          ) : null}
          {(n.failedCount ?? 0) > 0 ? (
            <Button
              size="sm"
              variant="outline"
              title="Retry Failed Push Deliveries"
              onClick={() =>
                campaignActionMutation.mutate({ id: n.id, kind: "retry" })
              }
            >
              <RefreshCw className="h-3.5 w-3.5" />
            </Button>
          ) : null}
          <Button
            size="sm"
            variant="secondary"
            title="Delete Campaign"
            onClick={() =>
              campaignActionMutation.mutate({ id: n.id, kind: "delete" })
            }
          >
            <Trash2 className="h-3.5 w-3.5 text-[#D64545]" />
          </Button>
        </div>
      ),
    },
  ];

  const apiErr = historyQuery.error as AdminApiError | null;
  const ov = overviewQuery.data;
  const audienceVal = form.watch("audience");
  const titleVal = form.watch("title");
  const msgVal = form.watch("message");
  const imgVal = form.watch("imageUrl");
  const priorityVal = form.watch("priority");

  return (
    <div className="space-y-5">
      <div className="flex flex-col gap-3 sm:flex-row sm:items-center sm:justify-between">
        <div>
          <h2 className="text-lg font-semibold text-[#202820]">
            Notification &amp; Push Dispatch Center
          </h2>
          <p className="text-xs text-[#737B75]">
            Monitor real delivery health, manage scheduled campaigns, and dispatch segmented alerts.
          </p>
        </div>
        <Button
          variant="outline"
          loading={processScheduledMutation.isPending}
          onClick={() => processScheduledMutation.mutate()}
        >
          <Clock className="h-4 w-4" />
          Process Scheduled Jobs
        </Button>
      </div>

      {/* Real-Time Overview KPIs */}
      <div className="grid grid-cols-2 gap-3 sm:grid-cols-4">
        <Card>
          <CardContent className="p-4">
            <div className="flex items-center justify-between text-xs text-[#737B75]">
              <span>Notifications Sent</span>
              <BellRing className="h-4 w-4 text-[#0E4B30]" />
            </div>
            <p className="mt-1.5 text-xl font-bold text-[#202820]">
              {ov?.totalNotificationsSent ?? 0}
            </p>
            <p className="text-[11px] text-[#737B75]">
              {ov?.totalOpenedNotifications ?? 0} opened · {ov?.totalUnreadNotifications ?? 0} unread
            </p>
          </CardContent>
        </Card>
        <Card>
          <CardContent className="p-4">
            <div className="flex items-center justify-between text-xs text-[#737B75]">
              <span>Push Delivery Rate</span>
              <CheckCircle2 className="h-4 w-4 text-[#218653]" />
            </div>
            <p className="mt-1.5 text-xl font-bold text-[#0E4B30]">
              {ov?.pushDeliveryRatePercent ?? 100}%
            </p>
            <p className="text-[11px] text-[#737B75]">
              {ov?.successfulDeliveries ?? 0} ok / {ov?.failedDeliveries ?? 0} failed
            </p>
          </CardContent>
        </Card>
        <Card>
          <CardContent className="p-4">
            <div className="flex items-center justify-between text-xs text-[#737B75]">
              <span>Active FCM Devices</span>
              <Smartphone className="h-4 w-4 text-[#D99B26]" />
            </div>
            <p className="mt-1.5 text-xl font-bold text-[#202820]">
              {ov?.activeDevices ?? 0}
            </p>
            <p className="text-[11px] text-[#737B75]">Registered Android/Web</p>
          </CardContent>
        </Card>
        <Card>
          <CardContent className="p-4">
            <div className="flex items-center justify-between text-xs text-[#737B75]">
              <span>Scheduled / Promos</span>
              <Clock className="h-4 w-4 text-[#3478B9]" />
            </div>
            <p className="mt-1.5 text-xl font-bold text-[#202820]">
              {ov?.pendingCampaignsCount ?? ov?.scheduledCampaignsCount ?? 0} pending
            </p>
            <p className="text-[11px] text-[#737B75]">
              {ov?.scheduledCampaignsCount ?? 0} scheduled · {ov?.promotionalCampaignsCount ?? 0} promo
            </p>
          </CardContent>
        </Card>
      </div>

      {/* Quick Templates + Compose / Schedule Campaign */}
      <Card>
        <CardHeader>
          <CardTitle>Compose &amp; Target Notification</CardTitle>
          <CardDescription>
            Bulk campaigns require explicit confirmation and respect user promotional opt-outs.
          </CardDescription>
        </CardHeader>
        <CardContent>
          <div className="mb-4 flex flex-wrap items-center gap-2">
            <span className="text-[11px] font-semibold uppercase tracking-wide text-[#737B75]">
              Templates:
            </span>
            {[
              {
                label: "Festival Collection",
                title: "Timket Cultural Attire Highlights",
                message: "Explore newly curated handwoven Habesha Kemis & Netela arrivals now.",
                type: "promotional" as const,
                priority: "normal" as const,
                deepLink: "/discover",
              },
              {
                label: "Rental Reminder",
                title: "Manage Your Rental Listings",
                message: "Keep your rental availability and pricing updated for upcoming celebrations.",
                type: "order" as const,
                priority: "normal" as const,
                deepLink: "/my-products",
              },
              {
                label: "Security Notice",
                title: "Shiromeda Security Reminder",
                message: "Review your active devices and keep your password up to date.",
                type: "system" as const,
                priority: "high" as const,
                deepLink: "/settings/security",
              },
            ].map((tpl) => (
              <Button
                key={tpl.label}
                type="button"
                size="sm"
                variant="outline"
                onClick={() => {
                  form.setValue("title", tpl.title);
                  form.setValue("message", tpl.message);
                  form.setValue("type", tpl.type);
                  form.setValue("priority", tpl.priority);
                  form.setValue("deepLink", tpl.deepLink);
                }}
              >
                {tpl.label}
              </Button>
            ))}
          </div>
          <form
            onSubmit={form.handleSubmit(onFormSubmit)}
            className="grid grid-cols-1 gap-4 sm:grid-cols-3"
          >
            <div className="sm:col-span-2">
              <label className="mb-1 block text-xs font-semibold">Title *</label>
              <Input
                placeholder="Timket Habesha Kemis Collection"
                {...form.register("title")}
              />
            </div>

            <div>
              <label className="mb-1 block text-xs font-semibold">Priority</label>
              <Select {...form.register("priority")}>
                <option value="normal">Normal</option>
                <option value="high">High</option>
                <option value="urgent">Urgent (System / Security)</option>
                <option value="low">Low</option>
              </Select>
            </div>

            <div>
              <label className="mb-1 block text-xs font-semibold">Target Audience</label>
              <Select {...form.register("audience")}>
                <option value="single_user">Individual User</option>
                <option value="selected_users">Selected User IDs</option>
                <option value="all_users">All Registered Users</option>
                <option value="buyers">Buyers Only</option>
                <option value="renters">Renters &amp; Rental Inquiries</option>
                <option value="vendors">All Vendors / Sellers</option>
                <option value="rental_vendors">Rental Listing Vendors</option>
                <option value="sale_vendors">Sale Listing Vendors</option>
              </Select>
            </div>

            <div>
              <label className="mb-1 block text-xs font-semibold">Notification Type</label>
              <Select {...form.register("type")}>
                <option value="announcement">Marketplace Announcement</option>
                <option value="promotional">Promotional / Offer</option>
                <option value="product">Product Update</option>
                <option value="wallet">Wallet Notice</option>
                <option value="order">Order / Rental Notice</option>
                <option value="system">System Alert</option>
              </Select>
            </div>

            <div>
              <label className="mb-1 block text-xs font-semibold">
                Deep Link Destination
              </label>
              <Input placeholder="/discover, /wallet, /my-products" {...form.register("deepLink")} />
            </div>

            {audienceVal === "single_user" || audienceVal === "selected_users" ? (
              <div className="sm:col-span-3">
                <label className="mb-1 block text-xs font-semibold">
                  Target User ID(s) (comma-separated)
                </label>
                <Input placeholder="usr_1, usr_2" {...form.register("targetUserIdsRaw")} />
              </div>
            ) : (
              <>
                <div>
                  <label className="mb-1 block text-xs font-semibold">
                    Location Filter (Optional)
                  </label>
                  <Input
                    placeholder="e.g. Addis Ababa, Hawassa"
                    {...form.register("locationFilter")}
                  />
                </div>
                <div>
                  <label className="mb-1 block text-xs font-semibold">
                    Account Status Filter
                  </label>
                  <Select {...form.register("accountStatusFilter")}>
                    <option value="active">Active Accounts Only</option>
                    <option value="suspended">Suspended Accounts</option>
                  </Select>
                </div>
                <div>
                  <label className="mb-1 block text-xs font-semibold">
                    Image URL (Optional)
                  </label>
                  <Input placeholder="https://..." {...form.register("imageUrl")} />
                </div>
              </>
            )}

            <div>
              <label className="mb-1 block text-xs font-semibold">
                Schedule Delivery (Optional)
              </label>
              <Input type="datetime-local" {...form.register("scheduledAt")} />
            </div>

            <div>
              <label className="mb-1 block text-xs font-semibold">
                Expiration Time (Optional)
              </label>
              <Input type="datetime-local" {...form.register("expiresAt")} />
            </div>

            <div>
              <label className="mb-1 block text-xs font-semibold">
                Recurrence Schedule
              </label>
              <Select {...form.register("recurrenceRule")}>
                <option value="none">One-Time Delivery</option>
                <option value="daily">Recurring Daily</option>
                <option value="weekly">Recurring Weekly</option>
                <option value="monthly">Recurring Monthly</option>
              </Select>
            </div>

            <div className="flex items-end gap-4 pb-2 text-xs">
              <label className="flex items-center gap-1.5 font-medium">
                <input
                  type="checkbox"
                  checked={inAppChannel}
                  onChange={(e) => setInAppChannel(e.target.checked)}
                />
                In-App
              </label>
              <label className="flex items-center gap-1.5 font-medium">
                <input
                  type="checkbox"
                  checked={pushChannel}
                  onChange={(e) => setPushChannel(e.target.checked)}
                />
                FCM Push
              </label>
            </div>

            <div className="sm:col-span-3">
              <label className="mb-1 block text-xs font-semibold">Message Body *</label>
              <Textarea
                placeholder="Write a clear, concise notification message..."
                {...form.register("message")}
              />
            </div>

            <div className="sm:col-span-3 flex justify-end gap-2">
              <Button
                type="button"
                variant="outline"
                onClick={() => setPreviewOpen(true)}
              >
                <Eye className="h-4 w-4" />
                Preview
              </Button>
              <Button type="submit" loading={sendMutation.isPending}>
                <Send className="h-4 w-4" />
                {form.watch("scheduledAt")
                  ? "Schedule Notification"
                  : "Send Immediately"}
              </Button>
            </div>
          </form>
        </CardContent>
      </Card>

      <DataTable
        columns={columns}
        rows={historyQuery.data?.items ?? []}
        total={historyQuery.data?.total ?? 0}
        page={page}
        limit={20}
        onPageChange={setPage}
        loading={historyQuery.isLoading}
        error={
          apiErr
            ? { message: apiErr.message, endpointMissing: apiErr.endpointMissing }
            : null
        }
        onRetry={() => historyQuery.refetch()}
        exportFilename="shiromeda-notifications.csv"
      />

      {/* User Notification Records & Push Delivery Logs */}
      <Card>
        <CardHeader>
          <CardTitle>Notification Delivery Records</CardTitle>
          <CardDescription>
            Audit individual PostgreSQL notification records, read state, and FCM push status.
          </CardDescription>
        </CardHeader>
        <CardContent className="space-y-3">
          <div className="flex flex-wrap gap-2">
            <Input
              className="max-w-xs"
              placeholder="Search user, title, or message..."
              value={recordsSearch}
              onChange={(e) => {
                setRecordsSearch(e.target.value);
                setRecordsPage(1);
              }}
            />
            <Select
              className="w-44"
              value={recordsCategory}
              onChange={(e) => {
                setRecordsCategory(e.target.value);
                setRecordsPage(1);
              }}
            >
              <option value="all">All Categories</option>
              <option value="messages">Messages</option>
              <option value="wallet">Wallet</option>
              <option value="orders">Orders &amp; Rentals</option>
              <option value="products">Products</option>
              <option value="promotions">Promotions</option>
              <option value="system">System &amp; Security</option>
            </Select>
          </div>
          <DataTable
            columns={[
              {
                key: "title",
                header: "Notification",
                render: (r) => (
                  <div className="max-w-xs">
                    <p className="truncate font-semibold text-[#202820]">{r.title}</p>
                    <p className="truncate text-[11px] text-[#737B75]">{r.body}</p>
                  </div>
                ),
              },
              {
                key: "user",
                header: "Recipient",
                render: (r) => (
                  <div>
                    <p className="text-xs font-medium text-[#202820]">{r.userName}</p>
                    <p className="text-[11px] text-[#737B75]">{r.userEmail}</p>
                  </div>
                ),
              },
              {
                key: "category",
                header: "Category",
                render: (r) => <Badge tone="neutral">{r.category}</Badge>,
              },
              {
                key: "pushStatus",
                header: "FCM Push",
                render: (r) => (
                  <Badge tone={statusTone(r.pushDeliveryStatus)}>
                    {r.pushDeliveryStatus.replace(/_/g, " ")}
                  </Badge>
                ),
              },
              {
                key: "readState",
                header: "In-App",
                render: (r) => (
                  <Badge tone={r.isRead ? "green" : "gold"}>
                    {r.isRead ? "Read" : "Unread"}
                  </Badge>
                ),
              },
              {
                key: "createdAt",
                header: "Created",
                render: (r) => (
                  <span className="text-xs text-[#737B75]">
                    {formatDateTime(r.createdAt)}
                  </span>
                ),
              },
            ]}
            rows={recordsQuery.data?.items ?? []}
            total={recordsQuery.data?.total ?? 0}
            page={recordsPage}
            limit={15}
            onPageChange={setRecordsPage}
            loading={recordsQuery.isLoading}
            onRetry={() => recordsQuery.refetch()}
          />
        </CardContent>
      </Card>

      <Dialog open={previewOpen} onOpenChange={setPreviewOpen}>
        <DialogContent
          title="Mobile Push & In-App Preview"
          description="Approximate appearance on Shiromeda Android, Web & Notification Center."
        >
          <div className="rounded-2xl border border-[#E5E9E5] bg-[#F8F9F7] p-4">
            <div className="flex items-start gap-3">
              <div className="flex h-9 w-9 shrink-0 items-center justify-center rounded-xl bg-[#0E4B30] text-white">
                <BellRing className="h-4 w-4" />
              </div>
              <div className="min-w-0 flex-1">
                <div className="flex items-center gap-2">
                  <p className="text-xs font-bold text-[#202820]">
                    {titleVal || "Notification Title"}
                  </p>
                  {priorityVal === "urgent" ? (
                    <Badge tone="red">URGENT</Badge>
                  ) : null}
                </div>
                <p className="mt-1 text-xs text-[#737B75]">
                  {msgVal || "Your notification message preview appears here."}
                </p>
                {imgVal ? (
                  <img
                    src={imgVal}
                    alt="Notification attachment"
                    className="mt-2 max-h-32 w-full rounded-xl object-cover border border-[#E5E9E5]"
                  />
                ) : null}
              </div>
            </div>
          </div>
        </DialogContent>
      </Dialog>

      <Dialog
        open={Boolean(editingCampaign)}
        onOpenChange={(o) => !o && setEditingCampaign(null)}
      >
        <DialogContent
          title="Edit Scheduled Notification"
          description="Update notification content, timing, or recurrence before dispatch."
        >
          <div className="space-y-3">
            <div>
              <label className="mb-1 block text-xs font-semibold">Title</label>
              <Input
                value={editTitle}
                onChange={(e) => setEditTitle(e.target.value)}
              />
            </div>
            <div>
              <label className="mb-1 block text-xs font-semibold">Message</label>
              <Textarea
                value={editMessage}
                onChange={(e) => setEditMessage(e.target.value)}
              />
            </div>
            <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
              <div>
                <label className="mb-1 block text-xs font-semibold">Deep Link</label>
                <Input
                  value={editDeepLink}
                  onChange={(e) => setEditDeepLink(e.target.value)}
                />
              </div>
              <div>
                <label className="mb-1 block text-xs font-semibold">Recurrence</label>
                <Select
                  value={editRecurrence}
                  onChange={(e) =>
                    setEditRecurrence(
                      e.target.value as "none" | "daily" | "weekly" | "monthly"
                    )
                  }
                >
                  <option value="none">One-Time</option>
                  <option value="daily">Daily</option>
                  <option value="weekly">Weekly</option>
                  <option value="monthly">Monthly</option>
                </Select>
              </div>
            </div>
            <div>
              <label className="mb-1 block text-xs font-semibold">
                Scheduled Delivery Time
              </label>
              <Input
                type="datetime-local"
                value={editScheduledAt}
                onChange={(e) => setEditScheduledAt(e.target.value)}
              />
            </div>
            <div className="flex justify-end gap-2 pt-2">
              <Button variant="outline" onClick={() => setEditingCampaign(null)}>
                Cancel
              </Button>
              <Button
                loading={editCampaignMutation.isPending}
                onClick={() => {
                  if (!editingCampaign) return;
                  editCampaignMutation.mutate({
                    id: editingCampaign.id,
                    title: editTitle,
                    message: editMessage,
                    deepLink: editDeepLink,
                    scheduledAt: editScheduledAt,
                    recurrenceRule: editRecurrence,
                  });
                }}
              >
                Save Changes
              </Button>
            </div>
          </div>
        </DialogContent>
      </Dialog>

      <ConfirmDialog
        open={Boolean(confirmBroadcast)}
        onOpenChange={(o) => !o && setConfirmBroadcast(null)}
        title="Confirm Targeted Broadcast"
        description={`You are about to dispatch "${confirmBroadcast?.title}" to "${confirmBroadcast?.audience.replace(/_/g, " ")}". Proceed?`}
        confirmLabel="Confirm & Dispatch"
        loading={sendMutation.isPending}
        onConfirm={() => {
          if (confirmBroadcast) sendMutation.mutate(confirmBroadcast);
        }}
      />
    </div>
  );
}

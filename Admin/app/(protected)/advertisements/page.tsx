"use client";

import * as React from "react";
import Link from "next/link";
import { useRouter, useSearchParams } from "next/navigation";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import {
  Archive,
  BarChart3,
  Clock,
  Edit3,
  Eye,
  Megaphone,
  MousePointerClick,
  PauseCircle,
  PlayCircle,
  Plus,
  RefreshCw,
  Settings,
  Trash2,
} from "lucide-react";
import { adminApiFetch } from "@/lib/api/client";
import { formatDateTime } from "@/lib/utilities/format";
import {
  Card,
  CardContent,
  CardDescription,
  CardHeader,
  CardTitle,
} from "@/components/ui/card";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Select } from "@/components/ui/select";
import { Badge, statusTone } from "@/components/ui/badge";
import { ConfirmDialog } from "@/components/dialogs/confirm-dialog";
import { useToast } from "@/components/ui/toast";
import { AdTemplateRenderer } from "@/components/advertisements/ad-preview";
import type {
  AdAnalyticsData,
  AdvertisementItem,
  PaginatedResponse,
} from "@/types/admin";

const STATUS_TABS = [
  { key: "all", label: "All" },
  { key: "active", label: "Active" },
  { key: "scheduled", label: "Scheduled" },
  { key: "expired", label: "Expired" },
  { key: "draft", label: "Draft" },
  { key: "paused", label: "Paused" },
  { key: "archived", label: "Archived" },
];

function AdvertisementsOverviewContent() {
  const router = useRouter();
  const searchParams = useSearchParams();
  const queryClient = useQueryClient();
  const { notify } = useToast();

  const initialStatus = searchParams.get("status") || "all";
  const [statusFilter, setStatusFilter] = React.useState(initialStatus);
  const [placementFilter, setPlacementFilter] = React.useState("all");
  const [styleFilter, setStyleFilter] = React.useState("all");
  const [search, setSearch] = React.useState("");
  const [deleteTarget, setDeleteTarget] = React.useState<AdvertisementItem | null>(null);
  const [previewTarget, setPreviewTarget] = React.useState<AdvertisementItem | null>(null);

  React.useEffect(() => {
    setStatusFilter(searchParams.get("status") || "all");
  }, [searchParams]);

  const analyticsQuery = useQuery({
    queryKey: ["admin-ad-analytics-summary"],
    queryFn: () => adminApiFetch<AdAnalyticsData>("/api/admin/advertisements/analytics"),
  });

  const adsQuery = useQuery({
    queryKey: ["admin-advertisements", statusFilter, placementFilter, styleFilter, search],
    queryFn: () => {
      const sp = new URLSearchParams({
        status: statusFilter,
        placement: placementFilter,
        displayStyle: styleFilter,
        search,
        limit: "40",
      });
      return adminApiFetch<PaginatedResponse<AdvertisementItem>>(
        `/api/admin/advertisements?${sp.toString()}`
      );
    },
  });

  const actionMutation = useMutation({
    mutationFn: ({ id, action }: { id: string; action: "publish" | "pause" | "archive" }) =>
      adminApiFetch(`/api/admin/advertisements/${id}/${action}`, { method: "PATCH" }),
    onSuccess: () => {
      notify({ title: "Advertisement status updated", variant: "success" });
      queryClient.invalidateQueries({ queryKey: ["admin-advertisements"] });
      queryClient.invalidateQueries({ queryKey: ["admin-ad-analytics-summary"] });
    },
    onError: (err: Error) => notify({ title: err.message, variant: "error" }),
  });

  const syncScheduleMutation = useMutation({
    mutationFn: () =>
      adminApiFetch<{ activated: number; expired: number }>(
        "/api/admin/advertisements/process-scheduled",
        { method: "POST" }
      ),
    onSuccess: (res) => {
      notify({
        title: `Synced schedule: ${res.activated} activated, ${res.expired} expired`,
        variant: "success",
      });
      queryClient.invalidateQueries({ queryKey: ["admin-advertisements"] });
      queryClient.invalidateQueries({ queryKey: ["admin-ad-analytics-summary"] });
    },
    onError: (err: Error) => notify({ title: err.message, variant: "error" }),
  });

  const deleteMutation = useMutation({
    mutationFn: (id: string) =>
      adminApiFetch(`/api/admin/advertisements/${id}`, { method: "DELETE" }),
    onSuccess: () => {
      notify({ title: "Advertisement deleted", variant: "success" });
      setDeleteTarget(null);
      queryClient.invalidateQueries({ queryKey: ["admin-advertisements"] });
      queryClient.invalidateQueries({ queryKey: ["admin-ad-analytics-summary"] });
    },
    onError: (err: Error) => notify({ title: err.message, variant: "error" }),
  });

  const summary = analyticsQuery.data?.summary;
  const items = adsQuery.data?.items ?? [];

  return (
    <div className="space-y-6">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 className="text-2xl font-bold tracking-tight text-[#202820]">
            Advertisement Management
          </h1>
          <p className="text-sm text-[#737B75]">
            Design, schedule, target, and monitor marketplace promotions across Shiromeda.
          </p>
        </div>
        <div className="flex flex-wrap items-center gap-2">
          <Button
            variant="secondary"
            size="sm"
            loading={syncScheduleMutation.isPending}
            onClick={() => syncScheduleMutation.mutate()}
          >
            <RefreshCw className="mr-1.5 h-3.5 w-3.5" />
            Sync Schedules
          </Button>
          <Link href="/advertisements/analytics">
            <Button variant="outline" size="sm">
              <BarChart3 className="mr-1.5 h-3.5 w-3.5" />
              Analytics
            </Button>
          </Link>
          <Link href="/advertisements/settings">
            <Button variant="secondary" size="sm">
              <Settings className="mr-1.5 h-3.5 w-3.5" />
              Settings
            </Button>
          </Link>
          <Link href="/advertisements/create">
            <Button size="sm">
              <Plus className="mr-1.5 h-4 w-4" />
              Create Advertisement
            </Button>
          </Link>
        </div>
      </div>

      {/* KPI Row */}
      <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-5">
        <Card>
          <CardContent className="flex items-center justify-between p-4">
            <div>
              <p className="text-xs font-medium text-[#737B75]">Active Campaigns</p>
              <p className="mt-1 text-2xl font-bold text-[#0E4B30]">
                {summary?.activeAds ?? 0}
              </p>
            </div>
            <div className="rounded-xl bg-[#0E4B30]/10 p-2.5 text-[#0E4B30]">
              <Megaphone className="h-5 w-5" />
            </div>
          </CardContent>
        </Card>
        <Card>
          <CardContent className="flex items-center justify-between p-4">
            <div>
              <p className="text-xs font-medium text-[#737B75]">Scheduled</p>
              <p className="mt-1 text-2xl font-bold text-[#202820]">
                {summary?.scheduledAds ?? 0}
              </p>
            </div>
            <div className="rounded-xl bg-[#D99B26]/15 p-2.5 text-[#D99B26]">
              <Clock className="h-5 w-5" />
            </div>
          </CardContent>
        </Card>
        <Card>
          <CardContent className="flex items-center justify-between p-4">
            <div>
              <p className="text-xs font-medium text-[#737B75]">Total Impressions</p>
              <p className="mt-1 text-2xl font-bold text-[#202820]">
                {(summary?.impressions ?? 0).toLocaleString()}
              </p>
            </div>
            <div className="rounded-xl bg-[#3478B9]/10 p-2.5 text-[#3478B9]">
              <Eye className="h-5 w-5" />
            </div>
          </CardContent>
        </Card>
        <Card>
          <CardContent className="flex items-center justify-between p-4">
            <div>
              <p className="text-xs font-medium text-[#737B75]">Total Clicks</p>
              <p className="mt-1 text-2xl font-bold text-[#202820]">
                {(summary?.clicks ?? 0).toLocaleString()}
              </p>
            </div>
            <div className="rounded-xl bg-[#218653]/10 p-2.5 text-[#218653]">
              <MousePointerClick className="h-5 w-5" />
            </div>
          </CardContent>
        </Card>
        <Card>
          <CardContent className="flex items-center justify-between p-4">
            <div>
              <p className="text-xs font-medium text-[#737B75]">Overall CTR</p>
              <p className="mt-1 text-2xl font-bold text-[#0E4B30]">
                {summary?.ctr ?? 0}%
              </p>
            </div>
            <div className="rounded-xl bg-[#D99B26]/15 p-2.5 text-[#D99B26]">
              <BarChart3 className="h-5 w-5" />
            </div>
          </CardContent>
        </Card>
      </div>

      {/* Filters & Status Tabs */}
      <Card>
        <CardHeader className="pb-3">
          <div className="flex flex-wrap items-center justify-between gap-3">
            <div>
              <CardTitle>Advertisements</CardTitle>
              <CardDescription>
                Manage banners, split cards, and category promotions across placements.
              </CardDescription>
            </div>
            <div className="flex flex-wrap gap-1.5">
              {STATUS_TABS.map((tab) => (
                <button
                  key={tab.key}
                  type="button"
                  onClick={() => {
                    setStatusFilter(tab.key);
                    router.replace(`/advertisements?status=${tab.key}`);
                  }}
                  className={`rounded-xl px-3 py-1.5 text-xs font-semibold transition-colors cursor-pointer ${
                    statusFilter === tab.key
                      ? "bg-[#0E4B30] text-white"
                      : "bg-[#F8F9F7] text-[#737B75] hover:text-[#202820]"
                  }`}
                >
                  {tab.label}
                </button>
              ))}
            </div>
          </div>

          <div className="mt-3 grid gap-3 sm:grid-cols-3">
            <Input
              placeholder="Search title, slogan, or description..."
              value={search}
              onChange={(e) => setSearch(e.target.value)}
            />
            <Select
              value={placementFilter}
              onChange={(e) => setPlacementFilter(e.target.value)}
            >
              <option value="all">All Placements</option>
              <option value="HOME_TOP">Home Top Banner</option>
              <option value="HOME_PROMO">Home Promotional Section</option>
              <option value="BETWEEN_LISTINGS">Between Listings</option>
              <option value="RENT_SECTION">Rent Section</option>
              <option value="BUY_SECTION">Buy Section</option>
              <option value="EXPLORE_SECTION">Explore Section</option>
              <option value="CATEGORY_PAGE">Category Pages</option>
              <option value="DISCOVERY_SECTION">Discovery Section</option>
              <option value="SEARCH_RESULTS">Search Results</option>
            </Select>
            <Select
              value={styleFilter}
              onChange={(e) => setStyleFilter(e.target.value)}
            >
              <option value="all">All Display Styles</option>
              <option value="hero_banner">Style 1 · Hero Banner</option>
              <option value="minimal_banner">Style 2 · Minimal Banner</option>
              <option value="split_card">Style 3 · Split Card</option>
              <option value="compact_card">Style 4 · Compact Card</option>
              <option value="full_campaign_banner">Style 5 · Full Campaign</option>
              <option value="category_promo">Style 6 · Category Promo</option>
              <option value="product_promo">Style 7 · Product Promo</option>
              <option value="floating_card">Style 8 · Floating Card</option>
            </Select>
          </div>
        </CardHeader>

        <CardContent>
          {adsQuery.isLoading ? (
            <div className="py-10 text-center text-sm text-[#737B75]">
              Loading advertisements...
            </div>
          ) : items.length === 0 ? (
            <div className="rounded-2xl border border-dashed border-[#E5E9E5] bg-[#F8F9F7] p-10 text-center">
              <Megaphone className="mx-auto h-8 w-8 text-[#0E4B30]/50" />
              <p className="mt-2 text-sm font-semibold text-[#202820]">
                No advertisements match your current filters
              </p>
              <p className="mt-1 text-xs text-[#737B75]">
                Create a new campaign or switch status filters above.
              </p>
              <Link href="/advertisements/create" className="mt-4 inline-block">
                <Button size="sm">Create Advertisement</Button>
              </Link>
            </div>
          ) : (
            <div className="space-y-3">
              {items.map((ad) => (
                <div
                  key={ad.id}
                  className="flex flex-col gap-4 rounded-2xl border border-[#E5E9E5] bg-white p-4 transition-colors hover:border-[#0E4B30]/35 lg:flex-row lg:items-center lg:justify-between"
                >
                  <div className="flex min-w-0 items-start gap-3.5">
                    <img
                      src={ad.imageUrl}
                      alt={ad.title}
                      className="h-20 w-28 shrink-0 rounded-xl border border-[#E9ECE9] object-cover"
                    />
                    <div className="min-w-0 space-y-1">
                      <div className="flex flex-wrap items-center gap-2">
                        <h3 className="truncate text-sm font-bold text-[#202820]">
                          {ad.title}
                        </h3>
                        <Badge tone={statusTone(ad.status)}>
                          {ad.status.replace(/_/g, " ")}
                        </Badge>
                        <Badge tone="neutral">{ad.placement.replace(/_/g, " ")}</Badge>
                        <Badge tone="gold">{ad.displayStyle.replace(/_/g, " ")}</Badge>
                      </div>
                      <p className="line-clamp-1 text-xs text-[#737B75]">
                        {ad.slogan || ad.description || "No slogan set"}
                      </p>
                      <div className="flex flex-wrap items-center gap-4 pt-1 text-xs text-[#737B75]">
                        <span>
                          Impressions: <strong className="text-[#202820]">{ad.impressions ?? 0}</strong>
                        </span>
                        <span>
                          Clicks: <strong className="text-[#202820]">{ad.clicks ?? 0}</strong>
                        </span>
                        <span>
                          CTR: <strong className="text-[#0E4B30]">{ad.ctr ?? 0}%</strong>
                        </span>
                        <span>Priority: {ad.priority}</span>
                        {ad.endAt ? (
                          <span>Ends: {formatDateTime(ad.endAt)}</span>
                        ) : null}
                      </div>
                    </div>
                  </div>

                  <div className="flex flex-wrap items-center gap-2 shrink-0">
                    <Button
                      variant="secondary"
                      size="sm"
                      onClick={() => setPreviewTarget(ad)}
                    >
                      <Eye className="mr-1 h-3.5 w-3.5" />
                      Preview
                    </Button>
                    <Link href={`/advertisements/create?edit=${ad.id}`}>
                      <Button variant="outline" size="sm">
                        <Edit3 className="mr-1 h-3.5 w-3.5" />
                        Edit
                      </Button>
                    </Link>
                    {ad.status === "active" ? (
                      <Button
                        variant="secondary"
                        size="sm"
                        loading={actionMutation.isPending}
                        onClick={() => actionMutation.mutate({ id: ad.id, action: "pause" })}
                      >
                        <PauseCircle className="mr-1 h-3.5 w-3.5" />
                        Pause
                      </Button>
                    ) : (
                      <Button
                        size="sm"
                        loading={actionMutation.isPending}
                        onClick={() => actionMutation.mutate({ id: ad.id, action: "publish" })}
                      >
                        <PlayCircle className="mr-1 h-3.5 w-3.5" />
                        Activate
                      </Button>
                    )}
                    {ad.status !== "archived" ? (
                      <Button
                        variant="ghost"
                        size="sm"
                        onClick={() => actionMutation.mutate({ id: ad.id, action: "archive" })}
                        title="Archive"
                      >
                        <Archive className="h-4 w-4 text-[#737B75]" />
                      </Button>
                    ) : null}
                    <Button
                      variant="ghost"
                      size="sm"
                      onClick={() => setDeleteTarget(ad)}
                      title="Delete"
                    >
                      <Trash2 className="h-4 w-4 text-[#D64545]" />
                    </Button>
                  </div>
                </div>
              ))}
            </div>
          )}
        </CardContent>
      </Card>

      {previewTarget ? (
        <div
          className="fixed inset-0 z-50 flex items-center justify-center bg-black/50 p-4"
          onClick={() => setPreviewTarget(null)}
        >
          <div
            className="w-full max-w-lg rounded-2xl bg-white p-5 shadow-xl space-y-4"
            onClick={(e) => e.stopPropagation()}
          >
            <div className="flex items-center justify-between">
              <h3 className="text-base font-bold text-[#202820]">
                {previewTarget.title} — Template Preview
              </h3>
              <Button variant="ghost" size="sm" onClick={() => setPreviewTarget(null)}>
                Close
              </Button>
            </div>
            <AdTemplateRenderer
              title={previewTarget.title}
              slogan={previewTarget.slogan}
              description={previewTarget.description}
              imageUrl={previewTarget.imageUrl}
              buttonText={previewTarget.buttonText}
              displayStyle={previewTarget.displayStyle}
              designConfig={previewTarget.designConfig}
            />
          </div>
        </div>
      ) : null}

      <ConfirmDialog
        open={Boolean(deleteTarget)}
        onOpenChange={(open) => {
          if (!open) setDeleteTarget(null);
        }}
        title="Delete Advertisement"
        description={`Are you sure you want to permanently delete "${deleteTarget?.title ?? ""}" and its analytics records?`}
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

export default function AdvertisementsPage() {
  return (
    <React.Suspense
      fallback={
        <div className="py-12 text-center text-sm text-[#737B75]">
          Loading advertisement manager...
        </div>
      }
    >
      <AdvertisementsOverviewContent />
    </React.Suspense>
  );
}

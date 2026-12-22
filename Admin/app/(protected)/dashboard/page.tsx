"use client";

import * as React from "react";
import dynamic from "next/dynamic";
import { useQuery } from "@tanstack/react-query";
import {
  Users,
  UserCheck,
  ShoppingBag,
  CheckCircle2,
  Clock,
  Tag,
  Package,
  Hourglass,
  Wallet,
  ArrowUpCircle,
  Coins,
  RefreshCw,
} from "lucide-react";
import { adminApiFetch, AdminApiError } from "@/lib/api/client";
import { formatDateTime, formatEtb } from "@/lib/utilities/format";
import { Card, CardContent, CardHeader, CardTitle, CardDescription } from "@/components/ui/card";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Skeleton } from "@/components/ui/skeleton";
import { ErrorState } from "@/components/ui/state-view";
import { Badge, statusTone } from "@/components/ui/badge";
import type { DashboardOverview } from "@/types/admin";

const DashboardCharts = dynamic(
  () => import("@/components/charts/dashboard-charts").then((m) => m.DashboardCharts),
  { ssr: false, loading: () => <Skeleton className="h-80 w-full" /> }
);

type DatePreset = "today" | "7d" | "30d" | "90d" | "custom";

export default function DashboardPage() {
  const [preset, setPreset] = React.useState<DatePreset>("30d");
  const [fromDate, setFromDate] = React.useState("");
  const [toDate, setToDate] = React.useState("");

  const query = useQuery({
    queryKey: ["admin-dashboard", preset, fromDate, toDate],
    queryFn: () =>
      adminApiFetch<DashboardOverview>("/api/admin/dashboard", {
        params: {
          range: preset,
          from: preset === "custom" ? fromDate : undefined,
          to: preset === "custom" ? toDate : undefined,
        },
      }),
  });

  const kpiCards = React.useMemo(() => {
    if (!query.data) return [];
    const k = query.data.kpis;
    return [
      { label: "Total Registered Users", value: k.totalUsers.toLocaleString(), icon: Users },
      { label: "Active Users", value: k.activeUsers.toLocaleString(), icon: UserCheck },
      { label: "Total Products", value: k.totalProducts.toLocaleString(), icon: ShoppingBag },
      { label: "Active Products", value: k.activeProducts.toLocaleString(), icon: CheckCircle2 },
      { label: "Total Rental Listings", value: k.totalRentalListings.toLocaleString(), icon: Tag },
      { label: "Total Sale Listings", value: k.totalSaleListings.toLocaleString(), icon: ShoppingBag, gold: true },
      { label: "Pending Rental Approvals", value: k.pendingRentalApprovals.toLocaleString(), icon: Clock },
      { label: "Pending Sale Approvals", value: k.pendingSaleApprovals.toLocaleString(), icon: Clock, gold: true },
      { label: "Pending Products (Total)", value: k.pendingProducts.toLocaleString(), icon: Hourglass },
      { label: "Sold Products", value: k.soldProducts.toLocaleString(), icon: Tag },
      { label: "Total Orders", value: k.totalOrders.toLocaleString(), icon: Package },
      { label: "Pending Orders", value: k.pendingOrders.toLocaleString(), icon: Hourglass, gold: true },
      { label: "Wallet Balance Liability", value: formatEtb(k.totalWalletLiabilityEtb), icon: Wallet },
      { label: "Total Wallet Top-ups", value: formatEtb(k.totalWalletTopUpsEtb), icon: ArrowUpCircle },
      { label: "Total Posting Revenue", value: formatEtb(k.totalPostingRevenueEtb), icon: Coins, gold: true },
    ];
  }, [query.data]);

  const apiError = query.error as AdminApiError | null;

  return (
    <div className="space-y-6">
      <div className="flex flex-col gap-3 rounded-2xl border border-[#E5E9E5] bg-white p-4 lg:flex-row lg:items-center lg:justify-between">
        <div>
          <h2 className="text-lg font-semibold text-[#202820]">
            Marketplace Overview
          </h2>
          <p className="text-xs text-[#737B75]">
            Live database metrics across users, listings, orders, and wallet finances.
          </p>
        </div>

        <div className="flex flex-wrap items-center gap-2">
          {(
            [
              ["today", "Today"],
              ["7d", "Last 7 Days"],
              ["30d", "Last 30 Days"],
              ["90d", "Last 90 Days"],
              ["custom", "Custom"],
            ] as const
          ).map(([id, label]) => (
            <Button
              key={id}
              size="sm"
              variant={preset === id ? "primary" : "secondary"}
              onClick={() => setPreset(id)}
            >
              {label}
            </Button>
          ))}
          {preset === "custom" ? (
            <div className="flex items-center gap-2">
              <Input
                type="date"
                value={fromDate}
                onChange={(e) => setFromDate(e.target.value)}
                className="h-9 w-36 text-xs"
              />
              <Input
                type="date"
                value={toDate}
                onChange={(e) => setToDate(e.target.value)}
                className="h-9 w-36 text-xs"
              />
            </div>
          ) : null}
          <Button
            size="sm"
            variant="outline"
            onClick={() => query.refetch()}
            loading={query.isFetching}
          >
            <RefreshCw className="h-3.5 w-3.5" />
            Refresh
          </Button>
        </div>
      </div>

      {apiError ? (
        <ErrorState
          message={apiError.message}
          endpointMissing={apiError.endpointMissing}
          onRetry={() => query.refetch()}
        />
      ) : query.isLoading ? (
        <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 lg:grid-cols-3 xl:grid-cols-4">
          {Array.from({ length: 8 }).map((_, i) => (
            <Skeleton key={i} className="h-28 w-full" />
          ))}
        </div>
      ) : query.data ? (
        <>
          <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 lg:grid-cols-3 xl:grid-cols-4">
            {kpiCards.map((item) => {
              const Icon = item.icon;
              return (
                <Card key={item.label}>
                  <CardContent className="flex items-start justify-between p-5">
                    <div>
                      <p className="text-xs font-medium text-[#737B75]">
                        {item.label}
                      </p>
                      <p className="mt-2 text-2xl font-bold tracking-tight text-[#202820]">
                        {item.value}
                      </p>
                    </div>
                    <div
                      className={
                        item.gold
                          ? "rounded-xl bg-[#D99B26]/15 p-2.5 text-[#D99B26]"
                          : "rounded-xl bg-[#0E4B30]/10 p-2.5 text-[#0E4B30]"
                      }
                    >
                      <Icon className="h-5 w-5" />
                    </div>
                  </CardContent>
                </Card>
              );
            })}
          </div>

          <DashboardCharts overview={query.data} />

          <Card>
            <CardHeader>
              <CardTitle>Recent Marketplace Activities</CardTitle>
              <CardDescription>
                Latest registrations, listing submissions, approvals, orders, and wallet events
              </CardDescription>
            </CardHeader>
            <CardContent>
              {query.data.recentActivities.length === 0 ? (
                <p className="text-sm text-[#737B75]">
                  No recent events recorded in this date window.
                </p>
              ) : (
                <div className="divide-y divide-[#E9ECE9]">
                  {query.data.recentActivities.map((act) => (
                    <div
                      key={act.id}
                      className="flex flex-col gap-1 py-3 sm:flex-row sm:items-center sm:justify-between"
                    >
                      <div>
                        <p className="text-sm font-medium text-[#202820]">
                          {act.title}
                        </p>
                        <p className="text-xs text-[#737B75]">
                          {act.description}
                        </p>
                      </div>
                      <div className="flex items-center gap-2">
                        <Badge tone={statusTone(act.type)}>{act.type.replace(/_/g, " ")}</Badge>
                        <span className="text-xs text-[#737B75]">
                          {formatDateTime(act.timestamp)}
                        </span>
                      </div>
                    </div>
                  ))}
                </div>
              )}
            </CardContent>
          </Card>
        </>
      ) : null}
    </div>
  );
}

"use client";

import * as React from "react";
import Link from "next/link";
import { useQuery } from "@tanstack/react-query";
import {
  Area,
  AreaChart,
  Bar,
  BarChart,
  CartesianGrid,
  ResponsiveContainer,
  Tooltip,
  XAxis,
  YAxis,
} from "recharts";
import {
  ArrowLeft,
  BarChart3,
  Eye,
  MousePointerClick,
  Percent,
  TrendingUp,
} from "lucide-react";
import { adminApiFetch } from "@/lib/api/client";
import {
  Card,
  CardContent,
  CardDescription,
  CardHeader,
  CardTitle,
} from "@/components/ui/card";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Badge, statusTone } from "@/components/ui/badge";
import type { AdAnalyticsData } from "@/types/admin";

export default function AdvertisementAnalyticsPage() {
  const [dateFrom, setDateFrom] = React.useState("");
  const [dateTo, setDateTo] = React.useState("");

  const query = useQuery({
    queryKey: ["admin-ad-analytics", dateFrom, dateTo],
    queryFn: () => {
      const sp = new URLSearchParams();
      if (dateFrom) sp.set("dateFrom", dateFrom);
      if (dateTo) sp.set("dateTo", dateTo);
      const q = sp.toString();
      return adminApiFetch<AdAnalyticsData>(
        `/api/admin/advertisements/analytics${q ? `?${q}` : ""}`
      );
    },
  });

  const data = query.data;
  const summary = data?.summary;

  return (
    <div className="space-y-6">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div className="flex items-center gap-3">
          <Link href="/advertisements">
            <Button variant="secondary" size="sm">
              <ArrowLeft className="mr-1.5 h-4 w-4" />
              Overview
            </Button>
          </Link>
          <div>
            <h1 className="text-2xl font-bold tracking-tight text-[#202820]">
              Advertisement Analytics
            </h1>
            <p className="text-sm text-[#737B75]">
              Real PostgreSQL impression, unique reach, click, and CTR performance metrics.
            </p>
          </div>
        </div>

        <div className="flex flex-wrap items-center gap-2">
          <Input
            type="date"
            value={dateFrom}
            onChange={(e) => setDateFrom(e.target.value)}
            className="w-40"
          />
          <span className="text-xs text-[#737B75]">to</span>
          <Input
            type="date"
            value={dateTo}
            onChange={(e) => setDateTo(e.target.value)}
            className="w-40"
          />
          {dateFrom || dateTo ? (
            <Button
              variant="ghost"
              size="sm"
              onClick={() => {
                setDateFrom("");
                setDateTo("");
              }}
            >
              Reset
            </Button>
          ) : null}
        </div>
      </div>

      {/* KPI Cards */}
      <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-4">
        <Card>
          <CardContent className="flex items-center justify-between p-5">
            <div>
              <p className="text-xs font-medium text-[#737B75]">Total Impressions</p>
              <p className="mt-1 text-2xl font-bold text-[#202820]">
                {(summary?.impressions ?? 0).toLocaleString()}
              </p>
            </div>
            <Eye className="h-6 w-6 text-[#0E4B30]" />
          </CardContent>
        </Card>
        <Card>
          <CardContent className="flex items-center justify-between p-5">
            <div>
              <p className="text-xs font-medium text-[#737B75]">Unique Impressions</p>
              <p className="mt-1 text-2xl font-bold text-[#202820]">
                {(summary?.uniqueImpressions ?? 0).toLocaleString()}
              </p>
            </div>
            <TrendingUp className="h-6 w-6 text-[#D99B26]" />
          </CardContent>
        </Card>
        <Card>
          <CardContent className="flex items-center justify-between p-5">
            <div>
              <p className="text-xs font-medium text-[#737B75]">Total Clicks</p>
              <p className="mt-1 text-2xl font-bold text-[#202820]">
                {(summary?.clicks ?? 0).toLocaleString()}
              </p>
            </div>
            <MousePointerClick className="h-6 w-6 text-[#218653]" />
          </CardContent>
        </Card>
        <Card>
          <CardContent className="flex items-center justify-between p-5">
            <div>
              <p className="text-xs font-medium text-[#737B75]">Click-Through Rate</p>
              <p className="mt-1 text-2xl font-bold text-[#0E4B30]">
                {summary?.ctr ?? 0}%
              </p>
            </div>
            <Percent className="h-6 w-6 text-[#D99B26]" />
          </CardContent>
        </Card>
      </div>

      {/* Charts */}
      <div className="grid gap-6 lg:grid-cols-2">
        <Card>
          <CardHeader>
            <CardTitle>Daily Impressions & Clicks</CardTitle>
            <CardDescription>Engagement volume across active dates.</CardDescription>
          </CardHeader>
          <CardContent className="h-72">
            {(data?.trend?.length ?? 0) === 0 ? (
              <div className="flex h-full items-center justify-center text-sm text-[#737B75]">
                No daily engagement events recorded yet.
              </div>
            ) : (
              <ResponsiveContainer width="100%" height="100%">
                <AreaChart data={data?.trend ?? []}>
                  <CartesianGrid strokeDasharray="3 3" stroke="#E9ECE9" />
                  <XAxis dataKey="date" tick={{ fontSize: 11 }} />
                  <YAxis tick={{ fontSize: 11 }} />
                  <Tooltip />
                  <Area
                    type="monotone"
                    dataKey="impressions"
                    stroke="#0E4B30"
                    fill="#0E4B30"
                    fillOpacity={0.18}
                    name="Impressions"
                  />
                  <Area
                    type="monotone"
                    dataKey="clicks"
                    stroke="#D99B26"
                    fill="#D99B26"
                    fillOpacity={0.25}
                    name="Clicks"
                  />
                </AreaChart>
              </ResponsiveContainer>
            )}
          </CardContent>
        </Card>

        <Card>
          <CardHeader>
            <CardTitle>Performance by Placement</CardTitle>
            <CardDescription>Impressions & clicks per app section.</CardDescription>
          </CardHeader>
          <CardContent className="h-72">
            {(data?.byPlacement?.length ?? 0) === 0 ? (
              <div className="flex h-full items-center justify-center text-sm text-[#737B75]">
                No placement data yet.
              </div>
            ) : (
              <ResponsiveContainer width="100%" height="100%">
                <BarChart data={data?.byPlacement ?? []}>
                  <CartesianGrid strokeDasharray="3 3" stroke="#E9ECE9" />
                  <XAxis dataKey="placement" tick={{ fontSize: 10 }} />
                  <YAxis tick={{ fontSize: 11 }} />
                  <Tooltip />
                  <Bar dataKey="impressions" fill="#0E4B30" name="Impressions" radius={[6, 6, 0, 0]} />
                  <Bar dataKey="clicks" fill="#D99B26" name="Clicks" radius={[6, 6, 0, 0]} />
                </BarChart>
              </ResponsiveContainer>
            )}
          </CardContent>
        </Card>
      </div>

      {/* Top Campaigns */}
      <Card>
        <CardHeader>
          <CardTitle className="flex items-center gap-2">
            <BarChart3 className="h-4 w-4 text-[#0E4B30]" />
            Campaign Performance Leaderboard
          </CardTitle>
          <CardDescription>
            Impressions, unique impressions, clicks, and CTR per advertisement.
          </CardDescription>
        </CardHeader>
        <CardContent>
          <div className="overflow-x-auto">
            <table className="w-full text-left text-sm">
              <thead>
                <tr className="border-b border-[#E9ECE9] text-xs font-semibold text-[#737B75]">
                  <th className="py-2.5 pr-4">Campaign</th>
                  <th className="py-2.5 pr-4">Placement</th>
                  <th className="py-2.5 pr-4">Style</th>
                  <th className="py-2.5 pr-4">Status</th>
                  <th className="py-2.5 pr-4 text-right">Impressions</th>
                  <th className="py-2.5 pr-4 text-right">Unique</th>
                  <th className="py-2.5 pr-4 text-right">Clicks</th>
                  <th className="py-2.5 text-right">CTR</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-[#E9ECE9]">
                {(data?.topCampaigns ?? []).map((row) => (
                  <tr key={row.id} className="hover:bg-[#F8F9F7]">
                    <td className="py-3 pr-4 font-semibold text-[#202820]">
                      {row.title}
                    </td>
                    <td className="py-3 pr-4 text-xs text-[#737B75]">
                      {row.placement.replace(/_/g, " ")}
                    </td>
                    <td className="py-3 pr-4 text-xs text-[#737B75]">
                      {row.displayStyle.replace(/_/g, " ")}
                    </td>
                    <td className="py-3 pr-4">
                      <Badge tone={statusTone(row.status)}>
                        {row.status.replace(/_/g, " ")}
                      </Badge>
                    </td>
                    <td className="py-3 pr-4 text-right">{row.impressions}</td>
                    <td className="py-3 pr-4 text-right">{row.uniqueImpressions}</td>
                    <td className="py-3 pr-4 text-right">{row.clicks}</td>
                    <td className="py-3 text-right font-semibold text-[#0E4B30]">
                      {row.ctr}%
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </CardContent>
      </Card>
    </div>
  );
}

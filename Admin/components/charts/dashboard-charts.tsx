"use client";

import * as React from "react";
import {
  ResponsiveContainer,
  AreaChart,
  Area,
  BarChart,
  Bar,
  PieChart,
  Pie,
  Cell,
  XAxis,
  YAxis,
  CartesianGrid,
  Tooltip,
  Legend,
} from "recharts";
import { Card, CardContent, CardHeader, CardTitle, CardDescription } from "@/components/ui/card";
import type { DashboardOverview } from "@/types/admin";

const PIE_COLORS = ["#0E4B30", "#D99B26", "#218653", "#3478B9", "#737B75", "#A6ACA7"];

export function DashboardCharts({ overview }: { overview: DashboardOverview }) {
  const { charts } = overview;

  return (
    <div className="grid grid-cols-1 gap-5 xl:grid-cols-2">
      <Card>
        <CardHeader>
          <CardTitle>User Growth &amp; Product Publications</CardTitle>
          <CardDescription>Daily user signups vs newly submitted listings</CardDescription>
        </CardHeader>
        <CardContent className="h-72">
          <ResponsiveContainer width="100%" height="100%">
            <AreaChart
              data={charts.userGrowth.map((item, idx) => ({
                date: item.label,
                users: item.value,
                products: charts.productTrends[idx]?.value ?? 0,
              }))}
            >
              <CartesianGrid strokeDasharray="3 3" stroke="#E9ECE9" />
              <XAxis dataKey="date" tick={{ fontSize: 11, fill: "#737B75" }} />
              <YAxis tick={{ fontSize: 11, fill: "#737B75" }} />
              <Tooltip />
              <Legend wrapperStyle={{ fontSize: 12 }} />
              <Area
                type="monotone"
                dataKey="users"
                name="New Users"
                stroke="#0E4B30"
                fill="#0E4B30"
                fillOpacity={0.14}
                strokeWidth={2}
              />
              <Area
                type="monotone"
                dataKey="products"
                name="New Products"
                stroke="#D99B26"
                fill="#D99B26"
                fillOpacity={0.16}
                strokeWidth={2}
              />
            </AreaChart>
          </ResponsiveContainer>
        </CardContent>
      </Card>

      <Card>
        <CardHeader>
          <CardTitle>Orders &amp; Marketplace Revenue (ETB)</CardTitle>
          <CardDescription>Order volume alongside wallet top-ups &amp; posting fees</CardDescription>
        </CardHeader>
        <CardContent className="h-72">
          <ResponsiveContainer width="100%" height="100%">
            <BarChart
              data={charts.walletTopUps.map((item, idx) => ({
                date: item.label,
                topUps: item.value,
                postingRevenue: charts.postingRevenue[idx]?.value ?? 0,
                orders: charts.ordersTrend[idx]?.value ?? 0,
              }))}
            >
              <CartesianGrid strokeDasharray="3 3" stroke="#E9ECE9" />
              <XAxis dataKey="date" tick={{ fontSize: 11, fill: "#737B75" }} />
              <YAxis tick={{ fontSize: 11, fill: "#737B75" }} />
              <Tooltip />
              <Legend wrapperStyle={{ fontSize: 12 }} />
              <Bar dataKey="topUps" name="Wallet Top-ups (ETB)" fill="#0E4B30" radius={[4, 4, 0, 0]} />
              <Bar dataKey="postingRevenue" name="Posting Revenue (ETB)" fill="#D99B26" radius={[4, 4, 0, 0]} />
            </BarChart>
          </ResponsiveContainer>
        </CardContent>
      </Card>

      <Card className="xl:col-span-2">
        <CardHeader>
          <CardTitle>Category Distribution</CardTitle>
          <CardDescription>Marketplace inventory distribution across Ethiopian fashion categories</CardDescription>
        </CardHeader>
        <CardContent className="grid grid-cols-1 items-center gap-6 md:grid-cols-2">
          <div className="h-64">
            <ResponsiveContainer width="100%" height="100%">
              <PieChart>
                <Pie
                  data={charts.categoryDistribution}
                  dataKey="count"
                  nameKey="name"
                  cx="50%"
                  cy="50%"
                  innerRadius={52}
                  outerRadius={88}
                  paddingAngle={2}
                >
                  {charts.categoryDistribution.map((_, index) => (
                    <Cell
                      key={`cell-${index}`}
                      fill={PIE_COLORS[index % PIE_COLORS.length]}
                    />
                  ))}
                </Pie>
                <Tooltip />
              </PieChart>
            </ResponsiveContainer>
          </div>
          <div className="space-y-2">
            {charts.categoryDistribution.length === 0 ? (
              <p className="text-xs text-[#737B75]">No category breakdown returned yet.</p>
            ) : (
              charts.categoryDistribution.map((entry, idx) => (
                <div
                  key={entry.name}
                  className="flex items-center justify-between rounded-xl border border-[#E9ECE9] px-3 py-2 text-xs"
                >
                  <div className="flex items-center gap-2">
                    <span
                      className="h-2.5 w-2.5 rounded-full"
                      style={{
                        backgroundColor: PIE_COLORS[idx % PIE_COLORS.length],
                      }}
                    />
                    <span className="font-medium text-[#202820]">
                      {entry.name}
                    </span>
                  </div>
                  <span className="font-semibold text-[#0E4B30]">
                    {entry.count.toLocaleString()} items
                  </span>
                </div>
              ))
            )}
          </div>
        </CardContent>
      </Card>
    </div>
  );
}

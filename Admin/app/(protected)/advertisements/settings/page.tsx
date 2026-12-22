"use client";

import * as React from "react";
import Link from "next/link";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { ArrowLeft, Save, Settings2 } from "lucide-react";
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
import { useToast } from "@/components/ui/toast";
import type { AdSettingsData } from "@/types/admin";

export default function AdvertisementSettingsPage() {
  const queryClient = useQueryClient();
  const { notify } = useToast();

  const settingsQuery = useQuery({
    queryKey: ["admin-ad-settings"],
    queryFn: () => adminApiFetch<AdSettingsData>("/api/admin/advertisements/settings"),
  });

  const [form, setForm] = React.useState({
    maxAdsPerPlacement: 5,
    rotationIntervalSeconds: 5,
    autoActivateScheduled: true,
    autoExpireEnded: true,
    enableFloatingPromo: true,
    analyticsRetentionDays: 90,
    requireApproval: false,
  });

  React.useEffect(() => {
    if (settingsQuery.data) {
      setForm({
        maxAdsPerPlacement: settingsQuery.data.maxAdsPerPlacement,
        rotationIntervalSeconds: settingsQuery.data.rotationIntervalSeconds,
        autoActivateScheduled: settingsQuery.data.autoActivateScheduled,
        autoExpireEnded: settingsQuery.data.autoExpireEnded,
        enableFloatingPromo: settingsQuery.data.enableFloatingPromo,
        analyticsRetentionDays: settingsQuery.data.analyticsRetentionDays,
        requireApproval: settingsQuery.data.requireApproval,
      });
    }
  }, [settingsQuery.data]);

  const saveMutation = useMutation({
    mutationFn: () =>
      adminApiFetch<AdSettingsData>("/api/admin/advertisements/settings", {
        method: "PUT",
        body: JSON.stringify(form),
      }),
    onSuccess: () => {
      notify({ title: "Advertisement settings saved", variant: "success" });
      queryClient.invalidateQueries({ queryKey: ["admin-ad-settings"] });
    },
    onError: (err: Error) => notify({ title: err.message, variant: "error" }),
  });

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
              Advertisement Settings
            </h1>
            <p className="text-sm text-[#737B75]">
              Control placement rotation limits, scheduling automation, and analytics retention.
            </p>
          </div>
        </div>
        <Button loading={saveMutation.isPending} onClick={() => saveMutation.mutate()}>
          <Save className="mr-1.5 h-4 w-4" />
          Save Settings
        </Button>
      </div>

      <Card className="max-w-3xl">
        <CardHeader>
          <CardTitle className="flex items-center gap-2">
            <Settings2 className="h-4 w-4 text-[#0E4B30]" />
            Global Campaign Rules
          </CardTitle>
          <CardDescription>
            Changes apply immediately to Flutter active ad feeds and backend cron synchronization.
          </CardDescription>
        </CardHeader>
        <CardContent className="space-y-5">
          <div className="grid gap-4 sm:grid-cols-3">
            <div className="space-y-1.5">
              <label className="text-xs font-semibold text-[#202820]">
                Max Ads Per Placement
              </label>
              <Input
                type="number"
                min={1}
                max={20}
                value={form.maxAdsPerPlacement}
                onChange={(e) =>
                  setForm((p) => ({ ...p, maxAdsPerPlacement: Number(e.target.value) }))
                }
              />
            </div>
            <div className="space-y-1.5">
              <label className="text-xs font-semibold text-[#202820]">
                Carousel Rotation (Seconds)
              </label>
              <Input
                type="number"
                min={2}
                max={30}
                value={form.rotationIntervalSeconds}
                onChange={(e) =>
                  setForm((p) => ({
                    ...p,
                    rotationIntervalSeconds: Number(e.target.value),
                  }))
                }
              />
            </div>
            <div className="space-y-1.5">
              <label className="text-xs font-semibold text-[#202820]">
                Analytics Retention (Days)
              </label>
              <Input
                type="number"
                min={7}
                max={365}
                value={form.analyticsRetentionDays}
                onChange={(e) =>
                  setForm((p) => ({
                    ...p,
                    analyticsRetentionDays: Number(e.target.value),
                  }))
                }
              />
            </div>
          </div>

          <div className="space-y-3 border-t border-[#E9ECE9] pt-4">
            {[
              {
                key: "autoActivateScheduled" as const,
                label: "Automatically activate scheduled advertisements when start time arrives",
              },
              {
                key: "autoExpireEnded" as const,
                label: "Automatically expire advertisements after end time",
              },
              {
                key: "enableFloatingPromo" as const,
                label: "Allow Floating Promotional Cards (Style 8) in mobile app",
              },
              {
                key: "requireApproval" as const,
                label: "Require Super Admin approval before non-super-admin ads go live",
              },
            ].map((item) => (
              <label
                key={item.key}
                className="flex items-center justify-between rounded-xl border border-[#E5E9E5] bg-[#F8F9F7] px-4 py-3 cursor-pointer"
              >
                <span className="text-sm font-medium text-[#202820]">{item.label}</span>
                <input
                  type="checkbox"
                  checked={form[item.key]}
                  onChange={(e) =>
                    setForm((p) => ({ ...p, [item.key]: e.target.checked }))
                  }
                  className="h-4 w-4 accent-[#0E4B30]"
                />
              </label>
            ))}
          </div>
        </CardContent>
      </Card>
    </div>
  );
}

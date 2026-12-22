"use client";

import * as React from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { useForm } from "react-hook-form";
import { zodResolver } from "@hookform/resolvers/zod";
import { Coins, Save } from "lucide-react";
import { adminApiFetch, AdminApiError } from "@/lib/api/client";
import { postingFeeSchema, type PostingFeeInput } from "@/lib/validation/schemas";
import { formatEtb } from "@/lib/utilities/format";
import { Card, CardContent, CardHeader, CardTitle, CardDescription } from "@/components/ui/card";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Skeleton } from "@/components/ui/skeleton";
import { ErrorState } from "@/components/ui/state-view";
import { useToast } from "@/components/ui/toast";
import type { PostingFeeConfig } from "@/types/admin";

export default function PostingFeesPage() {
  const { notify } = useToast();
  const queryClient = useQueryClient();

  const query = useQuery({
    queryKey: ["admin-posting-fees"],
    queryFn: () => adminApiFetch<PostingFeeConfig>("/api/admin/posting-fees"),
  });

  const form = useForm<PostingFeeInput>({
    resolver: zodResolver(postingFeeSchema),
    defaultValues: {
      dailyFreeLimit: 2,
      additionalPostFeeEtb: 0,
      currency: "ETB",
      effectiveDate: new Date().toISOString().slice(0, 10),
    },
  });

  React.useEffect(() => {
    if (query.data) {
      form.reset({
        dailyFreeLimit: query.data.dailyFreeLimit,
        additionalPostFeeEtb: query.data.additionalPostFeeEtb,
        currency: query.data.currency || "ETB",
        effectiveDate: query.data.effectiveDate?.slice(0, 10) ?? "",
      });
    }
  }, [query.data, form]);

  const mutation = useMutation({
    mutationFn: (vals: PostingFeeInput) =>
      adminApiFetch("/api/admin/posting-fees", {
        method: "PUT",
        body: JSON.stringify(vals),
      }),
    onSuccess: () => {
      notify({
        title: "Posting policy updated",
        description: "Applies prospectively to new product submissions only.",
        variant: "success",
      });
      queryClient.invalidateQueries({ queryKey: ["admin-posting-fees"] });
    },
    onError: (err) => {
      notify({
        title: "Update failed",
        description: err instanceof AdminApiError ? err.message : "Error",
        variant: "error",
      });
    },
  });

  const apiErr = query.error as AdminApiError | null;

  return (
    <div className="space-y-5">
      <div>
        <h2 className="text-lg font-semibold text-[#202820]">
          Product Posting Fee &amp; Free Allowance Policy
        </h2>
        <p className="text-xs text-[#737B75]">
          Configure daily free listing quotas (default 2/day) and wallet deduction fees for additional posts.
        </p>
      </div>

      {apiErr ? (
        <ErrorState
          message={apiErr.message}
          endpointMissing={apiErr.endpointMissing}
          onRetry={() => query.refetch()}
        />
      ) : query.isLoading ? (
        <Skeleton className="h-64 w-full" />
      ) : query.data ? (
        <>
          <div className="grid grid-cols-1 gap-4 sm:grid-cols-4">
            <Card>
              <CardContent className="p-4">
                <p className="text-xs text-[#737B75]">Daily Free Quota</p>
                <p className="mt-1 text-xl font-bold text-[#0E4B30]">
                  {query.data.dailyFreeLimit} posts/day
                </p>
              </CardContent>
            </Card>
            <Card>
              <CardContent className="p-4">
                <p className="text-xs text-[#737B75]">Free Posts Used Today</p>
                <p className="mt-1 text-xl font-bold text-[#202820]">
                  {(query.data.stats?.dailyFreePostsUsedToday ?? 0).toLocaleString()}
                </p>
              </CardContent>
            </Card>
            <Card>
              <CardContent className="p-4">
                <p className="text-xs text-[#737B75]">Paid Posts Count</p>
                <p className="mt-1 text-xl font-bold text-[#202820]">
                  {(query.data.stats?.paidPostingCount ?? 0).toLocaleString()}
                </p>
              </CardContent>
            </Card>
            <Card>
              <CardContent className="p-4">
                <p className="text-xs text-[#737B75]">Total Posting Revenue</p>
                <p className="mt-1 text-xl font-bold text-[#D99B26]">
                  {formatEtb(query.data.stats?.totalPostingRevenueEtb ?? 0)}
                </p>
              </CardContent>
            </Card>
          </div>

          <Card>
            <CardHeader>
              <CardTitle>Configure Posting Fee Policy</CardTitle>
              <CardDescription>
                Changes never retroactively alter historical posting fee ledger entries.
              </CardDescription>
            </CardHeader>
            <CardContent>
              <form
                onSubmit={form.handleSubmit((vals) => mutation.mutate(vals))}
                className="grid grid-cols-1 gap-4 sm:grid-cols-2"
              >
                <div>
                  <label className="mb-1 block text-xs font-semibold">
                    Daily Free Posting Allowance
                  </label>
                  <Input type="number" {...form.register("dailyFreeLimit")} />
                </div>
                <div>
                  <label className="mb-1 block text-xs font-semibold">
                    Additional Post Fee (ETB)
                  </label>
                  <Input
                    type="number"
                    step="0.01"
                    {...form.register("additionalPostFeeEtb")}
                  />
                </div>
                <div>
                  <label className="mb-1 block text-xs font-semibold">Currency</label>
                  <Input {...form.register("currency")} />
                </div>
                <div>
                  <label className="mb-1 block text-xs font-semibold">Effective Date</label>
                  <Input type="date" {...form.register("effectiveDate")} />
                </div>
                <div className="sm:col-span-2 flex justify-end pt-2">
                  <Button type="submit" loading={mutation.isPending}>
                    <Coins className="h-4 w-4" />
                    <Save className="h-4 w-4" />
                    Save Policy
                  </Button>
                </div>
              </form>
            </CardContent>
          </Card>
        </>
      ) : null}
    </div>
  );
}

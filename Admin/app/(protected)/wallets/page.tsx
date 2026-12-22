"use client";

import * as React from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { useForm } from "react-hook-form";
import { zodResolver } from "@hookform/resolvers/zod";
import { ArrowDownLeft, ArrowUpRight, PlusCircle } from "lucide-react";
import { adminApiFetch, AdminApiError } from "@/lib/api/client";
import {
  walletAdjustmentSchema,
  type WalletAdjustmentInput,
} from "@/lib/validation/schemas";
import { formatDateTime, formatEtb } from "@/lib/utilities/format";
import { Card, CardContent } from "@/components/ui/card";
import { DataTable, type DataColumn } from "@/components/tables/data-table";
import { Button } from "@/components/ui/button";
import { Input, Textarea } from "@/components/ui/input";
import { Select } from "@/components/ui/select";
import { Badge, statusTone } from "@/components/ui/badge";
import { Dialog, DialogContent } from "@/components/ui/dialog";
import { ErrorState } from "@/components/ui/state-view";
import { useToast } from "@/components/ui/toast";
import type {
  PaginatedResponse,
  WalletOverview,
  WalletTransactionItem,
} from "@/types/admin";

export default function WalletsPage() {
  const { notify } = useToast();
  const queryClient = useQueryClient();
  const [page, setPage] = React.useState(1);
  const [search, setSearch] = React.useState("");
  const [adjustOpen, setAdjustOpen] = React.useState(false);

  const overviewQuery = useQuery({
    queryKey: ["admin-wallet-overview"],
    queryFn: () => adminApiFetch<WalletOverview>("/api/admin/wallets/overview"),
  });

  const txQuery = useQuery({
    queryKey: ["admin-wallet-transactions", page, search],
    queryFn: () =>
      adminApiFetch<PaginatedResponse<WalletTransactionItem>>(
        "/api/admin/wallets/transactions",
        { params: { page, limit: 20, search } }
      ),
  });

  const form = useForm<WalletAdjustmentInput>({
    resolver: zodResolver(walletAdjustmentSchema),
    defaultValues: { userId: "", type: "manual_credit", amountEtb: 0, reason: "" },
  });

  const adjustMutation = useMutation({
    mutationFn: (vals: WalletAdjustmentInput) => {
      const idempotencyKey =
        typeof crypto !== "undefined" && crypto.randomUUID
          ? crypto.randomUUID()
          : `${Date.now()}`;
      return adminApiFetch(`/api/admin/wallets/${vals.userId}/adjust`, {
        method: "POST",
        body: JSON.stringify({ ...vals, idempotencyKey }),
      });
    },
    onSuccess: () => {
      notify({
        title: "Atomic wallet adjustment recorded",
        variant: "success",
      });
      setAdjustOpen(false);
      form.reset();
      queryClient.invalidateQueries({ queryKey: ["admin-wallet-overview"] });
      queryClient.invalidateQueries({ queryKey: ["admin-wallet-transactions"] });
    },
    onError: (err) => {
      notify({
        title: "Wallet adjustment rejected",
        description: err instanceof AdminApiError ? err.message : "Error",
        variant: "error",
      });
    },
  });

  const columns: DataColumn<WalletTransactionItem>[] = [
    {
      key: "id",
      header: "Transaction ID",
      render: (t) => <span className="font-mono text-xs">{t.id}</span>,
      exportValue: (t) => t.id,
    },
    {
      key: "userName",
      header: "User",
      render: (t) => (
        <div>
          <p className="font-medium text-[#202820]">{t.userName}</p>
          <p className="text-[11px] text-[#737B75]">{t.userId}</p>
        </div>
      ),
      exportValue: (t) => `${t.userName} (${t.userId})`,
    },
    {
      key: "type",
      header: "Type",
      render: (t) => <Badge tone={statusTone(t.type)}>{t.type.replace(/_/g, " ")}</Badge>,
      exportValue: (t) => t.type,
    },
    {
      key: "amountEtb",
      header: "Amount",
      render: (t) => (
        <span className="font-semibold text-[#0E4B30]">
          {formatEtb(t.amountEtb)}
        </span>
      ),
      exportValue: (t) => t.amountEtb,
    },
    {
      key: "status",
      header: "Status",
      render: (t) => <Badge tone={statusTone(t.status)}>{t.status}</Badge>,
      exportValue: (t) => t.status,
    },
    {
      key: "description",
      header: "Reason / Description",
      render: (t) => (
        <span className="text-xs text-[#737B75]">{t.description}</span>
      ),
      exportValue: (t) => t.description,
    },
    {
      key: "createdAt",
      header: "Timestamp",
      render: (t) => <span className="text-xs">{formatDateTime(t.createdAt)}</span>,
      exportValue: (t) => t.createdAt,
    },
  ];

  const overviewErr = overviewQuery.error as AdminApiError | null;
  const txErr = txQuery.error as AdminApiError | null;

  return (
    <div className="space-y-5">
      <div className="flex flex-col gap-3 sm:flex-row sm:items-center sm:justify-between">
        <div>
          <h2 className="text-lg font-semibold text-[#202820]">
            Wallet &amp; Ledger Administration
          </h2>
          <p className="text-xs text-[#737B75]">
            Inspect wallet liabilities, top-up history, and authorize audited manual credits/debits.
          </p>
        </div>
        <Button onClick={() => setAdjustOpen(true)}>
          <PlusCircle className="h-4 w-4" />
          Manual Adjustment
        </Button>
      </div>

      {overviewErr ? (
        <ErrorState
          message={overviewErr.message}
          endpointMissing={overviewErr.endpointMissing}
          onRetry={() => overviewQuery.refetch()}
        />
      ) : overviewQuery.data ? (
        <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 lg:grid-cols-5">
          {[
            { label: "Total Liabilities", val: formatEtb(overviewQuery.data.totalLiabilitiesEtb) },
            { label: "Total Top-ups", val: formatEtb(overviewQuery.data.totalTopUpsEtb) },
            { label: "Posting Deductions", val: formatEtb(overviewQuery.data.totalDeductionsEtb) },
            { label: "Pending Transactions", val: String(overviewQuery.data.pendingTransactionsCount) },
            { label: "Failed Transactions", val: String(overviewQuery.data.failedTransactionsCount) },
          ].map((stat) => (
            <Card key={stat.label}>
              <CardContent className="p-4">
                <p className="text-xs text-[#737B75]">{stat.label}</p>
                <p className="mt-1.5 text-xl font-bold text-[#0E4B30]">{stat.val}</p>
              </CardContent>
            </Card>
          ))}
        </div>
      ) : null}

      <DataTable
        columns={columns}
        rows={txQuery.data?.items ?? []}
        total={txQuery.data?.total ?? 0}
        page={page}
        limit={20}
        onPageChange={setPage}
        search={search}
        onSearchChange={(v) => {
          setPage(1);
          setSearch(v);
        }}
        searchPlaceholder="Search by user, transaction ID, or description..."
        loading={txQuery.isLoading}
        error={
          txErr
            ? { message: txErr.message, endpointMissing: txErr.endpointMissing }
            : null
        }
        onRetry={() => txQuery.refetch()}
        exportFilename="shiromeda-wallet-ledger.csv"
      />

      <Dialog open={adjustOpen} onOpenChange={setAdjustOpen}>
        <DialogContent
          title="Authorized Wallet Adjustment"
          description="Executed atomically by backend ledger services with idempotency protection and mandatory audit reason."
        >
          <form
            onSubmit={form.handleSubmit((vals) => adjustMutation.mutate(vals))}
            className="space-y-3"
          >
            <div>
              <label className="mb-1 block text-xs font-semibold">Target User ID</label>
              <Input placeholder="usr_..." {...form.register("userId")} />
              {form.formState.errors.userId ? (
                <p className="mt-1 text-xs text-[#D64545]">
                  {form.formState.errors.userId.message}
                </p>
              ) : null}
            </div>
            <div className="grid grid-cols-2 gap-3">
              <div>
                <label className="mb-1 block text-xs font-semibold">Operation</label>
                <Select {...form.register("type")}>
                  <option value="manual_credit">Credit (+ ETB)</option>
                  <option value="manual_debit">Debit (- ETB)</option>
                </Select>
              </div>
              <div>
                <label className="mb-1 block text-xs font-semibold">Amount (ETB)</label>
                <Input type="number" step="0.01" {...form.register("amountEtb")} />
              </div>
            </div>
            <div>
              <label className="mb-1 block text-xs font-semibold">
                Audit Reason (Required)
              </label>
              <Textarea
                placeholder="Ticket reference or verified payment discrepancy note..."
                {...form.register("reason")}
              />
              {form.formState.errors.reason ? (
                <p className="mt-1 text-xs text-[#D64545]">
                  {form.formState.errors.reason.message}
                </p>
              ) : null}
            </div>
            <div className="flex justify-end gap-2 pt-2">
              <Button variant="secondary" onClick={() => setAdjustOpen(false)}>
                Cancel
              </Button>
              <Button type="submit" loading={adjustMutation.isPending}>
                {form.watch("type") === "manual_credit" ? (
                  <ArrowUpRight className="h-4 w-4" />
                ) : (
                  <ArrowDownLeft className="h-4 w-4" />
                )}
                Submit Adjustment
              </Button>
            </div>
          </form>
        </DialogContent>
      </Dialog>
    </div>
  );
}

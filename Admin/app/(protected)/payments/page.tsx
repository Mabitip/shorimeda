"use client";

import * as React from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import {
  Copy,
  CreditCard,
  Eye,
  KeyRound,
  Plus,
  RefreshCw,
  Save,
  Settings2,
  ShieldCheck,
  Trash2,
} from "lucide-react";
import { adminApiFetch, AdminApiError } from "@/lib/api/client";
import { formatDateTime, formatEtb } from "@/lib/utilities/format";
import { DataTable, type DataColumn } from "@/components/tables/data-table";
import { FilterTabs } from "@/components/ui/tabs";
import { Button } from "@/components/ui/button";
import { Badge, statusTone } from "@/components/ui/badge";
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card";
import { Dialog, DialogContent } from "@/components/ui/dialog";
import { Input } from "@/components/ui/input";
import { Select } from "@/components/ui/select";
import { Switch } from "@/components/ui/switch";
import { Skeleton } from "@/components/ui/skeleton";
import { ErrorState } from "@/components/ui/state-view";
import { useToast } from "@/components/ui/toast";
import { VerificationReviewDialog } from "@/components/payments/verification-review-dialog";
import type {
  PaginatedResponse,
  PaymentTransactionItem,
  TopUpVerificationItem,
  WalletTopUpLimits,
  WalletTopUpMethodConfig,
} from "@/types/admin";

interface VerificationsResponse extends PaginatedResponse<TopUpVerificationItem> {
  summary?: {
    pendingReviewCount: number;
    flaggedCount: number;
  };
}

interface ConfigsResponse {
  items: WalletTopUpMethodConfig[];
  limits: WalletTopUpLimits;
}

interface ConfigFormState {
  id?: string;
  code: string;
  name: string;
  providerType: "mobile_money" | "gateway" | "bank_transfer";
  description: string;
  environment: "sandbox" | "production";
  enabled: boolean;
  minAmountEtb: string;
  maxAmountEtb: string;
  feePercent: string;
  flatFeeEtb: string;
  presetAmountsText: string;
  merchantId: string;
  shortCode: string;
  accountName: string;
  accountNumber: string;
  checkoutBaseUrl: string;
  callbackUrl: string;
  instructions: string;
  sortOrder: string;
  apiSecret: string;
}

const EMPTY_FORM: ConfigFormState = {
  code: "",
  name: "",
  providerType: "mobile_money",
  description: "",
  environment: "sandbox",
  enabled: true,
  minAmountEtb: "10",
  maxAmountEtb: "50000",
  feePercent: "0",
  flatFeeEtb: "0",
  presetAmountsText: "50, 100, 200, 500, 1000",
  merchantId: "",
  shortCode: "",
  accountName: "",
  accountNumber: "",
  checkoutBaseUrl: "",
  callbackUrl: "",
  instructions: "",
  sortOrder: "10",
  apiSecret: "",
};

function toFormState(cfg: WalletTopUpMethodConfig): ConfigFormState {
  return {
    id: cfg.id,
    code: cfg.code,
    name: cfg.name,
    providerType: cfg.providerType,
    description: cfg.description ?? "",
    environment: cfg.environment,
    enabled: cfg.enabled,
    minAmountEtb: String(cfg.minAmountEtb),
    maxAmountEtb: String(cfg.maxAmountEtb),
    feePercent: String(cfg.feePercent),
    flatFeeEtb: String(cfg.flatFeeEtb),
    presetAmountsText: (cfg.presetAmounts ?? [50, 100, 200, 500, 1000]).join(", "),
    merchantId: cfg.merchantId ?? "",
    shortCode: cfg.shortCode ?? "",
    accountName: cfg.accountName ?? "",
    accountNumber: cfg.accountNumber ?? "",
    checkoutBaseUrl: cfg.checkoutBaseUrl ?? "",
    callbackUrl: cfg.callbackUrl ?? "",
    instructions: cfg.instructions ?? "",
    sortOrder: String(cfg.sortOrder ?? 0),
    apiSecret: "",
  };
}

export default function PaymentsPage() {
  const { notify } = useToast();
  const queryClient = useQueryClient();

  const [sectionTab, setSectionTab] = React.useState<
    "verifications" | "ledger" | "configs"
  >("verifications");
  const [verifPage, setVerifPage] = React.useState(1);
  const [verifSearch, setVerifSearch] = React.useState("");
  const [verifStatus, setVerifStatus] = React.useState("ALL");
  const [verifProvider, setVerifProvider] = React.useState("");
  const [reviewRequestId, setReviewRequestId] = React.useState<string | null>(
    null
  );

  const [page, setPage] = React.useState(1);
  const [search, setSearch] = React.useState("");
  const [statusTab, setStatusTab] = React.useState("all");
  const [inspectItem, setInspectItem] = React.useState<PaymentTransactionItem | null>(
    null
  );

  const [formOpen, setFormOpen] = React.useState(false);
  const [form, setForm] = React.useState<ConfigFormState>(EMPTY_FORM);
  const [deleteTarget, setDeleteTarget] =
    React.useState<WalletTopUpMethodConfig | null>(null);
  const [limitsDraft, setLimitsDraft] = React.useState<WalletTopUpLimits | null>(null);

  const verificationsQuery = useQuery({
    queryKey: [
      "admin-topup-verifications",
      verifPage,
      verifSearch,
      verifStatus,
      verifProvider,
    ],
    queryFn: () =>
      adminApiFetch<VerificationsResponse>("/api/admin/payments/verifications", {
        params: {
          page: verifPage,
          limit: 20,
          search: verifSearch,
          status: verifStatus === "ALL" ? "" : verifStatus,
          provider: verifProvider,
        },
      }),
  });

  const ledgerQuery = useQuery({
    queryKey: ["admin-payments", page, search, statusTab],
    queryFn: () =>
      adminApiFetch<PaginatedResponse<PaymentTransactionItem>>(
        "/api/admin/payments",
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

  const configsQuery = useQuery({
    queryKey: ["admin-payment-configs"],
    queryFn: () => adminApiFetch<ConfigsResponse>("/api/admin/payments/configs"),
  });

  React.useEffect(() => {
    if (configsQuery.data?.limits) {
      setLimitsDraft(configsQuery.data.limits);
    }
  }, [configsQuery.data?.limits]);

  const recheckMutation = useMutation({
    mutationFn: (id: string) =>
      adminApiFetch(`/api/admin/payments/${id}/verify`, { method: "POST" }),
    onSuccess: () => {
      notify({
        title: "Provider verification status refreshed",
        variant: "success",
      });
      queryClient.invalidateQueries({ queryKey: ["admin-payments"] });
    },
    onError: (err) => {
      notify({
        title: "Verification failed",
        description: err instanceof AdminApiError ? err.message : "Error",
        variant: "error",
      });
    },
  });

  const saveConfigMutation = useMutation({
    mutationFn: async (state: ConfigFormState) => {
      const generatedCode = state.name
        .trim()
        .toLowerCase()
        .replace(/[^a-z0-9]+/g, "_")
        .replace(/^_+|_+$/g, "");
      const effectiveCode =
        state.code.trim().toLowerCase() || generatedCode || `method_${Date.now()}`;
      const acctName = state.accountName.trim();
      const acctNum = state.accountNumber.trim() || state.shortCode.trim();
      const defaultInstructions =
        acctNum || acctName
          ? `1. Copy ${acctNum || "the account"} and send via ${state.name.trim()}${acctName ? ` (Owner: ${acctName})` : ""}.\n2. Take a screenshot of the confirmation receipt.\n3. Upload the screenshot to top up your wallet.`
          : null;

      const payload = {
        code: effectiveCode,
        name: state.name.trim(),
        providerType: state.providerType,
        description:
          state.description.trim() ||
          (acctName && acctNum
            ? `Send ETB to ${acctName} (${acctNum}) & upload screenshot`
            : null),
        environment: state.environment,
        enabled: state.enabled,
        minAmountEtb: Number(state.minAmountEtb || 10),
        maxAmountEtb: Number(state.maxAmountEtb || 100000),
        feePercent: Number(state.feePercent || 0),
        flatFeeEtb: Number(state.flatFeeEtb || 0),
        presetAmounts: state.presetAmountsText,
        merchantId: state.merchantId.trim() || null,
        shortCode: state.shortCode.trim() || null,
        accountName: acctName || null,
        accountNumber: state.accountNumber.trim() || null,
        checkoutBaseUrl: state.checkoutBaseUrl.trim() || null,
        callbackUrl: state.callbackUrl.trim() || null,
        instructions: state.instructions.trim() || defaultInstructions,
        sortOrder: Number(state.sortOrder || 0),
        ...(state.apiSecret.trim() ? { apiSecret: state.apiSecret.trim() } : {}),
      };
      if (state.id) {
        return adminApiFetch(`/api/admin/payments/configs/${state.id}`, {
          method: "PATCH",
          body: JSON.stringify(payload),
        });
      }
      return adminApiFetch("/api/admin/payments/configs", {
        method: "POST",
        body: JSON.stringify(payload),
      });
    },
    onSuccess: (_, variables) => {
      notify({
        title: variables.id
          ? "Top-up payment configuration updated"
          : "Top-up payment method added",
        description: "Active methods immediately sync to the Shiromeda Flutter wallet.",
        variant: "success",
      });
      setFormOpen(false);
      setForm(EMPTY_FORM);
      setSectionTab("configs");
      queryClient.invalidateQueries({ queryKey: ["admin-payment-configs"] });
    },
    onError: (err) => {
      notify({
        title: "Could not save configuration",
        description: err instanceof AdminApiError ? err.message : "Validation failed",
        variant: "error",
      });
    },
  });

  const toggleEnabledMutation = useMutation({
    mutationFn: ({ id, enabled }: { id: string; enabled: boolean }) =>
      adminApiFetch(`/api/admin/payments/configs/${id}`, {
        method: "PATCH",
        body: JSON.stringify({ enabled }),
      }),
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ["admin-payment-configs"] });
      notify({ title: "Payment method availability updated", variant: "success" });
    },
    onError: (err) => {
      notify({
        title: "Update failed",
        description: err instanceof AdminApiError ? err.message : "Error",
        variant: "error",
      });
    },
  });

  const deleteConfigMutation = useMutation({
    mutationFn: (id: string) =>
      adminApiFetch(`/api/admin/payments/configs/${id}`, { method: "DELETE" }),
    onSuccess: () => {
      notify({ title: "Top-up method removed", variant: "success" });
      setDeleteTarget(null);
      queryClient.invalidateQueries({ queryKey: ["admin-payment-configs"] });
    },
    onError: (err) => {
      notify({
        title: "Delete failed",
        description: err instanceof AdminApiError ? err.message : "Error",
        variant: "error",
      });
    },
  });

  const saveLimitsMutation = useMutation({
    mutationFn: (limits: WalletTopUpLimits) =>
      adminApiFetch("/api/admin/payments/limits", {
        method: "PUT",
        body: JSON.stringify(limits),
      }),
    onSuccess: () => {
      notify({
        title: "Global wallet top-up limits saved",
        variant: "success",
      });
      queryClient.invalidateQueries({ queryKey: ["admin-payment-configs"] });
    },
    onError: (err) => {
      notify({
        title: "Failed to save limits",
        description: err instanceof AdminApiError ? err.message : "Error",
        variant: "error",
      });
    },
  });

  const columns: DataColumn<PaymentTransactionItem>[] = [
    {
      key: "id",
      header: "Transaction ID",
      render: (p) => <span className="font-mono text-xs">{p.id}</span>,
      exportValue: (p) => p.id,
    },
    {
      key: "userName",
      header: "User",
      render: (p) => <span className="font-medium">{p.userName}</span>,
      exportValue: (p) => p.userName,
    },
    {
      key: "paymentMethod",
      header: "Method",
      render: (p) => <Badge tone="neutral">{p.paymentMethod}</Badge>,
      exportValue: (p) => p.paymentMethod,
    },
    {
      key: "amountEtb",
      header: "Amount",
      render: (p) => (
        <span className="font-semibold text-[#0E4B30]">{formatEtb(p.amountEtb)}</span>
      ),
      exportValue: (p) => p.amountEtb,
    },
    {
      key: "providerReference",
      header: "Provider Ref",
      render: (p) => (
        <span className="font-mono text-xs text-[#737B75]">
          {p.providerReference ?? "—"}
        </span>
      ),
      exportValue: (p) => p.providerReference,
    },
    {
      key: "status",
      header: "Status",
      render: (p) => <Badge tone={statusTone(p.status)}>{p.status}</Badge>,
      exportValue: (p) => p.status,
    },
    {
      key: "createdAt",
      header: "Date",
      render: (p) => <span className="text-xs">{formatDateTime(p.createdAt)}</span>,
      exportValue: (p) => p.createdAt,
    },
    {
      key: "actions",
      header: "Investigate",
      render: (p) => (
        <div className="flex items-center gap-1.5">
          <Button
            size="sm"
            variant="secondary"
            onClick={() => setInspectItem(p)}
          >
            <Eye className="h-3.5 w-3.5" />
          </Button>
          {p.status === "pending" ? (
            <Button
              size="sm"
              variant="outline"
              loading={recheckMutation.isPending}
              onClick={() => recheckMutation.mutate(p.id)}
            >
              <RefreshCw className="h-3.5 w-3.5" />
              Verify
            </Button>
          ) : null}
        </div>
      ),
    },
  ];

  const apiErr = ledgerQuery.error as AdminApiError | null;
  const verifErr = verificationsQuery.error as AdminApiError | null;
  const cfgErr = configsQuery.error as AdminApiError | null;
  const configs = configsQuery.data?.items ?? [];
  const activeCount = configs.filter((c) => c.enabled).length;
  const pendingVerifications =
    verificationsQuery.data?.summary?.pendingReviewCount ?? 0;

  const verificationColumns: DataColumn<TopUpVerificationItem>[] = [
    {
      key: "id",
      header: "Request ID",
      render: (r) => <span className="font-mono text-xs">{r.id}</span>,
      exportValue: (r) => r.id,
    },
    {
      key: "userName",
      header: "User",
      render: (r) => (
        <div className="text-xs">
          <p className="font-semibold text-[#202820]">{r.userName}</p>
          <p className="text-[11px] text-[#737B75]">{r.userEmail}</p>
        </div>
      ),
      exportValue: (r) => `${r.userName} (${r.userEmail})`,
    },
    {
      key: "requestedAmount",
      header: "Amount",
      render: (r) => (
        <span className="font-semibold text-[#0E4B30]">
          {formatEtb(r.requestedAmount)}
        </span>
      ),
      exportValue: (r) => r.requestedAmount,
    },
    {
      key: "providerName",
      header: "Provider",
      render: (r) => <Badge tone="neutral">{r.providerName}</Badge>,
      exportValue: (r) => r.providerName,
    },
    {
      key: "transactionReference",
      header: "Tx Reference",
      render: (r) => (
        <span className="font-mono text-xs font-semibold text-[#202820]">
          {r.transactionReference ?? "Pending OCR"}
        </span>
      ),
      exportValue: (r) => r.transactionReference,
    },
    {
      key: "ocrConfidence",
      header: "OCR",
      render: (r) => (
        <Badge
          tone={
            r.ocrConfidence >= 75
              ? "green"
              : r.ocrConfidence >= 50
                ? "gold"
                : "red"
          }
        >
          {r.ocrConfidence.toFixed(0)}%
        </Badge>
      ),
      exportValue: (r) => `${r.ocrConfidence}%`,
    },
    {
      key: "verificationStatus",
      header: "Status",
      render: (r) => {
        const tone =
          r.verificationStatus === "APPROVED"
            ? "green"
            : r.verificationStatus === "REJECTED" ||
                r.verificationStatus === "DUPLICATE_DETECTED"
              ? "red"
              : r.verificationStatus === "SUSPICIOUS" ||
                  r.verificationStatus === "OCR_FAILED"
                ? "gold"
                : "blue";
        return <Badge tone={tone}>{r.verificationStatus}</Badge>;
      },
      exportValue: (r) => r.verificationStatus,
    },
    {
      key: "createdAt",
      header: "Submitted",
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
          onClick={() => setReviewRequestId(r.id)}
        >
          <Eye className="h-3.5 w-3.5" />
          Review
        </Button>
      ),
    },
  ];

  function openAddModal() {
    setForm({
      ...EMPTY_FORM,
      minAmountEtb: String(limitsDraft?.minTopUpEtb ?? 10),
      maxAmountEtb: String(limitsDraft?.maxTopUpEtb ?? 100000),
      sortOrder: String(configs.length + 1),
    });
    setFormOpen(true);
  }

  return (
    <div className="space-y-5">
      <div className="flex flex-col gap-3 sm:flex-row sm:items-center sm:justify-between">
        <div>
          <h2 className="text-lg font-semibold text-[#202820]">
            Payments &amp; Wallet Top-Up Configuration
          </h2>
          <p className="text-xs text-[#737B75]">
            Manage Ethiopian top-up gateways (Telebirr, CBE Birr, Chapa) and audit payment settlements securely.
          </p>
        </div>
        <Button onClick={openAddModal}>
          <Plus className="h-4 w-4" />
          Add Top-Up Method
        </Button>
      </div>

      <FilterTabs
        value={sectionTab}
        onChange={(v) =>
          setSectionTab(v as "verifications" | "ledger" | "configs")
        }
        tabs={[
          {
            value: "verifications",
            label: `Payment Verification Center (${pendingVerifications} pending)`,
          },
          { value: "ledger", label: "Payment Gateway Ledger" },
          {
            value: "configs",
            label: `Wallet Top-Up Configuration (${activeCount} active)`,
          },
        ]}
      />

      {sectionTab === "verifications" ? (
        <div className="space-y-4">
          <div className="flex flex-wrap items-center justify-between gap-3">
            <FilterTabs
              value={verifStatus}
              onChange={(v) => {
                setVerifPage(1);
                setVerifStatus(v);
              }}
              tabs={[
                { value: "ALL", label: "All" },
                { value: "PENDING_REVIEW", label: "Pending" },
                { value: "UNDER_REVIEW", label: "Under Review" },
                { value: "SUSPICIOUS", label: "Suspicious" },
                { value: "DUPLICATE_DETECTED", label: "Duplicate" },
                { value: "APPROVED", label: "Approved" },
                { value: "REJECTED", label: "Rejected" },
              ]}
            />
            <div className="w-48">
              <Select
                value={verifProvider}
                onChange={(e) => {
                  setVerifPage(1);
                  setVerifProvider(e.target.value);
                }}
              >
                <option value="">All Providers</option>
                {configs.map((c) => (
                  <option key={c.code} value={c.code}>
                    {c.name}
                  </option>
                ))}
              </Select>
            </div>
          </div>

          <DataTable
            columns={verificationColumns}
            rows={verificationsQuery.data?.items ?? []}
            total={verificationsQuery.data?.total ?? 0}
            page={verifPage}
            limit={20}
            onPageChange={setVerifPage}
            search={verifSearch}
            onSearchChange={(v) => {
              setVerifPage(1);
              setVerifSearch(v);
            }}
            searchPlaceholder="Search request ID, user, email, sender, or transaction reference..."
            loading={verificationsQuery.isLoading}
            error={
              verifErr
                ? {
                    message: verifErr.message,
                    endpointMissing: verifErr.endpointMissing,
                  }
                : null
            }
            onRetry={() => verificationsQuery.refetch()}
            exportFilename="shiromeda-topup-verifications.csv"
          />
        </div>
      ) : sectionTab === "ledger" ? (
        <div className="space-y-4">
          <FilterTabs
            value={statusTab}
            onChange={(v) => {
              setPage(1);
              setStatusTab(v);
            }}
            tabs={[
              { value: "all", label: "All" },
              { value: "successful", label: "Successful" },
              { value: "pending", label: "Pending" },
              { value: "failed", label: "Failed" },
              { value: "refunded", label: "Refunded" },
            ]}
          />

          <DataTable
            columns={columns}
            rows={ledgerQuery.data?.items ?? []}
            total={ledgerQuery.data?.total ?? 0}
            page={page}
            limit={20}
            onPageChange={setPage}
            search={search}
            onSearchChange={(v) => {
              setPage(1);
              setSearch(v);
            }}
            searchPlaceholder="Search transaction ID, user, or provider reference..."
            loading={ledgerQuery.isLoading}
            error={
              apiErr
                ? { message: apiErr.message, endpointMissing: apiErr.endpointMissing }
                : null
            }
            onRetry={() => ledgerQuery.refetch()}
            exportFilename="shiromeda-payments.csv"
          />
        </div>
      ) : cfgErr ? (
        <ErrorState
          message={cfgErr.message}
          endpointMissing={cfgErr.endpointMissing}
          onRetry={() => configsQuery.refetch()}
        />
      ) : configsQuery.isLoading ? (
        <Skeleton className="h-72 w-full" />
      ) : (
        <div className="space-y-5">
          {limitsDraft ? (
            <Card>
              <CardHeader className="flex flex-col gap-3 sm:flex-row sm:items-center sm:justify-between">
                <div>
                  <CardTitle className="flex items-center gap-2 text-base">
                    <ShieldCheck className="h-4 w-4 text-[#0E4B30]" />
                    Global Wallet Top-Up Limits &amp; Policy
                  </CardTitle>
                  <p className="mt-1 text-xs text-[#737B75]">
                    Server-enforced boundaries applied across all wallet top-up providers in the Flutter app.
                  </p>
                </div>
                <Button
                  size="sm"
                  loading={saveLimitsMutation.isPending}
                  onClick={() => saveLimitsMutation.mutate(limitsDraft)}
                >
                  <Save className="h-3.5 w-3.5" />
                  Save Limits
                </Button>
              </CardHeader>
              <CardContent className="grid grid-cols-1 gap-4 sm:grid-cols-4">
                <div>
                  <label className="mb-1 block text-xs font-semibold">Currency</label>
                  <Input
                    value={limitsDraft.currency}
                    onChange={(e) =>
                      setLimitsDraft({ ...limitsDraft, currency: e.target.value })
                    }
                  />
                </div>
                <div>
                  <label className="mb-1 block text-xs font-semibold">
                    Global Min Top-Up (ETB)
                  </label>
                  <Input
                    type="number"
                    min={1}
                    value={limitsDraft.minTopUpEtb}
                    onChange={(e) =>
                      setLimitsDraft({
                        ...limitsDraft,
                        minTopUpEtb: Number(e.target.value),
                      })
                    }
                  />
                </div>
                <div>
                  <label className="mb-1 block text-xs font-semibold">
                    Global Max Top-Up (ETB)
                  </label>
                  <Input
                    type="number"
                    min={1}
                    value={limitsDraft.maxTopUpEtb}
                    onChange={(e) =>
                      setLimitsDraft({
                        ...limitsDraft,
                        maxTopUpEtb: Number(e.target.value),
                      })
                    }
                  />
                </div>
                <div className="flex items-center justify-between rounded-xl border border-[#E5E9E5] bg-[#F8F9F7] px-3 py-2.5">
                  <div>
                    <p className="text-xs font-semibold text-[#202820]">
                      Telebirr Master
                    </p>
                    <p className="text-[11px] text-[#737B75]">Allow Telebirr top-ups</p>
                  </div>
                  <Switch
                    checked={limitsDraft.telebirrEnabled}
                    onCheckedChange={(v) =>
                      setLimitsDraft({ ...limitsDraft, telebirrEnabled: v })
                    }
                  />
                </div>
              </CardContent>
            </Card>
          ) : null}

          {configs.length === 0 ? (
            <Card>
              <CardContent className="flex flex-col items-center justify-center py-12 text-center">
                <CreditCard className="mb-3 h-8 w-8 text-[#737B75]" />
                <p className="text-sm font-semibold text-[#202820]">
                  No wallet top-up payment methods configured
                </p>
                <p className="mt-1 max-w-md text-xs text-[#737B75]">
                  Add Telebirr, CBE Birr, Chapa, or bank transfer channels so registered users can fund their Shiromeda wallets.
                </p>
                <Button className="mt-4" onClick={openAddModal}>
                  <Plus className="h-4 w-4" />
                  Add Top-Up Method
                </Button>
              </CardContent>
            </Card>
          ) : (
            <div className="grid grid-cols-1 gap-4 lg:grid-cols-2">
              {configs.map((cfg) => (
                <Card
                  key={cfg.id}
                  className={
                    cfg.enabled
                      ? "border-[#E5E9E5]"
                      : "border-[#E5E9E5] opacity-80"
                  }
                >
                  <CardContent className="space-y-4 p-5">
                    <div className="flex items-start justify-between gap-3">
                      <div className="space-y-1">
                        <div className="flex flex-wrap items-center gap-2">
                          <h3 className="text-sm font-semibold text-[#202820]">
                            {cfg.name}
                          </h3>
                          <Badge tone="neutral">{cfg.code}</Badge>
                          <Badge
                            tone={
                              cfg.environment === "production"
                                ? "green"
                                : "gold"
                            }
                          >
                            {cfg.environment}
                          </Badge>
                        </div>
                        {cfg.description ? (
                          <p className="text-xs text-[#737B75]">{cfg.description}</p>
                        ) : null}
                      </div>

                      <div className="flex items-center gap-2">
                        <span className="text-[11px] font-medium text-[#737B75]">
                          {cfg.enabled ? "Active" : "Disabled"}
                        </span>
                        <Switch
                          checked={cfg.enabled}
                          onCheckedChange={(checked) =>
                            toggleEnabledMutation.mutate({
                              id: cfg.id,
                              enabled: checked,
                            })
                          }
                        />
                      </div>
                    </div>

                    <div className="grid grid-cols-1 gap-3 rounded-xl border border-[#0E4B30]/20 bg-[#EBF3EE]/55 p-3 text-xs sm:grid-cols-2">
                      <div>
                        <p className="text-[11px] text-[#737B75]">Owner Name</p>
                        <p className="font-semibold text-[#202820]">
                          {cfg.accountName || "Not set"}
                        </p>
                      </div>
                      <div className="flex items-center justify-between gap-2">
                        <div>
                          <p className="text-[11px] text-[#737B75]">
                            Pay-To Number / Account
                          </p>
                          <p className="font-mono font-bold text-[#0E4B30]">
                            {cfg.accountNumber ||
                              cfg.shortCode ||
                              cfg.merchantId ||
                              "Not set"}
                          </p>
                        </div>
                        {(cfg.accountNumber || cfg.shortCode) ? (
                          <Button
                            size="sm"
                            variant="secondary"
                            onClick={() => {
                              const val = cfg.accountNumber || cfg.shortCode || "";
                              navigator.clipboard?.writeText(val);
                              notify({
                                title: `Copied ${val}`,
                                variant: "success",
                              });
                            }}
                          >
                            <Copy className="h-3.5 w-3.5" />
                          </Button>
                        ) : null}
                      </div>
                    </div>

                    <div className="grid grid-cols-2 gap-3 rounded-xl border border-[#E9ECE9] bg-[#F8F9F7] p-3 text-xs">
                      <div>
                        <p className="text-[11px] text-[#737B75]">Min – Max</p>
                        <p className="font-semibold text-[#202820]">
                          {formatEtb(cfg.minAmountEtb)} – {formatEtb(cfg.maxAmountEtb)}
                        </p>
                      </div>
                      <div>
                        <p className="text-[11px] text-[#737B75]">Gateway Fee</p>
                        <p className="font-semibold text-[#202820]">
                          {cfg.feePercent > 0 || cfg.flatFeeEtb > 0
                            ? `${cfg.feePercent}% + ${formatEtb(cfg.flatFeeEtb)}`
                            : "Free (0 ETB)"}
                        </p>
                      </div>
                    </div>

                    <div className="flex flex-wrap items-center justify-between gap-2 text-xs">
                      <div className="flex flex-wrap items-center gap-1.5">
                        <KeyRound className="h-3.5 w-3.5 text-[#D99B26]" />
                        <span className="text-[#737B75]">API Secret:</span>
                        <span className="font-mono font-medium text-[#202820]">
                          {cfg.hasSecret
                            ? `Encrypted (${cfg.secretKeyHint ?? "configured"})`
                            : "Not configured"}
                        </span>
                      </div>
                      <div className="flex items-center gap-2">
                        <Button
                          size="sm"
                          variant="outline"
                          onClick={() => {
                            setForm(toFormState(cfg));
                            setFormOpen(true);
                          }}
                        >
                          <Settings2 className="h-3.5 w-3.5" />
                          Configure
                        </Button>
                        <Button
                          size="sm"
                          variant="secondary"
                          onClick={() => setDeleteTarget(cfg)}
                        >
                          <Trash2 className="h-3.5 w-3.5 text-[#D64545]" />
                        </Button>
                      </div>
                    </div>
                  </CardContent>
                </Card>
              ))}
            </div>
          )}
        </div>
      )}

      {/* Inspect Ledger Payload Dialog */}
      <Dialog
        open={Boolean(inspectItem)}
        onOpenChange={(o) => !o && setInspectItem(null)}
      >
        <DialogContent
          title="Sanitized Provider Diagnostics"
          description="Sensitive gateway secrets and tokens are stripped server-side."
        >
          {inspectItem ? (
            <div className="space-y-3 text-xs">
              <div className="rounded-xl border border-[#E9ECE9] bg-[#F8F9F7] p-3">
                <p><strong>Transaction:</strong> {inspectItem.id}</p>
                <p><strong>Gateway:</strong> {inspectItem.paymentMethod}</p>
                <p><strong>Reference:</strong> {inspectItem.providerReference ?? "N/A"}</p>
                <p><strong>Amount:</strong> {formatEtb(inspectItem.amountEtb)}</p>
              </div>
              <pre className="max-h-60 overflow-auto rounded-xl border border-[#E5E9E5] bg-white p-3 text-[11px] text-[#202820]">
                {inspectItem.safeProviderPayload
                  ? JSON.stringify(inspectItem.safeProviderPayload, null, 2)
                  : "No diagnostic payload recorded for this transaction."}
              </pre>
            </div>
          ) : null}
        </DialogContent>
      </Dialog>

      {/* Add / Configure Wallet Top-Up Method Dialog */}
      <Dialog
        open={formOpen}
        onOpenChange={(o) => {
          setFormOpen(o);
          if (!o) setForm(EMPTY_FORM);
        }}
      >
        <DialogContent
          title={form.id ? `Configure ${form.name}` : "Add Wallet Top-Up Method"}
          description="Enter the payment method name, owner name, and pay-to number shown to users in the app."
          className="max-w-xl"
        >
          <form
            className="max-h-[75vh] space-y-4 overflow-y-auto pr-1"
            onSubmit={(e) => {
              e.preventDefault();
              saveConfigMutation.mutate(form);
            }}
          >
            <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
              <div>
                <label className="mb-1 block text-xs font-semibold">
                  Payment Method Name *
                </label>
                <Input
                  required
                  placeholder="e.g. Telebirr, CBE Birr"
                  value={form.name}
                  onChange={(e) => setForm({ ...form, name: e.target.value })}
                />
              </div>
              <div>
                <label className="mb-1 block text-xs font-semibold">
                  Payment Type
                </label>
                <Select
                  value={form.providerType}
                  onChange={(e) =>
                    setForm({
                      ...form,
                      providerType: e.target.value as
                        | "mobile_money"
                        | "gateway"
                        | "bank_transfer",
                    })
                  }
                >
                  <option value="mobile_money">Mobile Money (Telebirr / CBE Birr)</option>
                  <option value="bank_transfer">Bank Transfer</option>
                  <option value="gateway">Online Payment Gateway</option>
                </Select>
              </div>
            </div>

            <div className="grid grid-cols-1 gap-3 rounded-xl border border-[#0E4B30]/20 bg-[#EBF3EE]/45 p-3 sm:grid-cols-2">
              <div>
                <label className="mb-1 block text-xs font-semibold text-[#0E4B30]">
                  Owner / Receiver Name *
                </label>
                <Input
                  required
                  placeholder="e.g. Mebrat"
                  value={form.accountName}
                  onChange={(e) => setForm({ ...form, accountName: e.target.value })}
                />
              </div>
              <div>
                <label className="mb-1 block text-xs font-semibold text-[#0E4B30]">
                  Pay-To Phone / Account Number *
                </label>
                <Input
                  required
                  placeholder="e.g. 0926485089"
                  value={form.accountNumber}
                  onChange={(e) =>
                    setForm({ ...form, accountNumber: e.target.value })
                  }
                />
              </div>
            </div>

            <div className="grid grid-cols-2 gap-3">
              <div>
                <label className="mb-1 block text-xs font-semibold">Min Amount (ETB)</label>
                <Input
                  type="number"
                  min={1}
                  required
                  value={form.minAmountEtb}
                  onChange={(e) =>
                    setForm({ ...form, minAmountEtb: e.target.value })
                  }
                />
              </div>
              <div>
                <label className="mb-1 block text-xs font-semibold">Max Amount (ETB)</label>
                <Input
                  type="number"
                  min={1}
                  required
                  value={form.maxAmountEtb}
                  onChange={(e) =>
                    setForm({ ...form, maxAmountEtb: e.target.value })
                  }
                />
              </div>
            </div>

            <div>
              <label className="mb-1 block text-xs font-semibold">
                Instructions Shown to User (Optional)
              </label>
              <textarea
                rows={2}
                placeholder="Auto-filled cleanly if left blank (e.g. Send to 0926485089 (Owner: Mebrat) and upload screenshot)"
                value={form.instructions}
                onChange={(e) => setForm({ ...form, instructions: e.target.value })}
                className="w-full rounded-xl border border-[#E5E9E5] bg-[#F7F8F6] px-3 py-2 text-xs text-[#202820] outline-none focus:border-[#0E4B30] focus:bg-white"
              />
            </div>

            <div className="flex items-center justify-between rounded-xl border border-[#E5E9E5] bg-[#F8F9F7] px-3 py-2.5">
              <div>
                <p className="text-xs font-semibold text-[#202820]">
                  Show in User Mobile App
                </p>
                <p className="text-[11px] text-[#737B75]">
                  When enabled, users can copy this number, pay, and upload screenshots immediately.
                </p>
              </div>
              <Switch
                checked={form.enabled}
                onCheckedChange={(v) => setForm({ ...form, enabled: v })}
              />
            </div>

            <details className="rounded-xl border border-[#E5E9E5] bg-[#F8F9F7] p-3 text-xs">
              <summary className="cursor-pointer font-semibold text-[#0E4B30]">
                Advanced Gateway Settings (Optional)
              </summary>
              <div className="mt-3 space-y-3">
                <div className="grid grid-cols-1 gap-3 sm:grid-cols-3">
                  <div>
                    <label className="mb-1 block text-xs font-semibold">
                      Provider Code
                    </label>
                    <Input
                      disabled={Boolean(form.id)}
                      placeholder="Auto from name"
                      value={form.code}
                      onChange={(e) => setForm({ ...form, code: e.target.value })}
                    />
                  </div>
                  <div>
                    <label className="mb-1 block text-xs font-semibold">
                      Environment
                    </label>
                    <Select
                      value={form.environment}
                      onChange={(e) =>
                        setForm({
                          ...form,
                          environment: e.target.value as "sandbox" | "production",
                        })
                      }
                    >
                      <option value="production">Production / Live</option>
                      <option value="sandbox">Sandbox / Testing</option>
                    </Select>
                  </div>
                  <div>
                    <label className="mb-1 block text-xs font-semibold">Sort Order</label>
                    <Input
                      type="number"
                      min={0}
                      value={form.sortOrder}
                      onChange={(e) => setForm({ ...form, sortOrder: e.target.value })}
                    />
                  </div>
                </div>

                <div>
                  <label className="mb-1 block text-xs font-semibold">Subtitle</label>
                  <Input
                    placeholder="Optional subtitle under method name"
                    value={form.description}
                    onChange={(e) => setForm({ ...form, description: e.target.value })}
                  />
                </div>

                <div className="grid grid-cols-3 gap-3">
                  <div>
                    <label className="mb-1 block text-xs font-semibold">Fee (%)</label>
                    <Input
                      type="number"
                      min={0}
                      step="0.01"
                      value={form.feePercent}
                      onChange={(e) => setForm({ ...form, feePercent: e.target.value })}
                    />
                  </div>
                  <div>
                    <label className="mb-1 block text-xs font-semibold">
                      Flat Fee (ETB)
                    </label>
                    <Input
                      type="number"
                      min={0}
                      step="0.01"
                      value={form.flatFeeEtb}
                      onChange={(e) => setForm({ ...form, flatFeeEtb: e.target.value })}
                    />
                  </div>
                  <div>
                    <label className="mb-1 block text-xs font-semibold">Short Code</label>
                    <Input
                      placeholder="Optional"
                      value={form.shortCode}
                      onChange={(e) => setForm({ ...form, shortCode: e.target.value })}
                    />
                  </div>
                </div>

                <div>
                  <label className="mb-1 block text-xs font-semibold">
                    Quick Preset Amounts (ETB)
                  </label>
                  <Input
                    placeholder="50, 100, 200, 500, 1000"
                    value={form.presetAmountsText}
                    onChange={(e) =>
                      setForm({ ...form, presetAmountsText: e.target.value })
                    }
                  />
                </div>

                <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
                  <div>
                    <label className="mb-1 block text-xs font-semibold">
                      Merchant / App ID
                    </label>
                    <Input
                      value={form.merchantId}
                      onChange={(e) => setForm({ ...form, merchantId: e.target.value })}
                    />
                  </div>
                  <div>
                    <label className="mb-1 block text-xs font-semibold">
                      API Secret {form.id ? "(keep blank if unchanged)" : ""}
                    </label>
                    <Input
                      type="password"
                      autoComplete="new-password"
                      value={form.apiSecret}
                      onChange={(e) => setForm({ ...form, apiSecret: e.target.value })}
                    />
                  </div>
                  <div>
                    <label className="mb-1 block text-xs font-semibold">
                      Checkout Base URL
                    </label>
                    <Input
                      value={form.checkoutBaseUrl}
                      onChange={(e) =>
                        setForm({ ...form, checkoutBaseUrl: e.target.value })
                      }
                    />
                  </div>
                  <div>
                    <label className="mb-1 block text-xs font-semibold">
                      Callback URL
                    </label>
                    <Input
                      value={form.callbackUrl}
                      onChange={(e) => setForm({ ...form, callbackUrl: e.target.value })}
                    />
                  </div>
                </div>
              </div>
            </details>

            <div className="flex justify-end gap-2 pt-2">
              <Button
                type="button"
                variant="secondary"
                onClick={() => setFormOpen(false)}
              >
                Cancel
              </Button>
              <Button type="submit" loading={saveConfigMutation.isPending}>
                <Save className="h-4 w-4" />
                {form.id ? "Save Payment Method" : "Add Payment Method"}
              </Button>
            </div>
          </form>
        </DialogContent>
      </Dialog>

      {/* Payment Receipt Verification Review Dialog */}
      <VerificationReviewDialog
        requestId={reviewRequestId}
        onClose={() => setReviewRequestId(null)}
      />

      {/* Delete Confirmation Dialog */}
      <Dialog
        open={Boolean(deleteTarget)}
        onOpenChange={(o) => !o && setDeleteTarget(null)}
      >
        <DialogContent
          title="Delete Top-Up Payment Method?"
          description="Existing historical ledger records remain intact, but users will no longer see this option."
        >
          {deleteTarget ? (
            <div className="space-y-4">
              <p className="text-xs text-[#202820]">
                Remove <strong>{deleteTarget.name}</strong> ({deleteTarget.code}) from
                wallet top-up methods?
              </p>
              <div className="flex justify-end gap-2">
                <Button
                  variant="secondary"
                  onClick={() => setDeleteTarget(null)}
                >
                  Cancel
                </Button>
                <Button
                  variant="danger"
                  loading={deleteConfigMutation.isPending}
                  onClick={() => deleteConfigMutation.mutate(deleteTarget.id)}
                >
                  Delete Method
                </Button>
              </div>
            </div>
          ) : null}
        </DialogContent>
      </Dialog>
    </div>
  );
}

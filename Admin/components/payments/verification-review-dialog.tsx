"use client";

import * as React from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import {
  AlertTriangle,
  CheckCircle2,
  ExternalLink,
  FileWarning,
  HelpCircle,
  ShieldAlert,
  XCircle,
  ZoomIn,
  ZoomOut,
} from "lucide-react";
import { adminApiFetch, AdminApiError } from "@/lib/api/client";
import { formatDateTime, formatEtb } from "@/lib/utilities/format";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import { Dialog, DialogContent } from "@/components/ui/dialog";
import { Input } from "@/components/ui/input";
import { Skeleton } from "@/components/ui/skeleton";
import { useToast } from "@/components/ui/toast";
import type { TopUpVerificationDetail } from "@/types/admin";

function verificationBadgeTone(status: string) {
  switch (status) {
    case "APPROVED":
      return "green" as const;
    case "REJECTED":
    case "DUPLICATE_DETECTED":
      return "red" as const;
    case "SUSPICIOUS":
    case "OCR_FAILED":
      return "gold" as const;
    case "PENDING_REVIEW":
    case "UNDER_REVIEW":
    case "UPLOADED":
    case "OCR_PROCESSING":
      return "blue" as const;
    default:
      return "gray" as const;
  }
}

export function VerificationReviewDialog({
  requestId,
  onClose,
}: {
  requestId: string | null;
  onClose: () => void;
}) {
  const { notify } = useToast();
  const queryClient = useQueryClient();

  const [zoomed, setZoomed] = React.useState(false);
  const [adminNote, setAdminNote] = React.useState("");
  const [rejectionReason, setRejectionReason] = React.useState("");
  const [allowDuplicateException, setAllowDuplicateException] =
    React.useState(false);
  const [confirmAction, setConfirmAction] = React.useState<
    "approve" | "reject" | null
  >(null);

  const detailQuery = useQuery({
    queryKey: ["admin-topup-verification-detail", requestId],
    enabled: Boolean(requestId),
    queryFn: () =>
      adminApiFetch<TopUpVerificationDetail>(
        `/api/admin/payments/verifications/${requestId}`
      ),
  });

  React.useEffect(() => {
    setZoomed(false);
    setAdminNote("");
    setRejectionReason("");
    setAllowDuplicateException(false);
    setConfirmAction(null);
  }, [requestId]);

  const actionMutation = useMutation({
    mutationFn: (payload: {
      action:
        | "approve"
        | "reject"
        | "request_info"
        | "mark_suspicious"
        | "escalate";
      note?: string;
      rejectionReason?: string;
      allowDuplicateException?: boolean;
    }) =>
      adminApiFetch(`/api/admin/payments/verifications/${requestId}/action`, {
        method: "POST",
        body: JSON.stringify(payload),
      }),
    onSuccess: (_, vars) => {
      notify({
        title: `Request ${vars.action.replace("_", " ")} succeeded`,
        description:
          vars.action === "approve"
            ? "Wallet credited atomically and user notified."
            : "Verification status updated and recorded in audit log.",
        variant: "success",
      });
      setConfirmAction(null);
      queryClient.invalidateQueries({ queryKey: ["admin-topup-verifications"] });
      queryClient.invalidateQueries({
        queryKey: ["admin-topup-verification-detail", requestId],
      });
      queryClient.invalidateQueries({ queryKey: ["admin-payments"] });
    },
    onError: (err) => {
      notify({
        title: "Verification action blocked",
        description: err instanceof AdminApiError ? err.message : "Action failed",
        variant: "error",
      });
    },
  });

  const detail = detailQuery.data;
  const isFinalized =
    detail?.verificationStatus === "APPROVED" ||
    detail?.verificationStatus === "CANCELLED";

  return (
    <Dialog open={Boolean(requestId)} onOpenChange={(o) => !o && onClose()}>
      <DialogContent
        title={detail ? `Verify Top-Up ${detail.id}` : "Top-Up Receipt Verification"}
        description="OCR output is assistive only. Confirm funds against your provider settlement before crediting."
        className="max-w-5xl"
      >
        {detailQuery.isLoading || !detail ? (
          <Skeleton className="h-96 w-full" />
        ) : (
          <div className="max-h-[80vh] space-y-5 overflow-y-auto pr-1">
            {/* Fraud & Duplicate Signals Banner */}
            {(detail.duplicateSignals.length > 0 ||
              detail.suspiciousSignals.length > 0) && (
              <div className="rounded-xl border border-[#D64545]/30 bg-[#D64545]/8 p-3 text-xs text-[#8D2424]">
                <div className="flex items-center gap-2 font-semibold">
                  <ShieldAlert className="h-4 w-4 text-[#D64545]" />
                  Security &amp; Duplicate Detection Signals
                </div>
                <div className="mt-2 flex flex-wrap gap-1.5">
                  {detail.duplicateSignals.map((sig) => (
                    <Badge key={sig} tone="red">
                      {sig}
                    </Badge>
                  ))}
                  {detail.suspiciousSignals.map((sig) => (
                    <Badge key={sig} tone="gold">
                      {sig}
                    </Badge>
                  ))}
                </div>
              </div>
            )}

            <div className="grid grid-cols-1 gap-5 lg:grid-cols-2">
              {/* Left: Private Receipt Viewer */}
              <div className="space-y-3 rounded-xl border border-[#E5E9E5] bg-[#F8F9F7] p-3">
                <div className="flex items-center justify-between">
                  <span className="text-xs font-semibold text-[#202820]">
                    Private Receipt Preview
                  </span>
                  {detail.receiptPreviewUrl ? (
                    <div className="flex items-center gap-1.5">
                      <Button
                        size="sm"
                        variant="secondary"
                        onClick={() => setZoomed((z) => !z)}
                      >
                        {zoomed ? (
                          <ZoomOut className="h-3.5 w-3.5" />
                        ) : (
                          <ZoomIn className="h-3.5 w-3.5" />
                        )}
                      </Button>
                      <a
                        href={detail.receiptPreviewUrl}
                        target="_blank"
                        rel="noreferrer"
                        className="inline-flex items-center gap-1 rounded-lg border border-[#E5E9E5] bg-white px-2.5 py-1 text-[11px] font-medium text-[#0E4B30] hover:bg-[#F7F8F6]"
                      >
                        <ExternalLink className="h-3 w-3" />
                        Open Original
                      </a>
                    </div>
                  ) : null}
                </div>

                {detail.receiptPreviewUrl ? (
                  detail.receiptMimeType === "application/pdf" ? (
                    <div className="flex h-64 flex-col items-center justify-center rounded-xl border border-dashed border-[#E5E9E5] bg-white p-4 text-center text-xs">
                      <FileWarning className="mb-2 h-8 w-8 text-[#D99B26]" />
                      <p className="font-medium text-[#202820]">PDF Receipt Uploaded</p>
                      <p className="mt-1 text-[#737B75]">
                        Open the authenticated receipt stream above to inspect the PDF.
                      </p>
                    </div>
                  ) : (
                    <div className="overflow-auto rounded-xl border border-[#E5E9E5] bg-white p-2">
                      {/* eslint-disable-next-line @next/next/no-img-element */}
                      <img
                        src={detail.receiptPreviewUrl}
                        alt="Uploaded payment receipt"
                        className={
                          zoomed
                            ? "w-[160%] max-w-none rounded-lg"
                            : "max-h-96 w-full rounded-lg object-contain"
                        }
                      />
                    </div>
                  )
                ) : (
                  <p className="py-12 text-center text-xs text-[#737B75]">
                    No receipt file attached.
                  </p>
                )}

                {detail.ocrRawText ? (
                  <details className="rounded-lg border border-[#E5E9E5] bg-white p-2.5 text-[11px]">
                    <summary className="cursor-pointer font-semibold text-[#0E4B30]">
                      Raw OCR Transcript ({detail.ocrEngine ?? "tesseract.js"})
                    </summary>
                    <pre className="mt-2 max-h-40 overflow-auto whitespace-pre-wrap text-[11px] text-[#737B75]">
                      {detail.ocrRawText}
                    </pre>
                  </details>
                ) : null}
              </div>

              {/* Right: Extracted vs Submitted & User Finance Summary */}
              <div className="space-y-4">
                <div className="rounded-xl border border-[#E5E9E5] bg-white p-4 text-xs">
                  <div className="mb-3 flex items-center justify-between">
                    <span className="font-semibold text-[#202820]">
                      Payment Comparison
                    </span>
                    <Badge tone={verificationBadgeTone(detail.verificationStatus)}>
                      {detail.verificationStatus}
                    </Badge>
                  </div>

                  <dl className="grid grid-cols-2 gap-x-4 gap-y-2.5">
                    <div>
                      <dt className="text-[11px] text-[#737B75]">User</dt>
                      <dd className="font-semibold text-[#202820]">
                        {detail.userName} ({detail.userEmail})
                      </dd>
                    </div>
                    <div>
                      <dt className="text-[11px] text-[#737B75]">Current Wallet</dt>
                      <dd className="font-semibold text-[#0E4B30]">
                        {formatEtb(detail.userWalletBalanceEtb)}
                      </dd>
                    </div>
                    <div>
                      <dt className="text-[11px] text-[#737B75]">Requested Amount</dt>
                      <dd className="font-bold text-[#0E4B30]">
                        {formatEtb(detail.requestedAmount)}
                      </dd>
                    </div>
                    <div>
                      <dt className="text-[11px] text-[#737B75]">OCR Extracted Amount</dt>
                      <dd className="font-semibold">
                        {detail.extractedAmount !== null &&
                        detail.extractedAmount !== undefined
                          ? formatEtb(detail.extractedAmount)
                          : "Not detected"}
                      </dd>
                    </div>
                    <div>
                      <dt className="text-[11px] text-[#737B75]">Provider</dt>
                      <dd className="font-medium">
                        {detail.providerName} ({detail.paymentProvider})
                      </dd>
                    </div>
                    <div>
                      <dt className="text-[11px] text-[#737B75]">OCR Confidence</dt>
                      <dd className="font-semibold">
                        {detail.ocrConfidence.toFixed(0)}% ({detail.ocrStatus})
                      </dd>
                    </div>
                    <div>
                      <dt className="text-[11px] text-[#737B75]">Confirmed Tx Ref</dt>
                      <dd className="font-mono font-semibold text-[#0E4B30]">
                        {detail.transactionReference ?? "—"}
                      </dd>
                    </div>
                    <div>
                      <dt className="text-[11px] text-[#737B75]">Payment Date / Time</dt>
                      <dd>
                        {detail.transactionDate ?? "—"}{" "}
                        {detail.transactionTime ? `· ${detail.transactionTime}` : ""}
                      </dd>
                    </div>
                    <div>
                      <dt className="text-[11px] text-[#737B75]">Sender Details</dt>
                      <dd>
                        {[detail.senderName, detail.senderPhone]
                          .filter(Boolean)
                          .join(" · ") || "—"}
                      </dd>
                    </div>
                    <div>
                      <dt className="text-[11px] text-[#737B75]">Receiver / Merchant</dt>
                      <dd>
                        {[detail.receiverName, detail.receiverIdentifier]
                          .filter(Boolean)
                          .join(" · ") || "—"}
                      </dd>
                    </div>
                  </dl>

                  {detail.receiptFileHash ? (
                    <p className="mt-3 truncate border-t border-[#E9ECE9] pt-2 font-mono text-[10.5px] text-[#737B75]">
                      SHA-256: {detail.receiptFileHash}
                    </p>
                  ) : null}
                </div>

                {/* Finance Controls */}
                {!isFinalized ? (
                  <div className="space-y-3 rounded-xl border border-[#E5E9E5] bg-[#F8F9F7] p-4 text-xs">
                    <p className="font-semibold text-[#202820]">
                      Finance Verification Action
                    </p>
                    <div>
                      <label className="mb-1 block text-[11px] font-semibold">
                        Verification / Investigation Note
                      </label>
                      <Input
                        placeholder="Add settlement reference checked or internal note..."
                        value={adminNote}
                        onChange={(e) => setAdminNote(e.target.value)}
                      />
                    </div>
                    <div>
                      <label className="mb-1 block text-[11px] font-semibold">
                        Rejection Reason (required if rejecting)
                      </label>
                      <Input
                        placeholder="e.g. Transaction ID not found in Telebirr merchant portal"
                        value={rejectionReason}
                        onChange={(e) => setRejectionReason(e.target.value)}
                      />
                    </div>

                    {detail.verificationStatus === "DUPLICATE_DETECTED" ? (
                      <label className="flex items-start gap-2 rounded-lg border border-[#D99B26]/40 bg-[#FDF6E7] p-2.5 text-[11px]">
                        <input
                          type="checkbox"
                          checked={allowDuplicateException}
                          onChange={(e) =>
                            setAllowDuplicateException(e.target.checked)
                          }
                          className="mt-0.5"
                        />
                        <span>
                          Documented exception override: I confirmed this payment was
                          never credited to any wallet and recorded the audit reason above.
                        </span>
                      </label>
                    ) : null}

                    {confirmAction === "approve" ? (
                      <div className="rounded-xl border border-[#0E4B30]/30 bg-white p-3">
                        <p className="font-semibold text-[#0E4B30]">
                          Confirm wallet credit of {formatEtb(detail.requestedAmount)} to{" "}
                          {detail.userName}?
                        </p>
                        <div className="mt-2.5 flex gap-2">
                          <Button
                            size="sm"
                            loading={actionMutation.isPending}
                            onClick={() =>
                              actionMutation.mutate({
                                action: "approve",
                                note: adminNote,
                                allowDuplicateException,
                              })
                            }
                          >
                            Yes, Credit Wallet
                          </Button>
                          <Button
                            size="sm"
                            variant="secondary"
                            onClick={() => setConfirmAction(null)}
                          >
                            Cancel
                          </Button>
                        </div>
                      </div>
                    ) : confirmAction === "reject" ? (
                      <div className="rounded-xl border border-[#D64545]/30 bg-white p-3">
                        <p className="font-semibold text-[#B42B2B]">
                          Reject this top-up request? Wallet will NOT be credited.
                        </p>
                        <div className="mt-2.5 flex gap-2">
                          <Button
                            size="sm"
                            variant="danger"
                            loading={actionMutation.isPending}
                            onClick={() =>
                              actionMutation.mutate({
                                action: "reject",
                                note: adminNote,
                                rejectionReason,
                              })
                            }
                          >
                            Confirm Rejection
                          </Button>
                          <Button
                            size="sm"
                            variant="secondary"
                            onClick={() => setConfirmAction(null)}
                          >
                            Cancel
                          </Button>
                        </div>
                      </div>
                    ) : (
                      <div className="flex flex-wrap gap-2 pt-1">
                        <Button
                          size="sm"
                          onClick={() => setConfirmAction("approve")}
                        >
                          <CheckCircle2 className="h-3.5 w-3.5" />
                          Approve Payment
                        </Button>
                        <Button
                          size="sm"
                          variant="danger"
                          onClick={() => setConfirmAction("reject")}
                        >
                          <XCircle className="h-3.5 w-3.5" />
                          Reject
                        </Button>
                        <Button
                          size="sm"
                          variant="outline"
                          loading={actionMutation.isPending}
                          onClick={() =>
                            actionMutation.mutate({
                              action: "request_info",
                              note:
                                adminNote ||
                                "Please re-upload a clearer screenshot showing the transaction reference.",
                            })
                          }
                        >
                          <HelpCircle className="h-3.5 w-3.5" />
                          Request Info
                        </Button>
                        <Button
                          size="sm"
                          variant="secondary"
                          loading={actionMutation.isPending}
                          onClick={() =>
                            actionMutation.mutate({
                              action: "mark_suspicious",
                              note: adminNote || "Flagged for finance investigation",
                            })
                          }
                        >
                          <AlertTriangle className="h-3.5 w-3.5 text-[#D99B26]" />
                          Suspicious
                        </Button>
                      </div>
                    )}
                  </div>
                ) : (
                  <div className="rounded-xl border border-[#218653]/30 bg-[#EAF5EF] p-3 text-xs text-[#0E4B30]">
                    <strong>Finalized:</strong> Status is{" "}
                    <strong>{detail.verificationStatus}</strong>
                    {detail.walletTransactionId
                      ? ` · Ledger ID: ${detail.walletTransactionId}`
                      : ""}
                    {detail.approvedAt
                      ? ` · ${formatDateTime(detail.approvedAt)}`
                      : ""}
                  </div>
                )}

                {/* Audit Timeline */}
                <div className="rounded-xl border border-[#E5E9E5] bg-white p-3 text-xs">
                  <p className="mb-2 font-semibold text-[#202820]">
                    Verification Audit Trail
                  </p>
                  <div className="max-h-40 space-y-2 overflow-y-auto">
                    {detail.auditLogs.map((log) => (
                      <div
                        key={log.id}
                        className="border-b border-[#E9ECE9] pb-1.5 last:border-none"
                      >
                        <div className="flex items-center justify-between text-[11px]">
                          <span className="font-semibold text-[#0E4B30]">
                            {log.action}
                          </span>
                          <span className="text-[#737B75]">
                            {formatDateTime(log.createdAt)}
                          </span>
                        </div>
                        {log.notes ? (
                          <p className="text-[11px] text-[#737B75]">{log.notes}</p>
                        ) : null}
                      </div>
                    ))}
                  </div>
                </div>
              </div>
            </div>
          </div>
        )}
      </DialogContent>
    </Dialog>
  );
}

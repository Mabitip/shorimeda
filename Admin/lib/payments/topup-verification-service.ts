import crypto from "node:crypto";
import { dbQuery, withDbTransaction } from "@/lib/db/pool";
import { recordAdminAuditLog } from "@/lib/db/audit";
import {
  fingerprintTransactionReference,
  normalizeTransactionReference,
} from "@/lib/payments/receipt-ocr";
import { notifyMarketplaceUser } from "@/lib/payments/user-notify";
import type { AdminUser } from "@/types/admin";

export type VerificationStatus =
  | "DRAFT"
  | "UPLOADED"
  | "OCR_PROCESSING"
  | "OCR_FAILED"
  | "PENDING_REVIEW"
  | "UNDER_REVIEW"
  | "APPROVED"
  | "REJECTED"
  | "DUPLICATE_DETECTED"
  | "SUSPICIOUS"
  | "CANCELLED"
  | "EXPIRED";

export interface DuplicateFraudEvaluation {
  hardDuplicate: boolean;
  duplicateSignals: string[];
  suspiciousSignals: string[];
  matchedRequestIds: string[];
}

/**
 * Multi-layer duplicate and fraud signal evaluator.
 * Hard blocks matching provider + normalized transaction IDs without revealing other users' PII.
 */
export async function evaluateDuplicateAndFraudSignals(params: {
  requestId: string;
  userId: string;
  provider: string;
  normalizedTxRef: string | null;
  fileHash: string | null;
  requestedAmount: number;
  extractedAmount: number | null;
  transactionDate: string | null;
  senderPhone: string | null;
  ocrConfidence: number;
}): Promise<DuplicateFraudEvaluation> {
  const duplicateSignals: string[] = [];
  const suspiciousSignals: string[] = [];
  const matchedRequestIds: string[] = [];
  let hardDuplicate = false;

  if (params.normalizedTxRef) {
    const [existingReq, existingPay, existingWallet] = await Promise.all([
      dbQuery<{ id: string; verification_status: string }>(
        `SELECT id, verification_status
         FROM wallet_topup_requests
         WHERE id <> $1
           AND payment_provider = $2
           AND normalized_transaction_reference = $3
           AND verification_status NOT IN ('CANCELLED', 'EXPIRED')
         LIMIT 5`,
        [params.requestId, params.provider, params.normalizedTxRef]
      ),
      dbQuery<{ id: string; status: string }>(
        `SELECT id, status
         FROM payment_transactions
         WHERE UPPER(REGEXP_REPLACE(provider_reference, '[^A-Za-z0-9]', '', 'g')) = $1
           AND status IN ('successful', 'pending')
         LIMIT 5`,
        [params.normalizedTxRef]
      ),
      dbQuery<{ id: string }>(
        `SELECT id
         FROM wallet_transactions
         WHERE provider_reference IS NOT NULL
           AND UPPER(REGEXP_REPLACE(provider_reference, '[^A-Za-z0-9]', '', 'g')) = $1
           AND status = 'successful'
         LIMIT 5`,
        [params.normalizedTxRef]
      ),
    ]);

    if (
      existingReq.rows.some((r) => r.verification_status !== "REJECTED") ||
      existingPay.rows.length > 0 ||
      existingWallet.rows.length > 0
    ) {
      hardDuplicate = true;
      duplicateSignals.push("DUPLICATE_TRANSACTION_REFERENCE");
      matchedRequestIds.push(...existingReq.rows.map((r) => r.id));
    } else if (existingReq.rows.length > 0) {
      suspiciousSignals.push("PREVIOUSLY_REJECTED_REFERENCE");
      matchedRequestIds.push(...existingReq.rows.map((r) => r.id));
    }
  } else {
    suspiciousSignals.push("MISSING_TRANSACTION_REFERENCE");
  }

  if (params.fileHash) {
    const hashMatches = await dbQuery<{ id: string; user_id: string }>(
      `SELECT id, user_id
       FROM wallet_topup_requests
       WHERE id <> $1 AND receipt_file_hash = $2 AND verification_status <> 'CANCELLED'
       LIMIT 5`,
      [params.requestId, params.fileHash]
    );
    if (hashMatches.rows.length > 0) {
      suspiciousSignals.push("IDENTICAL_RECEIPT_FILE_HASH");
      if (hashMatches.rows.some((r) => r.user_id !== params.userId)) {
        hardDuplicate = true;
        duplicateSignals.push("CROSS_USER_IDENTICAL_RECEIPT");
      }
      matchedRequestIds.push(...hashMatches.rows.map((r) => r.id));
    }
  }

  if (
    params.extractedAmount !== null &&
    Math.abs(params.requestedAmount - params.extractedAmount) > 1
  ) {
    suspiciousSignals.push("AMOUNT_MISMATCH_WITH_OCR");
  }

  if (params.ocrConfidence < 65) {
    suspiciousSignals.push("LOW_OCR_CONFIDENCE");
  }

  if (params.transactionDate) {
    const similarRes = await dbQuery<{ id: string }>(
      `SELECT id FROM wallet_topup_requests
       WHERE id <> $1
         AND payment_provider = $2
         AND requested_amount = $3
         AND transaction_date = $4
         AND verification_status IN ('APPROVED', 'PENDING_REVIEW', 'UNDER_REVIEW')
       LIMIT 3`,
      [
        params.requestId,
        params.provider,
        params.requestedAmount,
        params.transactionDate,
      ]
    );
    if (similarRes.rows.length > 0) {
      suspiciousSignals.push("SIMILAR_AMOUNT_AND_DATE");
    }
  }

  return {
    hardDuplicate,
    duplicateSignals: Array.from(new Set(duplicateSignals)),
    suspiciousSignals: Array.from(new Set(suspiciousSignals)),
    matchedRequestIds: Array.from(new Set(matchedRequestIds)),
  };
}

/**
 * User confirms extracted receipt details and submits for admin verification.
 * Locks the transaction reference & amount against post-submission user modification.
 */
export async function confirmTopUpSubmission(params: {
  requestId: string;
  userId: string;
  transactionReference: string;
  confirmedAmount?: number;
  senderName?: string | null;
  senderPhone?: string | null;
  transactionDate?: string | null;
}) {
  const existingRes = await dbQuery<{
    id: string;
    user_id: string;
    payment_provider: string;
    requested_amount: string;
    extracted_amount: string | null;
    receipt_file_hash: string | null;
    ocr_confidence: string | null;
    verification_status: VerificationStatus;
    locked_for_user_edit: boolean;
  }>(
    `SELECT id, user_id, payment_provider, requested_amount::text, extracted_amount::text,
            receipt_file_hash, ocr_confidence::text, verification_status, locked_for_user_edit
     FROM wallet_topup_requests
     WHERE id = $1 AND user_id = $2
     LIMIT 1`,
    [params.requestId, params.userId]
  );

  const req = existingRes.rows[0];
  if (!req) {
    return { status: 404, error: "Top-up request not found.", code: "NOT_FOUND" };
  }
  if (req.locked_for_user_edit) {
    return {
      status: 409,
      error: "Submitted top-up references and amounts cannot be modified. Submit a new request if needed.",
      code: "ALREADY_LOCKED",
    };
  }

  const normalizedRef = normalizeTransactionReference(params.transactionReference);
  if (!normalizedRef) {
    return {
      status: 400,
      error: "Please enter a valid transaction reference or receipt ID.",
      code: "MISSING_TRANSACTION_REFERENCE",
    };
  }

  const requestedAmount = Number(req.requested_amount);
  const extractedAmount = req.extracted_amount !== null ? Number(req.extracted_amount) : null;
  const txDate = params.transactionDate?.trim() || null;
  const evaluation = await evaluateDuplicateAndFraudSignals({
    requestId: req.id,
    userId: req.user_id,
    provider: req.payment_provider,
    normalizedTxRef: normalizedRef,
    fileHash: req.receipt_file_hash,
    requestedAmount,
    extractedAmount,
    transactionDate: txDate,
    senderPhone: params.senderPhone?.trim() || null,
    ocrConfidence: Number(req.ocr_confidence ?? 0),
  });

  if (
    params.confirmedAmount !== undefined &&
    Math.abs(params.confirmedAmount - requestedAmount) > 1
  ) {
    evaluation.suspiciousSignals.push("USER_AMOUNT_MODIFICATION_DETECTED");
  }

  const nextStatus: VerificationStatus = evaluation.hardDuplicate
    ? "DUPLICATE_DETECTED"
    : evaluation.suspiciousSignals.length > 0
      ? "SUSPICIOUS"
      : "PENDING_REVIEW";

  const fingerprint = fingerprintTransactionReference(
    req.payment_provider,
    normalizedRef
  );

  try {
    await dbQuery(
      `UPDATE wallet_topup_requests
       SET transaction_reference = $1,
           normalized_transaction_reference = $2,
           reference_fingerprint = $3,
           sender_name = COALESCE($4, sender_name),
           sender_phone = COALESCE($5, sender_phone),
           transaction_date = COALESCE($6, transaction_date),
           duplicate_signals = $7::jsonb,
           suspicious_signals = $8::jsonb,
           verification_status = $9,
           locked_for_user_edit = TRUE,
           rejection_reason = CASE WHEN $9 = 'DUPLICATE_DETECTED' THEN 'This payment reference has already been submitted or credited.' ELSE rejection_reason END,
           updated_at = NOW()
       WHERE id = $10 AND user_id = $11`,
      [
        params.transactionReference.trim(),
        normalizedRef,
        fingerprint,
        params.senderName?.trim() || null,
        params.senderPhone?.trim() || null,
        txDate,
        JSON.stringify(evaluation.duplicateSignals),
        JSON.stringify(evaluation.suspiciousSignals),
        nextStatus,
        req.id,
        req.user_id,
      ]
    );
  } catch (err: unknown) {
    const pgCode = (err as { code?: string })?.code;
    if (pgCode === "23505") {
      await dbQuery(
        `UPDATE wallet_topup_requests
         SET verification_status = 'DUPLICATE_DETECTED',
             duplicate_signals = '["DUPLICATE_TRANSACTION_REFERENCE"]'::jsonb,
             locked_for_user_edit = TRUE,
             rejection_reason = 'This payment reference has already been submitted or credited.',
             updated_at = NOW()
         WHERE id = $1`,
        [req.id]
      );
      await notifyMarketplaceUser({
        userId: req.user_id,
        type: "security_alert",
        title: "Duplicate transaction detected",
        body: "This payment reference cannot be submitted again. Please contact support if you need assistance.",
        targetType: "topup_request",
        targetId: req.id,
      });
      return {
        status: 409,
        error: "This transaction reference has already been submitted and cannot be used twice.",
        code: "DUPLICATE_TRANSACTION",
      };
    }
    throw err;
  }

  await dbQuery(
    `INSERT INTO payment_verification_audit_logs
       (id, payment_request_id, actor_type, actor_id, action, previous_status, new_status, notes, metadata)
     VALUES ($1, $2, 'user', $3, 'request.submitted', $4, $5, $6, $7::jsonb)`,
    [
      `pva-${crypto.randomUUID().slice(0, 10)}`,
      req.id,
      req.user_id,
      req.verification_status,
      nextStatus,
      evaluation.hardDuplicate
        ? "Blocked by duplicate reference detection"
        : "Submitted by user for finance verification",
      JSON.stringify(evaluation),
    ]
  );

  if (evaluation.hardDuplicate) {
    await notifyMarketplaceUser({
      userId: req.user_id,
      type: "security_alert",
      title: "Duplicate transaction detected",
      body: "This payment transaction reference has already been used and is held for security review.",
      targetType: "topup_request",
      targetId: req.id,
    });
    return {
      status: 409,
      error: "Duplicate payment reference detected. This transaction cannot credit another wallet.",
      code: "DUPLICATE_TRANSACTION",
    };
  }

  await notifyMarketplaceUser({
    userId: req.user_id,
    type: "wallet_topup_pending",
    title: "Top-up submitted for verification",
    body: `Your ${requestedAmount.toFixed(0)} ETB top-up request is now awaiting finance verification.`,
    targetType: "topup_request",
    targetId: req.id,
  });

  return {
    status: 200,
    data: {
      id: req.id,
      verificationStatus: nextStatus,
      suspiciousSignals: evaluation.suspiciousSignals,
    },
  };
}

/**
 * Concurrency-safe, atomic Finance Admin action processor.
 * Uses PostgreSQL row-level locking (`FOR UPDATE`) and unique ledger reference constraints
 * so concurrent admin clicks or duplicate references can never double-credit a wallet.
 */
export async function executeAdminVerificationAction(params: {
  requestId: string;
  action: "approve" | "reject" | "request_info" | "mark_suspicious" | "escalate";
  admin: AdminUser;
  note?: string;
  rejectionReason?: string;
  verificationMethod?: "manual_admin_review" | "provider_api" | "exception_override";
  allowDuplicateException?: boolean;
  ipAddress: string;
}) {
  const { requestId, action, admin, note, rejectionReason, ipAddress } = params;

  if (action === "reject" && !rejectionReason?.trim()) {
    return { status: 400, error: "A rejection reason is required." };
  }

  if (action === "approve") {
    const result = await withDbTransaction(async (client) => {
      const reqRes = await client.query<{
        id: string;
        user_id: string;
        payment_provider: string;
        provider_name: string;
        requested_amount: string;
        currency: string;
        transaction_reference: string | null;
        normalized_transaction_reference: string | null;
        verification_status: VerificationStatus;
        wallet_transaction_id: string | null;
        expires_at: string | null;
      }>(
        `SELECT id, user_id, payment_provider, provider_name, requested_amount::text, currency,
                transaction_reference, normalized_transaction_reference,
                verification_status, wallet_transaction_id, expires_at
         FROM wallet_topup_requests
         WHERE id = $1
         FOR UPDATE`,
        [requestId]
      );

      const req = reqRes.rows[0];
      if (!req) {
        return { status: 404, error: "Top-up verification request not found." };
      }

      if (req.verification_status === "APPROVED" || req.wallet_transaction_id) {
        return {
          status: 409,
          error: "This payment request has already been approved and credited.",
        };
      }

      const approvableStatuses: VerificationStatus[] = [
        "PENDING_REVIEW",
        "UNDER_REVIEW",
        "SUSPICIOUS",
        "OCR_FAILED",
      ];
      if (
        req.verification_status === "DUPLICATE_DETECTED" &&
        (!params.allowDuplicateException || !note?.trim())
      ) {
        return {
          status: 409,
          error:
            "Duplicate-flagged requests cannot be approved without an explicit exception note.",
        };
      }
      if (
        req.verification_status !== "DUPLICATE_DETECTED" &&
        !approvableStatuses.includes(req.verification_status)
      ) {
        return {
          status: 409,
          error: `Request in status "${req.verification_status}" cannot be approved.`,
        };
      }

      if (req.expires_at && new Date(req.expires_at).getTime() < Date.now() && !note?.trim()) {
        return {
          status: 409,
          error: "Expired request requires a manual review note before approval.",
        };
      }

      if (!req.normalized_transaction_reference) {
        return {
          status: 400,
          error: "Cannot approve a request without a confirmed transaction reference.",
        };
      }

      // Double-check payment reference wasn't credited in another approved request or ledger entry
      const dupLedger = await client.query<{ id: string }>(
        `SELECT id FROM wallet_transactions
         WHERE provider_reference IS NOT NULL
           AND UPPER(REGEXP_REPLACE(provider_reference, '[^A-Za-z0-9]', '', 'g')) = $1
           AND status = 'successful'
         LIMIT 1`,
        [req.normalized_transaction_reference]
      );
      if (dupLedger.rows[0]) {
        return {
          status: 409,
          error: "Underlying transaction reference was already credited to a wallet.",
        };
      }

      const amount = Number(req.requested_amount);
      if (!Number.isFinite(amount) || amount <= 0) {
        return { status: 400, error: "Invalid requested top-up amount." };
      }

      // Lock user's wallet row
      const userRes = await client.query<{ wallet_balance_etb: string }>(
        `SELECT wallet_balance_etb::text FROM users WHERE id = $1 FOR UPDATE`,
        [req.user_id]
      );
      if (!userRes.rows[0]) {
        return { status: 404, error: "User account not found." };
      }

      const walletTxId = `wt-${crypto.randomUUID().slice(0, 12)}`;
      const paymentTxId = `pay-${crypto.randomUUID().slice(0, 12)}`;
      const idempotencyKey = `topup-approve-${req.id}`;
      const method =
        params.verificationMethod ??
        (params.allowDuplicateException ? "exception_override" : "manual_admin_review");

      await client.query(
        `INSERT INTO wallet_transactions
           (id, user_id, type, amount_etb, currency, status, payment_method, provider_reference, description, reference_type, reference_id, idempotency_key)
         VALUES ($1, $2, 'topup', $3, $4, 'successful', $5, $6, $7, 'topup_request', $8, $9)`,
        [
          walletTxId,
          req.user_id,
          amount,
          req.currency,
          req.provider_name,
          req.transaction_reference,
          `Verified ${req.provider_name} wallet top-up`,
          req.id,
          idempotencyKey,
        ]
      );

      await client.query(
        `INSERT INTO payment_transactions
           (id, user_id, amount_etb, payment_method, provider_reference, status, safe_provider_payload)
         VALUES ($1, $2, $3, $4, $5, 'successful', $6::jsonb)`,
        [
          paymentTxId,
          req.user_id,
          amount,
          req.provider_name,
          req.transaction_reference,
          JSON.stringify({
            topupRequestId: req.id,
            verificationMethod: method,
            verifiedByAdminId: admin.id,
          }),
        ]
      );

      const balUpdate = await client.query<{ wallet_balance_etb: string }>(
        `UPDATE users
         SET wallet_balance_etb = wallet_balance_etb + $1
         WHERE id = $2
         RETURNING wallet_balance_etb::text`,
        [amount, req.user_id]
      );

      await client.query(
        `UPDATE wallet_topup_requests
         SET verification_status = 'APPROVED',
             verification_method = $1,
             admin_id = $2,
             admin_note = COALESCE($3, admin_note),
             wallet_transaction_id = $4,
             approved_at = NOW(),
             updated_at = NOW()
         WHERE id = $5`,
        [method, admin.id, note?.trim() || null, walletTxId, req.id]
      );

      await client.query(
        `INSERT INTO payment_verification_audit_logs
           (id, payment_request_id, actor_type, actor_id, action, previous_status, new_status, verification_method, notes)
         VALUES ($1, $2, 'admin', $3, 'payment.approved', $4, 'APPROVED', $5, $6)`,
        [
          `pva-${crypto.randomUUID().slice(0, 10)}`,
          req.id,
          admin.id,
          req.verification_status,
          method,
          note?.trim() || "Approved and credited after finance verification",
        ]
      );

      return {
        status: 200,
        userId: req.user_id,
        amount,
        newBalance: Number(balUpdate.rows[0].wallet_balance_etb),
        data: {
          id: req.id,
          verificationStatus: "APPROVED",
          walletTransactionId: walletTxId,
          newBalance: Number(balUpdate.rows[0].wallet_balance_etb),
        },
      };
    });

    if (result.status === 200 && "userId" in result && result.userId) {
      await recordAdminAuditLog({
        admin,
        action: "topup_verification.approve",
        targetType: "wallet_topup_request",
        targetId: requestId,
        newValue: result.data,
        reason: note?.trim(),
        ipAddress,
      });
      await notifyMarketplaceUser({
        userId: result.userId,
        type: "wallet_topup",
        title: "Wallet top-up approved",
        body: `${result.amount?.toLocaleString()} ETB has been verified and credited to your Shiromeda wallet.`,
        targetType: "wallet",
        targetId: requestId,
      });
    }
    return { status: result.status, error: result.error, data: result.data };
  }

  // Non-crediting verification statuses
  const nextStatusMap: Record<
    Exclude<typeof action, "approve">,
    VerificationStatus
  > = {
    reject: "REJECTED",
    request_info: "UNDER_REVIEW",
    mark_suspicious: "SUSPICIOUS",
    escalate: "UNDER_REVIEW",
  };
  const nextStatus = nextStatusMap[action];

  const curRes = await dbQuery<{
    id: string;
    user_id: string;
    verification_status: VerificationStatus;
  }>(
    `SELECT id, user_id, verification_status FROM wallet_topup_requests WHERE id = $1 LIMIT 1`,
    [requestId]
  );
  const cur = curRes.rows[0];
  if (!cur) return { status: 404, error: "Top-up request not found." };
  if (cur.verification_status === "APPROVED") {
    return {
      status: 409,
      error: "Approved payments cannot be rejected or reverted.",
    };
  }

  await dbQuery(
    `UPDATE wallet_topup_requests
     SET verification_status = $1,
         admin_id = $2,
         admin_note = COALESCE($3, admin_note),
         rejection_reason = CASE WHEN $4::boolean THEN $5 ELSE rejection_reason END,
         updated_at = NOW()
     WHERE id = $6`,
    [
      nextStatus,
      admin.id,
      note?.trim() || null,
      action === "reject",
      rejectionReason?.trim() || null,
      requestId,
    ]
  );

  await dbQuery(
    `INSERT INTO payment_verification_audit_logs
       (id, payment_request_id, actor_type, actor_id, action, previous_status, new_status, notes)
     VALUES ($1, $2, 'admin', $3, $4, $5, $6, $7)`,
    [
      `pva-${crypto.randomUUID().slice(0, 10)}`,
      requestId,
      admin.id,
      `payment.${action}`,
      cur.verification_status,
      nextStatus,
      rejectionReason?.trim() || note?.trim() || `Action: ${action}`,
    ]
  );

  await recordAdminAuditLog({
    admin,
    action: `topup_verification.${action}`,
    targetType: "wallet_topup_request",
    targetId: requestId,
    previousValue: { status: cur.verification_status },
    newValue: { status: nextStatus },
    reason: rejectionReason?.trim() || note?.trim(),
    ipAddress,
  });

  if (action === "reject") {
    await notifyMarketplaceUser({
      userId: cur.user_id,
      type: "wallet_transaction",
      title: "Top-up request rejected",
      body: `Your top-up request was rejected: ${rejectionReason?.trim()}.`,
      targetType: "topup_request",
      targetId: requestId,
    });
  } else if (action === "request_info") {
    await notifyMarketplaceUser({
      userId: cur.user_id,
      type: "wallet_topup_pending",
      title: "Additional payment details requested",
      body:
        note?.trim() ||
        "Finance team requested clarification or a clearer receipt for your wallet top-up.",
      targetType: "topup_request",
      targetId: requestId,
    });
  }

  return { status: 200, data: { id: requestId, verificationStatus: nextStatus } };
}

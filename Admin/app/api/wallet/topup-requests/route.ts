import crypto from "node:crypto";
import { NextRequest, NextResponse } from "next/server";
import { dbQuery, isDatabaseConfigured } from "@/lib/db/pool";
import { requireMarketplaceUser } from "@/lib/chat/chat-helpers";
import { getFinancialTopUpLimits } from "@/lib/payments/topup-config-helpers";
import {
  ReceiptValidationError,
  savePrivateReceiptFile,
  validateReceiptBuffer,
} from "@/lib/payments/receipt-storage";
import { enqueueReceiptOcrJob } from "@/lib/payments/receipt-ocr";
import { notifyMarketplaceUser } from "@/lib/payments/user-notify";

const uploadWindowMap = new Map<string, number[]>();

function checkTopUpUploadRateLimit(userId: string): boolean {
  const now = Date.now();
  const windowMs = 15 * 60 * 1000;
  const recent = (uploadWindowMap.get(userId) ?? []).filter(
    (t) => now - t < windowMs
  );
  if (recent.length >= 12) return false;
  recent.push(now);
  uploadWindowMap.set(userId, recent);
  return true;
}

function serializeUserTopUpRequest(row: Record<string, unknown>) {
  const id = String(row.id);
  return {
    id,
    paymentProvider: row.payment_provider,
    providerName: row.provider_name,
    requestedAmount: Number(row.requested_amount ?? 0),
    feeAmount: Number(row.fee_amount ?? 0),
    totalPayable: Number(row.total_payable ?? 0),
    currency: row.currency ?? "ETB",
    transactionReference: row.transaction_reference ?? null,
    extractedAmount:
      row.extracted_amount !== null && row.extracted_amount !== undefined
        ? Number(row.extracted_amount)
        : null,
    senderName: row.sender_name ?? null,
    senderPhone: row.sender_phone ?? null,
    receiverName: row.receiver_name ?? null,
    receiverIdentifier: row.receiver_identifier ?? null,
    transactionDate: row.transaction_date ?? null,
    transactionTime: row.transaction_time ?? null,
    ocrStatus: row.ocr_status ?? "PENDING",
    ocrConfidence: Number(row.ocr_confidence ?? 0),
    ocrResult: row.ocr_result ?? null,
    duplicateSignals: row.duplicate_signals ?? [],
    suspiciousSignals: row.suspicious_signals ?? [],
    verificationStatus: row.verification_status,
    lockedForUserEdit: Boolean(row.locked_for_user_edit),
    adminNote: row.admin_note ?? null,
    rejectionReason: row.rejection_reason ?? null,
    receiptUrl: row.receipt_storage_key
      ? `/api/wallet/topup-requests/${id}/receipt`
      : null,
    receiptMimeType: row.receipt_mime_type ?? null,
    approvedAt: row.approved_at ?? null,
    createdAt: row.created_at,
    updatedAt: row.updated_at,
  };
}

/** Lists authenticated user's screenshot top-up verification requests. */
export async function GET(req: NextRequest) {
  if (!isDatabaseConfigured()) {
    return NextResponse.json(
      { code: "DB_UNAVAILABLE", message: "Service unavailable." },
      { status: 503 }
    );
  }
  const user = await requireMarketplaceUser(req);
  if (!user) {
    return NextResponse.json(
      { code: "UNAUTHORIZED", message: "Authentication required." },
      { status: 401 }
    );
  }

  const sp = req.nextUrl.searchParams;
  const status = (sp.get("status") || "").trim().toUpperCase();
  const limit = Math.min(50, Math.max(1, Number(sp.get("limit") || 20)));
  const page = Math.max(1, Number(sp.get("page") || 1));
  const offset = (page - 1) * limit;

  const conds = [`user_id = $1`];
  const vals: unknown[] = [user.id];
  if (status) {
    vals.push(status);
    conds.push(`verification_status = $${vals.length}`);
  }
  const where = `WHERE ${conds.join(" AND ")}`;

  const [countRes, rowsRes] = await Promise.all([
    dbQuery<{ total: number }>(
      `SELECT COUNT(*)::int AS total FROM wallet_topup_requests ${where}`,
      vals
    ),
    dbQuery<Record<string, unknown>>(
      `SELECT * FROM wallet_topup_requests
       ${where}
       ORDER BY created_at DESC
       LIMIT $${vals.length + 1} OFFSET $${vals.length + 2}`,
      [...vals, limit, offset]
    ),
  ]);

  const total = countRes.rows[0]?.total ?? 0;
  return NextResponse.json({
    items: rowsRes.rows.map(serializeUserTopUpRequest),
    page,
    limit,
    total,
    totalPages: Math.max(1, Math.ceil(total / limit)),
    hasMore: offset + rowsRes.rows.length < total,
  });
}

/** Uploads a private payment receipt screenshot and triggers asynchronous OCR extraction. */
export async function POST(req: NextRequest) {
  const correlationId = crypto.randomUUID();
  if (!isDatabaseConfigured()) {
    return NextResponse.json(
      {
        code: "DB_UNAVAILABLE",
        message: "Service temporarily unavailable.",
        correlationId,
        retryable: true,
      },
      { status: 503 }
    );
  }

  const user = await requireMarketplaceUser(req);
  if (!user) {
    return NextResponse.json(
      { code: "UNAUTHORIZED", message: "Please sign in first.", correlationId },
      { status: 401 }
    );
  }

  if (!checkTopUpUploadRateLimit(user.id)) {
    return NextResponse.json(
      {
        code: "RATE_LIMITED",
        message: "Too many receipt uploads. Please wait a few minutes and try again.",
        correlationId,
        retryable: true,
      },
      { status: 429 }
    );
  }

  const formData = await req.formData().catch(() => null);
  if (!formData) {
    return NextResponse.json(
      {
        code: "INVALID_MULTIPART",
        message: "Invalid upload payload.",
        correlationId,
      },
      { status: 400 }
    );
  }

  const providerCode = String(formData.get("paymentProvider") ?? "")
    .trim()
    .toLowerCase();
  const requestedAmount = Number(formData.get("requestedAmount"));
  const idempotencyKey =
    req.headers.get("Idempotency-Key")?.trim() ||
    String(formData.get("idempotencyKey") ?? "").trim() ||
    null;
  const receiptFile = formData.get("receipt");

  if (!providerCode) {
    return NextResponse.json(
      { code: "MISSING_PROVIDER", message: "Payment method is required.", correlationId },
      { status: 400 }
    );
  }
  if (!Number.isFinite(requestedAmount) || requestedAmount <= 0) {
    return NextResponse.json(
      { code: "INVALID_AMOUNT", message: "Enter a valid positive ETB amount.", correlationId },
      { status: 400 }
    );
  }
  if (!(receiptFile instanceof File)) {
    return NextResponse.json(
      {
        code: "MISSING_RECEIPT",
        message: "Please attach a payment receipt screenshot (JPG, PNG, or PDF).",
        correlationId,
      },
      { status: 400 }
    );
  }

  if (idempotencyKey) {
    const existing = await dbQuery<Record<string, unknown>>(
      `SELECT * FROM wallet_topup_requests
       WHERE submission_idempotency_key = $1 AND user_id = $2 LIMIT 1`,
      [idempotencyKey, user.id]
    );
    if (existing.rows[0]) {
      return NextResponse.json({
        data: serializeUserTopUpRequest(existing.rows[0]),
      });
    }
  }

  const [cfgRes, limits] = await Promise.all([
    dbQuery<{
      code: string;
      name: string;
      enabled: boolean;
      min_amount_etb: string;
      max_amount_etb: string;
      fee_percent: string;
      flat_fee_etb: string;
    }>(
      `SELECT code, name, enabled, min_amount_etb::text, max_amount_etb::text, fee_percent::text, flat_fee_etb::text
       FROM payment_topup_configs WHERE LOWER(code) = $1 LIMIT 1`,
      [providerCode]
    ),
    getFinancialTopUpLimits(),
  ]);

  const cfg = cfgRes.rows[0];
  if (!cfg || !cfg.enabled || (cfg.code === "telebirr" && !limits.telebirrEnabled)) {
    return NextResponse.json(
      {
        code: "PROVIDER_DISABLED",
        message: "Selected payment method is currently disabled.",
        correlationId,
      },
      { status: 400 }
    );
  }

  const effectiveMin = Math.max(Number(cfg.min_amount_etb), limits.minTopUpEtb);
  const effectiveMax = Math.min(Number(cfg.max_amount_etb), limits.maxTopUpEtb);
  if (requestedAmount < effectiveMin || requestedAmount > effectiveMax) {
    return NextResponse.json(
      {
        code: "AMOUNT_OUT_OF_RANGE",
        message: `Top-up amount must be between ${effectiveMin} and ${effectiveMax} ${limits.currency}.`,
        correlationId,
      },
      { status: 400 }
    );
  }

  let validatedFile;
  try {
    const buffer = Buffer.from(await receiptFile.arrayBuffer());
    validatedFile = validateReceiptBuffer(buffer);
  } catch (err) {
    if (err instanceof ReceiptValidationError) {
      return NextResponse.json(
        {
          code: err.code,
          message: err.message,
          correlationId,
          retryable: false,
        },
        { status: 400 }
      );
    }
    return NextResponse.json(
      { code: "UPLOAD_ERROR", message: "Could not read uploaded receipt.", correlationId },
      { status: 400 }
    );
  }

  const feeAmount =
    Math.round(
      ((requestedAmount * Number(cfg.fee_percent)) / 100 + Number(cfg.flat_fee_etb)) *
        100
    ) / 100;
  const totalPayable = Math.round((requestedAmount + feeAmount) * 100) / 100;
  const storageKey = await savePrivateReceiptFile(validatedFile);
  const requestId = `topreq-${crypto.randomUUID().slice(0, 12)}`;
  const expiresAt = new Date(Date.now() + 7 * 24 * 60 * 60 * 1000).toISOString();

  await dbQuery(
    `INSERT INTO wallet_topup_requests (
       id, user_id, payment_provider, provider_name,
       requested_amount, fee_amount, total_payable, currency,
       receipt_storage_key, receipt_mime_type, receipt_size_bytes, receipt_file_hash,
       ocr_status, verification_status, submission_idempotency_key, expires_at
     ) VALUES (
       $1, $2, $3, $4,
       $5, $6, $7, $8,
       $9, $10, $11, $12,
       'PENDING', 'UPLOADED', $13, $14
     )`,
    [
      requestId,
      user.id,
      cfg.code,
      cfg.name,
      requestedAmount,
      feeAmount,
      totalPayable,
      limits.currency,
      storageKey,
      validatedFile.mimeType,
      validatedFile.sizeBytes,
      validatedFile.sha256,
      idempotencyKey,
      expiresAt,
    ]
  );

  await dbQuery(
    `INSERT INTO payment_verification_audit_logs
       (id, payment_request_id, actor_type, actor_id, action, previous_status, new_status, notes)
     VALUES ($1, $2, 'user', $3, 'receipt.uploaded', 'DRAFT', 'UPLOADED', $4)`,
    [
      `pva-${crypto.randomUUID().slice(0, 10)}`,
      requestId,
      user.id,
      `Uploaded ${validatedFile.mimeType} (${validatedFile.sizeBytes} bytes)`,
    ]
  );

  await notifyMarketplaceUser({
    userId: user.id,
    type: "wallet_topup_pending",
    title: "Receipt uploaded",
    body: "We received your payment screenshot and started automatic receipt analysis.",
    targetType: "topup_request",
    targetId: requestId,
  });

  // Trigger non-blocking background OCR processing
  enqueueReceiptOcrJob(requestId);

  const createdRes = await dbQuery<Record<string, unknown>>(
    `SELECT * FROM wallet_topup_requests WHERE id = $1 LIMIT 1`,
    [requestId]
  );

  return NextResponse.json(
    { data: serializeUserTopUpRequest(createdRes.rows[0]) },
    { status: 201 }
  );
}

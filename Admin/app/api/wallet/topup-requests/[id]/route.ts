import crypto from "node:crypto";
import { NextRequest, NextResponse } from "next/server";
import { dbQuery, isDatabaseConfigured } from "@/lib/db/pool";
import { requireMarketplaceUser } from "@/lib/chat/chat-helpers";

/** Retrieves or cancels a user's own screenshot top-up request. */
export async function GET(
  req: NextRequest,
  context: { params: Promise<{ id: string }> }
) {
  if (!isDatabaseConfigured()) {
    return NextResponse.json({ code: "DB_UNAVAILABLE", message: "Service unavailable." }, { status: 503 });
  }
  const user = await requireMarketplaceUser(req);
  if (!user) {
    return NextResponse.json({ code: "UNAUTHORIZED", message: "Authentication required." }, { status: 401 });
  }

  const { id } = await context.params;
  const res = await dbQuery<Record<string, unknown>>(
    `SELECT * FROM wallet_topup_requests WHERE id = $1 AND user_id = $2 LIMIT 1`,
    [id, user.id]
  );
  const row = res.rows[0];
  if (!row) {
    return NextResponse.json({ code: "NOT_FOUND", message: "Top-up request not found." }, { status: 404 });
  }

  return NextResponse.json({
    data: {
      id: row.id,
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
        ? `/api/wallet/topup-requests/${row.id}/receipt`
        : null,
      receiptMimeType: row.receipt_mime_type ?? null,
      approvedAt: row.approved_at ?? null,
      createdAt: row.created_at,
      updatedAt: row.updated_at,
    },
  });
}

export async function DELETE(
  req: NextRequest,
  context: { params: Promise<{ id: string }> }
) {
  if (!isDatabaseConfigured()) {
    return NextResponse.json({ code: "DB_UNAVAILABLE", message: "Service unavailable." }, { status: 503 });
  }
  const user = await requireMarketplaceUser(req);
  if (!user) {
    return NextResponse.json({ code: "UNAUTHORIZED", message: "Authentication required." }, { status: 401 });
  }

  const { id } = await context.params;
  const existing = await dbQuery<{ verification_status: string }>(
    `SELECT verification_status FROM wallet_topup_requests WHERE id = $1 AND user_id = $2 LIMIT 1`,
    [id, user.id]
  );
  const row = existing.rows[0];
  if (!row) {
    return NextResponse.json({ code: "NOT_FOUND", message: "Top-up request not found." }, { status: 404 });
  }
  if (row.verification_status === "APPROVED") {
    return NextResponse.json(
      { code: "ALREADY_APPROVED", message: "Approved top-up requests cannot be cancelled." },
      { status: 409 }
    );
  }

  await dbQuery(
    `UPDATE wallet_topup_requests
     SET verification_status = 'CANCELLED', updated_at = NOW()
     WHERE id = $1 AND user_id = $2`,
    [id, user.id]
  );
  await dbQuery(
    `INSERT INTO payment_verification_audit_logs
       (id, payment_request_id, actor_type, actor_id, action, previous_status, new_status, notes)
     VALUES ($1, $2, 'user', $3, 'request.cancelled', $4, 'CANCELLED', 'Cancelled by user')`,
    [`pva-${crypto.randomUUID().slice(0, 10)}`, id, user.id, row.verification_status]
  );

  return NextResponse.json({ data: { id, verificationStatus: "CANCELLED" } });
}

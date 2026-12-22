import crypto from "node:crypto";
import { NextRequest, NextResponse } from "next/server";
import { dbQuery, isDatabaseConfigured } from "@/lib/db/pool";
import { requireMarketplaceUser } from "@/lib/chat/chat-helpers";
import {
  readPrivateReceiptFile,
  ReceiptValidationError,
  savePrivateReceiptFile,
  validateReceiptBuffer,
} from "@/lib/payments/receipt-storage";
import { enqueueReceiptOcrJob } from "@/lib/payments/receipt-ocr";

/** Authenticated owner-only private receipt stream (never exposed via public URLs). */
export async function GET(
  req: NextRequest,
  context: { params: Promise<{ id: string }> }
) {
  if (!isDatabaseConfigured()) {
    return NextResponse.json({ error: "Database not configured." }, { status: 503 });
  }
  const user = await requireMarketplaceUser(req);
  if (!user) {
    return NextResponse.json({ error: "Unauthorized." }, { status: 401 });
  }

  const { id } = await context.params;
  const res = await dbQuery<{
    receipt_storage_key: string | null;
    receipt_mime_type: string | null;
  }>(
    `SELECT receipt_storage_key, receipt_mime_type
     FROM wallet_topup_requests
     WHERE id = $1 AND user_id = $2
     LIMIT 1`,
    [id, user.id]
  );

  const row = res.rows[0];
  if (!row?.receipt_storage_key) {
    return NextResponse.json({ error: "Receipt not found." }, { status: 404 });
  }
  const buf = await readPrivateReceiptFile(row.receipt_storage_key);
  if (!buf) {
    return NextResponse.json({ error: "Receipt file missing." }, { status: 404 });
  }

  return new NextResponse(new Uint8Array(buf), {
    status: 200,
    headers: {
      "Content-Type": row.receipt_mime_type || "image/jpeg",
      "Cache-Control": "no-store, private",
      "X-Content-Type-Options": "nosniff",
    },
  });
}

/** Replaces the uploaded receipt before final user confirmation locks the submission. */
export async function POST(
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
  const existing = await dbQuery<{
    locked_for_user_edit: boolean;
    verification_status: string;
  }>(
    `SELECT locked_for_user_edit, verification_status
     FROM wallet_topup_requests
     WHERE id = $1 AND user_id = $2 LIMIT 1`,
    [id, user.id]
  );
  const row = existing.rows[0];
  if (!row) {
    return NextResponse.json({ code: "NOT_FOUND", message: "Request not found." }, { status: 404 });
  }
  if (row.locked_for_user_edit && row.verification_status !== "UNDER_REVIEW") {
    return NextResponse.json(
      {
        code: "ALREADY_LOCKED",
        message: "Receipt cannot be replaced after submission unless finance staff requests more information.",
      },
      { status: 409 }
    );
  }

  const formData = await req.formData().catch(() => null);
  const receiptFile = formData?.get("receipt");
  if (!(receiptFile instanceof File)) {
    return NextResponse.json({ code: "MISSING_RECEIPT", message: "Receipt file is required." }, { status: 400 });
  }

  let validatedFile;
  try {
    validatedFile = validateReceiptBuffer(Buffer.from(await receiptFile.arrayBuffer()));
  } catch (err) {
    if (err instanceof ReceiptValidationError) {
      return NextResponse.json({ code: err.code, message: err.message }, { status: 400 });
    }
    return NextResponse.json({ code: "INVALID_RECEIPT", message: "Invalid receipt file." }, { status: 400 });
  }

  const storageKey = await savePrivateReceiptFile(validatedFile);
  await dbQuery(
    `UPDATE wallet_topup_requests
     SET receipt_storage_key = $1,
         receipt_mime_type = $2,
         receipt_size_bytes = $3,
         receipt_file_hash = $4,
         ocr_status = 'PENDING',
         verification_status = 'UPLOADED',
         locked_for_user_edit = FALSE,
         updated_at = NOW()
     WHERE id = $5 AND user_id = $6`,
    [
      storageKey,
      validatedFile.mimeType,
      validatedFile.sizeBytes,
      validatedFile.sha256,
      id,
      user.id,
    ]
  );

  await dbQuery(
    `INSERT INTO payment_verification_audit_logs
       (id, payment_request_id, actor_type, actor_id, action, previous_status, new_status, notes)
     VALUES ($1, $2, 'user', $3, 'receipt.replaced', $4, 'UPLOADED', 'Receipt screenshot replaced by user')`,
    [`pva-${crypto.randomUUID().slice(0, 10)}`, id, user.id, row.verification_status]
  );

  enqueueReceiptOcrJob(id);
  return NextResponse.json({ data: { id, ocrStatus: "PENDING", verificationStatus: "UPLOADED" } });
}

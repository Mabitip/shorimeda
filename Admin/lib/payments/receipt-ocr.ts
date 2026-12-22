import crypto from "node:crypto";
import { dbQuery } from "@/lib/db/pool";
import { readPrivateReceiptFile } from "@/lib/payments/receipt-storage";
import { notifyMarketplaceUser } from "@/lib/payments/user-notify";

export interface OcrExtractedFields {
  transactionReference: string | null;
  paymentId: string | null;
  receiptNumber: string | null;
  amount: number | null;
  paymentDate: string | null;
  paymentTime: string | null;
  paymentMethod: string | null;
  senderName: string | null;
  senderPhone: string | null;
  receiverName: string | null;
  receiverIdentifier: string | null;
  transactionStatus: string | null;
  fieldConfidence: Record<string, number>;
  overallConfidence: number;
  lowConfidenceFields: string[];
}

const OCR_ENGINE_NAME = "tesseract.js-eng-v6";

export function normalizeTransactionReference(raw?: string | null): string | null {
  if (!raw) return null;
  // Remove whitespace and common separator punctuation while preserving alphanumeric IDs
  const normalized = raw
    .trim()
    .toUpperCase()
    .replace(/[\s\-_.:/]+/g, "");
  return normalized.length >= 4 ? normalized : null;
}

export function fingerprintTransactionReference(
  provider: string,
  normalizedRef: string
): string {
  const secret =
    process.env.PAYMENT_CONFIG_SECRET ||
    process.env.ADMIN_SESSION_SECRET ||
    "shiromeda-tx-fingerprint-salt";
  return crypto
    .createHmac("sha256", secret)
    .update(`${provider.toLowerCase()}::${normalizedRef}`)
    .digest("hex");
}

/** Extracts Ethiopian payment receipt fields (Telebirr, CBE Birr, Chapa, bank transfers) from OCR text. */
export function parseEthiopianReceiptText(rawText: string): OcrExtractedFields {
  const text = rawText.replace(/\r/g, "");
  const lines = text
    .split("\n")
    .map((l) => l.trim())
    .filter(Boolean);
  const joined = lines.join("\n");

  const confidence: Record<string, number> = {};

  // 1. Transaction Reference / ID / Invoice / FT reference
  let transactionReference: string | null = null;
  const txPatterns = [
    /(?:transaction\s*(?:id|no|number|ref)|txn\s*id|ref(?:erence)?\s*(?:no|number|id)?|invoice\s*(?:no|number)|ft\s*ref)[:#\s]*([A-Z0-9]{6,32})/i,
    /\b(FT[0-9A-Z]{8,20})\b/i,
    /\b(TX[0-9A-Z]{6,20}|TB[0-9A-Z]{6,20}|CH[A-Z0-9]{6,20}|[A-Z]{2,4}[0-9]{7,18})\b/,
  ];
  for (let i = 0; i < txPatterns.length; i++) {
    const match = joined.match(txPatterns[i]);
    if (match?.[1]) {
      transactionReference = match[1].trim().toUpperCase();
      confidence.transactionReference = i === 0 ? 92 : 76;
      break;
    }
  }
  if (!transactionReference) {
    confidence.transactionReference = 15;
  }

  // 2. Payment ID & Receipt Number
  const paymentIdMatch = joined.match(
    /(?:payment\s*(?:id|no|ref)|rrn)[:#\s]*([A-Z0-9-]{6,32})/i
  );
  const receiptNoMatch = joined.match(
    /(?:receipt\s*(?:no|number|#)|voucher\s*(?:no)?)[:#\s]*([A-Z0-9-]{5,32})/i
  );

  // 3. Amount (ETB / Birr)
  let amount: number | null = null;
  const amountPatterns = [
    /(?:paid\s*amount|total\s*(?:amount|paid)|amount|transferred)[:\s]*(?:ETB|BIRR|BR)?\s*([0-9]{1,3}(?:,[0-9]{3})*(?:\.[0-9]{1,2})?|[0-9]+(?:\.[0-9]{1,2})?)/i,
    /(?:ETB|BIRR)\s*([0-9]{1,3}(?:,[0-9]{3})*(?:\.[0-9]{1,2})?|[0-9]+(?:\.[0-9]{1,2})?)/i,
    /([0-9]{1,3}(?:,[0-9]{3})*(?:\.[0-9]{1,2})?)\s*(?:ETB|Birr)\b/i,
  ];
  for (let i = 0; i < amountPatterns.length; i++) {
    const match = joined.match(amountPatterns[i]);
    if (match?.[1]) {
      const parsed = Number(match[1].replace(/,/g, ""));
      if (Number.isFinite(parsed) && parsed > 0) {
        amount = parsed;
        confidence.amount = i === 0 ? 90 : 78;
        break;
      }
    }
  }
  if (amount === null) {
    confidence.amount = 20;
  }

  // 4. Date & Time
  const dateMatch = joined.match(
    /\b(\d{4}[-/]\d{2}[-/]\d{2}|\d{2}[-/]\d{2}[-/]\d{2,4}|\d{1,2}\s+(?:Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec)[a-z]*\s+\d{4})\b/i
  );
  const timeMatch = joined.match(/\b(\d{1,2}:\d{2}(?::\d{2})?\s*(?:AM|PM)?)\b/i);
  confidence.date = dateMatch ? 86 : 25;

  // 5. Phone number (Ethiopian format +251 / 09 / 07)
  const phoneMatch = joined.match(/(?:\+?251|0)(?:9|7)\d{8}\b/);
  const senderPhone = phoneMatch ? phoneMatch[0] : null;

  // 6. Sender / Receiver
  const senderMatch = joined.match(
    /(?:from|sender|paid\s*by|payer(?:\s*name)?)[:\s]+([A-Za-z][A-Za-z\s.'-]{2,45})/i
  );
  const receiverMatch = joined.match(
    /(?:to|receiver|merchant|beneficiary|credited\s*to)[:\s]+([A-Za-z0-9][A-Za-z0-9\s.'&-]{2,50})/i
  );
  const receiverAcctMatch = joined.match(
    /(?:merchant\s*(?:id|code)|account\s*(?:no|number)|short\s*code|till)[:#\s]*([A-Z0-9*]{4,24})/i
  );
  confidence.sender = senderMatch || senderPhone ? 80 : 35;

  // 7. Payment method hint
  let paymentMethod: string | null = null;
  if (/telebirr/i.test(joined)) paymentMethod = "telebirr";
  else if (/cbe\s*birr|commercial\s*bank/i.test(joined)) paymentMethod = "cbebirr";
  else if (/chapa/i.test(joined)) paymentMethod = "chapa";
  else if (/amole|dashen/i.test(joined)) paymentMethod = "amole";
  else if (/awash|abyssinia|hibret|coop/i.test(joined)) paymentMethod = "bank_transfer";

  // 8. Transaction status on receipt
  let transactionStatus: string | null = null;
  if (/\b(success|successful|completed|paid|approved|confirmed)\b/i.test(joined)) {
    transactionStatus = "successful";
  } else if (/\b(pending|processing)\b/i.test(joined)) {
    transactionStatus = "pending";
  } else if (/\b(failed|declined|reversed|cancelled)\b/i.test(joined)) {
    transactionStatus = "failed";
  }

  const scoreValues = Object.values(confidence);
  const overallConfidence =
    scoreValues.length > 0
      ? Math.round(
          (scoreValues.reduce((sum, n) => sum + n, 0) / scoreValues.length) * 100
        ) / 100
      : 0;

  const lowConfidenceFields = Object.entries(confidence)
    .filter(([, score]) => score < 65)
    .map(([field]) => field);

  return {
    transactionReference,
    paymentId: paymentIdMatch?.[1]?.trim() ?? null,
    receiptNumber: receiptNoMatch?.[1]?.trim() ?? null,
    amount,
    paymentDate: dateMatch?.[1]?.trim() ?? null,
    paymentTime: timeMatch?.[1]?.trim() ?? null,
    paymentMethod,
    senderName: senderMatch?.[1]?.trim() ?? null,
    senderPhone,
    receiverName: receiverMatch?.[1]?.trim() ?? null,
    receiverIdentifier: receiverAcctMatch?.[1]?.trim() ?? null,
    transactionStatus,
    fieldConfidence: confidence,
    overallConfidence,
    lowConfidenceFields,
  };
}

const activeOcrJobs = new Set<string>();

/**
 * Runs receipt OCR asynchronously with exponential backoff retries so uploads return promptly
 * while preserving the receipt for manual review if OCR fails.
 */
export function enqueueReceiptOcrJob(requestId: string): void {
  if (activeOcrJobs.has(requestId)) return;
  activeOcrJobs.add(requestId);

  void (async () => {
    try {
      await runOcrJobWithRetries(requestId);
    } finally {
      activeOcrJobs.delete(requestId);
    }
  })();
}

async function runOcrJobWithRetries(requestId: string): Promise<void> {
  const reqRes = await dbQuery<{
    id: string;
    user_id: string;
    receipt_storage_key: string | null;
    receipt_mime_type: string | null;
    verification_status: string;
  }>(
    `SELECT id, user_id, receipt_storage_key, receipt_mime_type, verification_status
     FROM wallet_topup_requests
     WHERE id = $1 LIMIT 1`,
    [requestId]
  );

  const req = reqRes.rows[0];
  if (!req || !req.receipt_storage_key) return;

  await dbQuery(
    `UPDATE wallet_topup_requests
     SET ocr_status = 'PROCESSING',
         ocr_engine = $1,
         verification_status = CASE WHEN verification_status IN ('DRAFT','UPLOADED') THEN 'OCR_PROCESSING' ELSE verification_status END,
         updated_at = NOW()
     WHERE id = $2`,
    [OCR_ENGINE_NAME, requestId]
  );

  const fileBuf = await readPrivateReceiptFile(req.receipt_storage_key);
  if (!fileBuf) {
    await markOcrFailed(requestId, req.user_id, "Receipt file could not be loaded.");
    return;
  }

  // Handle PDF receipts gracefully (extract ASCII text tokens if embedded, otherwise manual review)
  if (req.receipt_mime_type === "application/pdf") {
    const asciiText = fileBuf
      .toString("latin1")
      .replace(/[^\x20-\x7E\n]/g, " ")
      .replace(/\s{3,}/g, "\n");
    const parsed = parseEthiopianReceiptText(asciiText);
    const hasUsefulData = Boolean(parsed.transactionReference || parsed.amount);
    await saveOcrCompletion(requestId, req.user_id, asciiText.slice(0, 6000), parsed, hasUsefulData);
    return;
  }

  let lastError: unknown;
  for (let attempt = 1; attempt <= 2; attempt++) {
    try {
      const { createWorker } = await import("tesseract.js");
      const worker = await createWorker("eng");
      try {
        const result = await worker.recognize(fileBuf);
        const rawText = result.data.text ?? "";
        const tesseractConf = Number(result.data.confidence ?? 0);
        const parsed = parseEthiopianReceiptText(rawText);
        // Blend parser certainty with Tesseract visual character confidence
        if (tesseractConf > 0) {
          parsed.overallConfidence = Math.round(
            (parsed.overallConfidence * 0.65 + tesseractConf * 0.35) * 100
          ) / 100;
        }
        await saveOcrCompletion(requestId, req.user_id, rawText.slice(0, 12000), parsed, true);
        return;
      } finally {
        await worker.terminate();
      }
    } catch (err) {
      lastError = err;
      await new Promise((r) => setTimeout(r, attempt * 600));
    }
  }

  const msg = lastError instanceof Error ? lastError.message : "OCR engine error";
  await markOcrFailed(requestId, req.user_id, msg);
}

async function saveOcrCompletion(
  requestId: string,
  userId: string,
  rawText: string,
  parsed: OcrExtractedFields,
  completed: boolean
) {
  const ocrStatus = completed ? "COMPLETED" : "FAILED";
  const nextVerStatus = completed ? "UPLOADED" : "OCR_FAILED";
  const suspicious: string[] = [];
  if (parsed.overallConfidence < 65) {
    suspicious.push("LOW_OCR_CONFIDENCE");
  }
  if (!parsed.transactionReference) {
    suspicious.push("MISSING_TX_REF");
  }

  await dbQuery(
    `UPDATE wallet_topup_requests
     SET ocr_status = $1,
         ocr_engine = $2,
         ocr_raw_text = $3,
         ocr_result = $4::jsonb,
         ocr_confidence = $5,
         transaction_reference = COALESCE(transaction_reference, $6),
         payment_id = COALESCE(payment_id, $7),
         receipt_number = COALESCE(receipt_number, $8),
         extracted_amount = COALESCE(extracted_amount, $9),
         sender_name = COALESCE(sender_name, $10),
         sender_phone = COALESCE(sender_phone, $11),
         receiver_name = COALESCE(receiver_name, $12),
         receiver_identifier = COALESCE(receiver_identifier, $13),
         transaction_date = COALESCE(transaction_date, $14),
         transaction_time = COALESCE(transaction_time, $15),
         suspicious_signals = COALESCE(suspicious_signals, '[]'::jsonb) || $16::jsonb,
         verification_status = CASE WHEN verification_status = 'OCR_PROCESSING' THEN $17 ELSE verification_status END,
         updated_at = NOW()
     WHERE id = $18`,
    [
      ocrStatus,
      OCR_ENGINE_NAME,
      rawText,
      JSON.stringify(parsed),
      parsed.overallConfidence,
      parsed.transactionReference,
      parsed.paymentId,
      parsed.receiptNumber,
      parsed.amount,
      parsed.senderName,
      parsed.senderPhone,
      parsed.receiverName,
      parsed.receiverIdentifier,
      parsed.paymentDate,
      parsed.paymentTime,
      JSON.stringify(suspicious),
      nextVerStatus,
      requestId,
    ]
  );

  await dbQuery(
    `INSERT INTO payment_verification_audit_logs
       (id, payment_request_id, actor_type, actor_id, action, previous_status, new_status, notes, metadata)
     VALUES ($1, $2, 'system', NULL, 'ocr.completed', 'OCR_PROCESSING', $3, $4, $5::jsonb)`,
    [
      `pva-${crypto.randomUUID().slice(0, 10)}`,
      requestId,
      nextVerStatus,
      `OCR processed (${parsed.overallConfidence}% confidence)`,
      JSON.stringify({
        confidence: parsed.overallConfidence,
        extractedRef: parsed.transactionReference,
        extractedAmount: parsed.amount,
      }),
    ]
  );

  await notifyMarketplaceUser({
    userId,
    type: "wallet_topup_pending",
    title: "Receipt analyzed",
    body: parsed.transactionReference
      ? `Detected reference ${parsed.transactionReference}. Please review and confirm to submit for admin verification.`
      : "Receipt analyzed. Please confirm the transaction details and submit for verification.",
    targetType: "topup_request",
    targetId: requestId,
  });
}

async function markOcrFailed(requestId: string, userId: string, reason: string) {
  await dbQuery(
    `UPDATE wallet_topup_requests
     SET ocr_status = 'FAILED',
         suspicious_signals = COALESCE(suspicious_signals, '[]'::jsonb) || '["OCR_ENGINE_FAILED"]'::jsonb,
         verification_status = CASE WHEN verification_status = 'OCR_PROCESSING' THEN 'OCR_FAILED' ELSE verification_status END,
         updated_at = NOW()
     WHERE id = $1`,
    [requestId]
  );

  await dbQuery(
    `INSERT INTO payment_verification_audit_logs
       (id, payment_request_id, actor_type, actor_id, action, previous_status, new_status, notes)
     VALUES ($1, $2, 'system', NULL, 'ocr.failed', 'OCR_PROCESSING', 'OCR_FAILED', $3)`,
    [`pva-${crypto.randomUUID().slice(0, 10)}`, requestId, reason.slice(0, 400)]
  );

  await notifyMarketplaceUser({
    userId,
    type: "wallet_topup_pending",
    title: "Manual receipt entry needed",
    body: "Automatic OCR could not read your receipt cleanly. Your screenshot was saved—please enter the transaction reference and submit for finance review.",
    targetType: "topup_request",
    targetId: requestId,
  });
}

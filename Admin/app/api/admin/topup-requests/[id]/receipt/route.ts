import { NextRequest, NextResponse } from "next/server";
import { dbQuery, isDatabaseConfigured } from "@/lib/db/pool";
import { requireAdminSession } from "@/lib/auth/session";
import { readPrivateReceiptFile } from "@/lib/payments/receipt-storage";

/** Finance-authorized private receipt stream for Admin Payment Verification Center. */
export async function GET(
  _req: NextRequest,
  context: { params: Promise<{ id: string }> }
) {
  if (!isDatabaseConfigured()) {
    return NextResponse.json({ error: "Database not configured." }, { status: 503 });
  }
  const { session, errorStatus, errorMessage } = await requireAdminSession("payments:read");
  if (!session) {
    return NextResponse.json({ error: errorMessage }, { status: errorStatus ?? 401 });
  }

  const { id } = await context.params;
  const res = await dbQuery<{
    receipt_storage_key: string | null;
    receipt_mime_type: string | null;
  }>(
    `SELECT receipt_storage_key, receipt_mime_type
     FROM wallet_topup_requests WHERE id = $1 LIMIT 1`,
    [id]
  );
  const row = res.rows[0];
  if (!row?.receipt_storage_key) {
    return NextResponse.json({ error: "Receipt not found." }, { status: 404 });
  }
  const buf = await readPrivateReceiptFile(row.receipt_storage_key);
  if (!buf) {
    return NextResponse.json({ error: "Receipt file missing from storage." }, { status: 404 });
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

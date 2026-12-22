import { NextRequest, NextResponse } from "next/server";
import { isDatabaseConfigured } from "@/lib/db/pool";
import { requireMarketplaceUser } from "@/lib/chat/chat-helpers";
import { confirmTopUpSubmission } from "@/lib/payments/topup-verification-service";

/** Confirms extracted/edited transaction fields, runs duplicate & fraud checks, and locks for admin review. */
export async function POST(
  req: NextRequest,
  context: { params: Promise<{ id: string }> }
) {
  if (!isDatabaseConfigured()) {
    return NextResponse.json(
      { code: "DB_UNAVAILABLE", message: "Service unavailable.", retryable: true },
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

  const { id } = await context.params;
  const body = (await req.json().catch(() => null)) as Record<string, unknown> | null;
  const transactionReference = String(body?.transactionReference ?? "").trim();

  const res = await confirmTopUpSubmission({
    requestId: id,
    userId: user.id,
    transactionReference,
    confirmedAmount:
      body?.confirmedAmount !== undefined ? Number(body.confirmedAmount) : undefined,
    senderName: body?.senderName ? String(body.senderName) : null,
    senderPhone: body?.senderPhone ? String(body.senderPhone) : null,
    transactionDate: body?.transactionDate ? String(body.transactionDate) : null,
  });

  if (res.status >= 400) {
    return NextResponse.json(
      { code: res.code ?? "SUBMISSION_ERROR", message: res.error },
      { status: res.status }
    );
  }
  return NextResponse.json({ data: res.data }, { status: 200 });
}

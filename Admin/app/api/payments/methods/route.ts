import { NextResponse } from "next/server";
import { isDatabaseConfigured } from "@/lib/db/pool";
import { listEnabledPublicPaymentMethods } from "@/lib/payments/topup-config-helpers";

/** Returns enabled Ethiopian wallet top-up methods and global min/max limits for Flutter. */
export async function GET() {
  if (!isDatabaseConfigured()) {
    return NextResponse.json({ error: "Database not configured." }, { status: 503 });
  }
  const data = await listEnabledPublicPaymentMethods();
  return NextResponse.json({ data });
}

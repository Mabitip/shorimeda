import { NextRequest, NextResponse } from "next/server";
import { isDatabaseConfigured } from "@/lib/db/pool";
import { requireAdminSession } from "@/lib/auth/session";
import {
  processDueScheduledCampaigns,
  runNotificationLifecycleSweeps,
} from "@/lib/notifications/notification-service";

/** Triggers due scheduled notification campaigns via CRON_SECRET or an authorized admin session. */
async function handleCron(req: NextRequest) {
  if (!isDatabaseConfigured()) {
    return NextResponse.json({ error: "Database not configured." }, { status: 503 });
  }

  const cronSecret = process.env.CRON_SECRET;
  const authHeader = req.headers.get("authorization") ?? "";
  const hasCronSecret =
    Boolean(cronSecret) && authHeader === `Bearer ${cronSecret}`;

  if (!hasCronSecret) {
    const { session, errorStatus, errorMessage } = await requireAdminSession(
      "notifications:send"
    );
    if (!session) {
      return NextResponse.json(
        { error: errorMessage },
        { status: errorStatus ?? 401 }
      );
    }
  }

  const [campaigns, sweeps] = await Promise.all([
    processDueScheduledCampaigns(),
    runNotificationLifecycleSweeps(),
  ]);
  return NextResponse.json({ data: { campaigns, sweeps } });
}

export const GET = handleCron;
export const POST = handleCron;

import { NextRequest, NextResponse } from "next/server";
import { syncScheduledAndExpiredAds } from "@/lib/advertisements/ad-service";
import { requireAdminSession } from "@/lib/auth/session";

async function handleCron(req: NextRequest) {
  const cronSecret = process.env.CRON_SECRET;
  const authHeader = req.headers.get("authorization");
  if (cronSecret && authHeader === `Bearer ${cronSecret}`) {
    const result = await syncScheduledAndExpiredAds();
    return NextResponse.json({ success: true, data: result });
  }

  const { session } = await requireAdminSession();
  if (!session && cronSecret) {
    return NextResponse.json({ success: false, message: "Unauthorized" }, { status: 401 });
  }

  const result = await syncScheduledAndExpiredAds();
  return NextResponse.json({ success: true, data: result });
}

export async function GET(req: NextRequest) {
  try {
    return await handleCron(req);
  } catch (err) {
    console.error("[GET /api/advertisements/cron]", err);
    return NextResponse.json(
      { success: false, message: "Failed to run ad scheduler" },
      { status: 500 }
    );
  }
}

export async function POST(req: NextRequest) {
  try {
    return await handleCron(req);
  } catch (err) {
    console.error("[POST /api/advertisements/cron]", err);
    return NextResponse.json(
      { success: false, message: "Failed to run ad scheduler" },
      { status: 500 }
    );
  }
}

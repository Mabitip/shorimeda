import { NextRequest, NextResponse } from "next/server";
import { corsPreflight, withCors } from "@/lib/api/cors";
import { authenticateMarketplaceUser } from "@/lib/auth/user-token";

export async function OPTIONS(req: NextRequest) {
  return corsPreflight(req);
}

export async function GET(req: NextRequest) {
  const user = await authenticateMarketplaceUser(req);
  if (!user) {
    return NextResponse.json({ error: "Unauthorized." }, { status: 401 });
  }

  const ua = req.headers.get("user-agent") || "Shiromeda App";
  return withCors(
    req,
    NextResponse.json({
      items: [
        {
          id: `cur-${user.id}`,
          deviceName: ua.slice(0, 60),
          platform: ua.includes("Android") ? "Android" : "Web / Mobile",
          location: user.location ?? "Addis Ababa, Ethiopia",
          lastActiveAt: new Date().toISOString(),
          isCurrent: true,
        },
      ],
    })
  );
}

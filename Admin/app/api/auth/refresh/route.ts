import { NextRequest, NextResponse } from "next/server";
import {
  fetchUserWithStatsById,
  issueUserTokens,
  verifyUserToken,
} from "@/lib/auth/user-token";

export async function POST(req: NextRequest) {
  const body = (await req.json().catch(() => null)) as Record<
    string,
    unknown
  > | null;
  const refreshToken = String(body?.refreshToken ?? "").trim();
  if (!refreshToken) {
    return NextResponse.json(
      { error: "Refresh token is required." },
      { status: 400 }
    );
  }

  const payload = verifyUserToken(refreshToken, "user_refresh");
  if (!payload) {
    return NextResponse.json(
      { error: "Invalid or expired refresh token." },
      { status: 401 }
    );
  }

  const user = await fetchUserWithStatsById(payload.sub);
  if (!user || user.status === "suspended") {
    return NextResponse.json({ error: "Account unavailable." }, { status: 401 });
  }

  return NextResponse.json({
    data: issueUserTokens({ id: user.id, email: user.email }),
  });
}

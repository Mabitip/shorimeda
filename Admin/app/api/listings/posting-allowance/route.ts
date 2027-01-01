import { NextRequest, NextResponse } from "next/server";
import { isDatabaseConfigured } from "@/lib/db/pool";
import { corsPreflight, withCors } from "@/lib/api/cors";
import { authenticateMarketplaceUser } from "@/lib/auth/user-token";
import { getUserPostingAllowance } from "@/lib/listings/posting-policy";

export async function OPTIONS(req: NextRequest) {
  return corsPreflight(req);
}

export async function GET(req: NextRequest) {
  if (!isDatabaseConfigured()) {
    return withCors(
      req,
      NextResponse.json({ error: "Database not configured." }, { status: 503 })
    );
  }

  const user = await authenticateMarketplaceUser(req);
  if (!user) {
    return withCors(
      req,
      NextResponse.json({ error: "Authentication required." }, { status: 401 })
    );
  }

  const allowance = await getUserPostingAllowance(user.id);
  return withCors(req, NextResponse.json({ data: allowance }));
}

import { NextRequest, NextResponse } from "next/server";
import {
  authenticateMarketplaceUser,
  serializeMarketplaceUser,
} from "@/lib/auth/user-token";

export async function GET(req: NextRequest) {
  const user = await authenticateMarketplaceUser(req);
  if (!user) {
    return NextResponse.json({ error: "Unauthorized." }, { status: 401 });
  }
  return NextResponse.json({ data: { user: serializeMarketplaceUser(user) } });
}

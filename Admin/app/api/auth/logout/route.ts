import { NextResponse } from "next/server";
import { clearUserSessionCookie } from "@/lib/auth/user-token";

export async function POST() {
  const response = NextResponse.json({ data: { ok: true } });
  return clearUserSessionCookie(response);
}

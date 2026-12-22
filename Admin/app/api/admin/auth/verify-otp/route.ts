import { NextRequest, NextResponse } from "next/server";
import { z } from "zod";
import { verifyCsrfOrigin } from "@/lib/auth/session";
import { proxyBackendRequest } from "@/lib/api/backend-proxy";

const verifyOtpSchema = z.object({
  email: z.string().email(),
  otp: z.string().regex(/^\d{6}$/, "OTP must be 6 digits"),
});

export async function POST(req: NextRequest) {
  if (!verifyCsrfOrigin(req)) {
    return NextResponse.json({ error: "Invalid request origin." }, { status: 403 });
  }
  const body = await req.json().catch(() => null);
  const parsed = verifyOtpSchema.safeParse(body);
  if (!parsed.success) {
    return NextResponse.json(
      { error: parsed.error.issues[0]?.message ?? "Invalid OTP payload." },
      { status: 400 }
    );
  }

  const res = await proxyBackendRequest("/api/admin/auth/verify-otp", {
    method: "POST",
    body: parsed.data,
  });

  if (!res.ok) {
    return NextResponse.json(
      { error: res.error, endpointMissing: res.endpointMissing },
      { status: res.status }
    );
  }
  return NextResponse.json({ data: res.data ?? { verified: true } });
}

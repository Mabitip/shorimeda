import { NextRequest, NextResponse } from "next/server";
import { resetPasswordSchema } from "@/lib/validation/schemas";
import { verifyCsrfOrigin } from "@/lib/auth/session";
import { proxyBackendRequest } from "@/lib/api/backend-proxy";

export async function POST(req: NextRequest) {
  if (!verifyCsrfOrigin(req)) {
    return NextResponse.json({ error: "Invalid request origin." }, { status: 403 });
  }
  const body = await req.json().catch(() => null);
  const parsed = resetPasswordSchema.safeParse(body);
  if (!parsed.success) {
    return NextResponse.json(
      { error: parsed.error.issues[0]?.message ?? "Invalid reset payload." },
      { status: 400 }
    );
  }

  const res = await proxyBackendRequest("/api/admin/auth/reset-password", {
    method: "POST",
    body: {
      email: parsed.data.email,
      otp: parsed.data.otp,
      newPassword: parsed.data.newPassword,
    },
  });

  if (!res.ok) {
    return NextResponse.json(
      { error: res.error, endpointMissing: res.endpointMissing },
      { status: res.status }
    );
  }
  return NextResponse.json({
    data: { message: "Password updated successfully. You can now sign in." },
  });
}

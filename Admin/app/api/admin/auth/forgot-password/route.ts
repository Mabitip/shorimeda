import { NextRequest, NextResponse } from "next/server";
import { forgotPasswordSchema } from "@/lib/validation/schemas";
import { verifyCsrfOrigin } from "@/lib/auth/session";
import { proxyBackendRequest } from "@/lib/api/backend-proxy";

export async function POST(req: NextRequest) {
  if (!verifyCsrfOrigin(req)) {
    return NextResponse.json({ error: "Invalid request origin." }, { status: 403 });
  }
  const body = await req.json().catch(() => null);
  const parsed = forgotPasswordSchema.safeParse(body);
  if (!parsed.success) {
    return NextResponse.json(
      { error: parsed.error.issues[0]?.message ?? "Invalid email." },
      { status: 400 }
    );
  }

  const res = await proxyBackendRequest("/api/admin/auth/forgot-password", {
    method: "POST",
    body: parsed.data,
  });

  if (!res.ok) {
    return NextResponse.json(
      { error: res.error, endpointMissing: res.endpointMissing },
      { status: res.status }
    );
  }
  return NextResponse.json({
    data: {
      message:
        "If an administrator account matches that email, a verification code has been sent.",
    },
  });
}

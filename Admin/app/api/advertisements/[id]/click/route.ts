import { NextRequest, NextResponse } from "next/server";
import { corsPreflight, withCors } from "@/lib/api/cors";
import { getBearerTokenFromRequest, verifyUserToken } from "@/lib/auth/user-token";
import {
  recordAdvertisementEvent,
  validateDestinationUrl,
} from "@/lib/advertisements/ad-service";

export async function OPTIONS(req: NextRequest) {
  return corsPreflight(req);
}

export async function POST(
  req: NextRequest,
  context: { params: Promise<{ id: string }> }
) {
  try {
    const { id } = await context.params;
    const body = (await req.json().catch(() => ({}))) as Record<string, unknown>;
    const token = getBearerTokenFromRequest(req);
    const decoded = token ? verifyUserToken(token, "user_access") : null;
    const sessionId =
      typeof body.sessionId === "string" && body.sessionId.trim()
        ? body.sessionId.trim().slice(0, 64)
        : req.headers.get("x-session-id") || "anon_session";
    const placement = typeof body.placement === "string" ? body.placement.trim() : undefined;

    const result = await recordAdvertisementEvent({
      advertisementId: id,
      eventType: "click",
      userId: decoded?.sub ?? null,
      sessionId,
      placement,
    });

    if (!result) {
      return withCors(
        req,
        NextResponse.json(
          { success: false, message: "Advertisement not found" },
          { status: 404 }
        )
      );
    }

    const safeUrl = validateDestinationUrl(result.destinationUrl);
    return withCors(
      req,
      NextResponse.json({
        success: true,
        data: {
          ...result,
          destinationUrl: safeUrl.ok ? safeUrl.value : "/discover",
        },
      })
    );
  } catch (err) {
    console.error("[POST /api/advertisements/:id/click]", err);
    return withCors(
      req,
      NextResponse.json(
        { success: false, message: "Failed to record click" },
        { status: 500 }
      )
    );
  }
}

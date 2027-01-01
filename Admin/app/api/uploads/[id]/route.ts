import { NextRequest, NextResponse } from "next/server";
import { isDatabaseConfigured } from "@/lib/db/pool";
import { corsPreflight, withCors } from "@/lib/api/cors";
import { readUploadedMedia } from "@/lib/media/media-store";

export async function OPTIONS(req: NextRequest) {
  return corsPreflight(req);
}

export async function GET(
  req: NextRequest,
  context: { params: Promise<{ id: string }> }
) {
  if (!isDatabaseConfigured()) {
    return withCors(
      req,
      NextResponse.json({ error: "Database not configured." }, { status: 503 })
    );
  }

  const { id } = await context.params;
  const media = await readUploadedMedia(id, false);
  if (!media) {
    return withCors(
      req,
      NextResponse.json({ error: "Media not found." }, { status: 404 })
    );
  }

  const res = new NextResponse(new Uint8Array(media.content), {
    status: 200,
    headers: {
      "Content-Type": media.mimeType || "application/octet-stream",
      "Cache-Control": "public, max-age=31536000, immutable",
      "X-Content-Type-Options": "nosniff",
      "Access-Control-Allow-Origin": "*",
      "Access-Control-Allow-Methods": "GET, OPTIONS",
      "Cross-Origin-Resource-Policy": "cross-origin",
    },
  });
  return res;
}

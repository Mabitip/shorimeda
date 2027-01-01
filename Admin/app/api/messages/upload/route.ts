import path from "node:path";
import { NextRequest, NextResponse } from "next/server";
import { isDatabaseConfigured } from "@/lib/db/pool";
import { corsPreflight, withCors } from "@/lib/api/cors";
import { requireMarketplaceUser } from "@/lib/chat/chat-helpers";
import { saveUploadedMedia } from "@/lib/media/media-store";

const MIME_EXT: Record<string, { ext: string; maxBytes: number }> = {
  "image/jpeg": { ext: ".jpg", maxBytes: 5 * 1024 * 1024 },
  "image/jpg": { ext: ".jpg", maxBytes: 5 * 1024 * 1024 },
  "image/png": { ext: ".png", maxBytes: 5 * 1024 * 1024 },
  "image/webp": { ext: ".webp", maxBytes: 5 * 1024 * 1024 },
  "video/mp4": { ext: ".mp4", maxBytes: 25 * 1024 * 1024 },
  "video/quicktime": { ext: ".mov", maxBytes: 25 * 1024 * 1024 },
  "video/webm": { ext: ".webm", maxBytes: 25 * 1024 * 1024 },
  "audio/mp4": { ext: ".m4a", maxBytes: 10 * 1024 * 1024 },
  "audio/m4a": { ext: ".m4a", maxBytes: 10 * 1024 * 1024 },
  "audio/x-m4a": { ext: ".m4a", maxBytes: 10 * 1024 * 1024 },
  "audio/aac": { ext: ".aac", maxBytes: 10 * 1024 * 1024 },
  "audio/mpeg": { ext: ".mp3", maxBytes: 10 * 1024 * 1024 },
  "audio/ogg": { ext: ".ogg", maxBytes: 10 * 1024 * 1024 },
  "audio/wav": { ext: ".wav", maxBytes: 10 * 1024 * 1024 },
  "audio/webm": { ext: ".webm", maxBytes: 10 * 1024 * 1024 },
  "application/pdf": { ext: ".pdf", maxBytes: 10 * 1024 * 1024 },
  "application/msword": { ext: ".doc", maxBytes: 10 * 1024 * 1024 },
  "application/vnd.openxmlformats-officedocument.wordprocessingml.document": {
    ext: ".docx",
    maxBytes: 10 * 1024 * 1024,
  },
  "text/plain": { ext: ".txt", maxBytes: 2 * 1024 * 1024 },
};

const EXT_FALLBACK_MIME: Record<string, string> = {
  ".jpg": "image/jpeg",
  ".jpeg": "image/jpeg",
  ".png": "image/png",
  ".webp": "image/webp",
  ".mp4": "video/mp4",
  ".mov": "video/quicktime",
  ".webm": "video/webm",
  ".m4a": "audio/mp4",
  ".aac": "audio/aac",
  ".mp3": "audio/mpeg",
  ".ogg": "audio/ogg",
  ".wav": "audio/wav",
  ".pdf": "application/pdf",
  ".doc": "application/msword",
  ".docx": "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
  ".txt": "text/plain",
};

export async function OPTIONS(req: NextRequest) {
  return corsPreflight(req);
}

export async function POST(req: NextRequest) {
  if (!isDatabaseConfigured()) {
    return withCors(
      req,
      NextResponse.json({ error: "Database not configured." }, { status: 503 })
    );
  }
  const user = await requireMarketplaceUser(req);
  if (!user) {
    return withCors(
      req,
      NextResponse.json({ error: "Unauthorized." }, { status: 401 })
    );
  }

  const formData = await req.formData().catch(() => null);
  if (!formData) {
    return withCors(
      req,
      NextResponse.json({ error: "Invalid multipart form." }, { status: 400 })
    );
  }

  const files = [
    ...formData.getAll("files"),
    ...formData.getAll("images"),
    ...formData.getAll("file"),
  ].filter((item): item is File => item instanceof File);

  if (files.length === 0) {
    return withCors(
      req,
      NextResponse.json({ error: "No attachment files provided." }, { status: 400 })
    );
  }
  if (files.length > 6) {
    return withCors(
      req,
      NextResponse.json(
        { error: "Maximum 6 attachments per message." },
        { status: 400 }
      )
    );
  }

  const durationRaw = formData.get("durationSeconds");
  const durationSeconds =
    durationRaw != null && !Number.isNaN(Number(durationRaw))
      ? Math.max(0, Math.round(Number(durationRaw)))
      : null;

  const uploaded: Array<{
    fileUrl: string;
    fileType: string;
    fileSize: number;
    fileName?: string;
    durationSeconds?: number;
  }> = [];

  for (const file of files) {
    const extHint = path.extname(file.name || "").toLowerCase();
    let mime = (file.type || "").toLowerCase().trim();
    if (!mime || mime === "application/octet-stream") {
      mime = EXT_FALLBACK_MIME[extHint] ?? "";
    }

    const rule = MIME_EXT[mime];
    if (!rule) {
      return withCors(
        req,
        NextResponse.json(
          {
            error: `Unsupported file type (${mime || extHint || "unknown"}). Allowed: images, MP4/MOV video, M4A/MP3/AAC/WAV voice, PDF/DOC/DOCX/TXT.`,
          },
          { status: 400 }
        )
      );
    }

    if (file.size <= 0 || file.size > rule.maxBytes) {
      return withCors(
        req,
        NextResponse.json(
          {
            error: `File "${file.name}" exceeds maximum allowed size (${Math.round(rule.maxBytes / (1024 * 1024))} MB).`,
          },
          { status: 400 }
        )
      );
    }

    const buf = Buffer.from(await file.arrayBuffer());
    const stored = await saveUploadedMedia({
      ownerId: user.id,
      scope: "chat",
      mimeType: mime,
      fileName: file.name || `attachment${rule.ext}`,
      buffer: buf,
    });

    uploaded.push({
      fileUrl: stored.url,
      fileType: mime,
      fileSize: stored.sizeBytes,
      ...(file.name ? { fileName: file.name } : {}),
      ...(durationSeconds !== null ? { durationSeconds } : {}),
    });
  }

  return withCors(
    req,
    NextResponse.json({ data: { attachments: uploaded } }, { status: 201 })
  );
}

import crypto from "node:crypto";
import { dbQuery } from "@/lib/db/pool";

export type MediaScope = "product" | "avatar" | "chat" | "ad" | "private_receipt";

const IMAGE_EXT_MAP: Record<string, { ext: string; mime: string }> = {
  ".jpg": { ext: ".jpg", mime: "image/jpeg" },
  ".jpeg": { ext: ".jpg", mime: "image/jpeg" },
  ".png": { ext: ".png", mime: "image/png" },
  ".webp": { ext: ".webp", mime: "image/webp" },
  ".gif": { ext: ".gif", mime: "image/gif" },
};

export function detectUploadedImageMime(
  buf: Buffer,
  fileName?: string
): { mime: string; ext: string } | null {
  if (buf.length >= 3 && buf[0] === 0xff && buf[1] === 0xd8 && buf[2] === 0xff) {
    return { mime: "image/jpeg", ext: ".jpg" };
  }
  if (
    buf.length >= 8 &&
    buf[0] === 0x89 &&
    buf[1] === 0x50 &&
    buf[2] === 0x4e &&
    buf[3] === 0x47
  ) {
    return { mime: "image/png", ext: ".png" };
  }
  if (
    buf.length >= 12 &&
    buf.subarray(0, 4).toString("ascii") === "RIFF" &&
    buf.subarray(8, 12).toString("ascii") === "WEBP"
  ) {
    return { mime: "image/webp", ext: ".webp" };
  }
  if (buf.length >= 6 && buf.subarray(0, 4).toString("ascii") === "GIF8") {
    return { mime: "image/gif", ext: ".gif" };
  }
  const lower = (fileName || "").toLowerCase();
  for (const [ext, info] of Object.entries(IMAGE_EXT_MAP)) {
    if (lower.endsWith(ext) && buf.length > 0) {
      return { mime: info.mime, ext: info.ext };
    }
  }
  return null;
}

export async function saveUploadedMedia(params: {
  ownerId: string | null;
  scope: MediaScope;
  mimeType: string;
  fileName?: string | null;
  buffer: Buffer;
}): Promise<{ id: string; url: string; sizeBytes: number; mimeType: string }> {
  const id = `med-${crypto.randomUUID().replace(/-/g, "").slice(0, 16)}`;
  await dbQuery(
    `INSERT INTO uploaded_media (id, owner_id, scope, mime_type, size_bytes, file_name, content)
     VALUES ($1, $2, $3, $4, $5, $6, $7)`,
    [
      id,
      params.ownerId,
      params.scope,
      params.mimeType,
      params.buffer.length,
      params.fileName ?? null,
      params.buffer,
    ]
  );
  return {
    id,
    url: `/api/uploads/${id}`,
    sizeBytes: params.buffer.length,
    mimeType: params.mimeType,
  };
}

export async function readUploadedMedia(
  id: string,
  allowPrivateReceipt = false
): Promise<{
  id: string;
  scope: string;
  mimeType: string;
  fileName: string | null;
  content: Buffer;
} | null> {
  const res = await dbQuery<{
    id: string;
    scope: string;
    mime_type: string;
    file_name: string | null;
    content: Buffer;
  }>(
    `SELECT id, scope, mime_type, file_name, content
     FROM uploaded_media
     WHERE id = $1
       ${allowPrivateReceipt ? "" : "AND scope <> 'private_receipt'"}
     LIMIT 1`,
    [id]
  );
  const row = res.rows[0];
  if (!row) return null;
  return {
    id: row.id,
    scope: row.scope,
    mimeType: row.mime_type,
    fileName: row.file_name,
    content: row.content,
  };
}

import crypto from "node:crypto";
import fs from "node:fs";
import path from "node:path";
import { NextRequest, NextResponse } from "next/server";
import { requireAdminSession, verifyCsrfOrigin } from "@/lib/auth/session";

const MAX_BYTES = 5 * 1024 * 1024; // 5MB

function detectImageType(buf: Buffer): { ext: string; mime: string } | null {
  if (buf.length < 12) return null;
  // JPEG: FF D8 FF
  if (buf[0] === 0xff && buf[1] === 0xd8 && buf[2] === 0xff) {
    return { ext: ".jpg", mime: "image/jpeg" };
  }
  // PNG: 89 50 4E 47 0D 0A 1A 0A
  if (
    buf[0] === 0x89 &&
    buf[1] === 0x50 &&
    buf[2] === 0x4e &&
    buf[3] === 0x47 &&
    buf[4] === 0x0d &&
    buf[5] === 0x0a &&
    buf[6] === 0x1a &&
    buf[7] === 0x0a
  ) {
    return { ext: ".png", mime: "image/png" };
  }
  // WEBP: RIFF....WEBP
  if (
    buf.subarray(0, 4).toString("ascii") === "RIFF" &&
    buf.subarray(8, 12).toString("ascii") === "WEBP"
  ) {
    return { ext: ".webp", mime: "image/webp" };
  }
  return null;
}

function readPngDimensions(buf: Buffer): { width: number; height: number } | null {
  if (buf.length < 24) return null;
  return {
    width: buf.readUInt32BE(16),
    height: buf.readUInt32BE(20),
  };
}

export async function POST(req: NextRequest) {
  try {
    if (!verifyCsrfOrigin(req)) {
      return NextResponse.json({ message: "CSRF origin rejected" }, { status: 403 });
    }
    const { session, errorStatus, errorMessage } = await requireAdminSession("content:write");
    if (!session) {
      return NextResponse.json(
        { message: errorMessage || "Authentication required" },
        { status: errorStatus ?? 401 }
      );
    }

    const formData = await req.formData();
    const file = formData.get("file");
    if (!(file instanceof File)) {
      return NextResponse.json({ message: "No image file provided" }, { status: 400 });
    }
    if (file.size <= 0 || file.size > MAX_BYTES) {
      return NextResponse.json(
        { message: "Image must be between 1 byte and 5 MB" },
        { status: 400 }
      );
    }

    const buf = Buffer.from(await file.arrayBuffer());
    const detected = detectImageType(buf);
    if (!detected) {
      return NextResponse.json(
        { message: "Invalid image format. Only JPG, PNG, and WebP are supported." },
        { status: 400 }
      );
    }

    if (detected.ext === ".png") {
      const dims = readPngDimensions(buf);
      if (dims && (dims.width < 120 || dims.height < 80)) {
        return NextResponse.json(
          { message: "Image dimensions are too small (minimum 120x80)." },
          { status: 400 }
        );
      }
    }

    const uploadDir = path.join(process.cwd(), "public", "uploads", "ads");
    fs.mkdirSync(uploadDir, { recursive: true });
    const filename = `ad-${Date.now()}-${crypto.randomUUID().slice(0, 8)}${detected.ext}`;
    fs.writeFileSync(path.join(uploadDir, filename), buf);

    return NextResponse.json({
      success: true,
      url: `/uploads/ads/${filename}`,
      mimeType: detected.mime,
      sizeBytes: buf.length,
    });
  } catch (err) {
    console.error("[POST /api/admin/advertisements/upload]", err);
    return NextResponse.json(
      { message: "Failed to upload advertisement image" },
      { status: 500 }
    );
  }
}

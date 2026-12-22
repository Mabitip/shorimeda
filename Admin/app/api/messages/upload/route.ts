import crypto from "node:crypto";
import fs from "node:fs";
import path from "node:path";
import { NextRequest, NextResponse } from "next/server";
import { requireMarketplaceUser } from "@/lib/chat/chat-helpers";

const ALLOWED_MIME_TYPES = new Set([
  "image/jpeg",
  "image/jpg",
  "image/png",
  "image/webp",
]);
const MAX_FILE_BYTES = 5 * 1024 * 1024; // 5 MB max per chat image

export async function POST(req: NextRequest) {
  const user = await requireMarketplaceUser(req);
  if (!user) {
    return NextResponse.json({ error: "Unauthorized." }, { status: 401 });
  }

  const formData = await req.formData().catch(() => null);
  if (!formData) {
    return NextResponse.json({ error: "Invalid multipart form." }, { status: 400 });
  }

  const files = [
    ...formData.getAll("files"),
    ...formData.getAll("images"),
    ...formData.getAll("file"),
  ].filter((item): item is File => item instanceof File);

  if (files.length === 0) {
    return NextResponse.json({ error: "No attachment files provided." }, { status: 400 });
  }
  if (files.length > 6) {
    return NextResponse.json(
      { error: "Maximum 6 attachments per message." },
      { status: 400 }
    );
  }

  const uploadDir = path.join(process.cwd(), "public", "uploads", "chat");
  fs.mkdirSync(uploadDir, { recursive: true });

  const uploaded: Array<{
    fileUrl: string;
    fileType: string;
    fileSize: number;
  }> = [];

  for (const file of files) {
    const mime = (file.type || "image/jpeg").toLowerCase();
    if (!ALLOWED_MIME_TYPES.has(mime)) {
      return NextResponse.json(
        { error: `Unsupported file type (${mime}). Allowed: JPEG, PNG, WEBP.` },
        { status: 400 }
      );
    }
    if (file.size > MAX_FILE_BYTES) {
      return NextResponse.json(
        { error: "Attachment exceeds 5 MB limit." },
        { status: 400 }
      );
    }

    const ext = mime === "image/png" ? ".png" : mime === "image/webp" ? ".webp" : ".jpg";
    const safeName = `${Date.now()}-${crypto.randomUUID().slice(0, 8)}${ext}`;
    const buf = Buffer.from(await file.arrayBuffer());
    fs.writeFileSync(path.join(uploadDir, safeName), buf);
    uploaded.push({
      fileUrl: `/uploads/chat/${safeName}`,
      fileType: mime,
      fileSize: file.size,
    });
  }

  return NextResponse.json({ data: { attachments: uploaded } }, { status: 201 });
}

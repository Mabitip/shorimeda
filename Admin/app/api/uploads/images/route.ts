import { NextRequest, NextResponse } from "next/server";
import { isDatabaseConfigured } from "@/lib/db/pool";
import { corsPreflight, withCors } from "@/lib/api/cors";
import { authenticateMarketplaceUser } from "@/lib/auth/user-token";
import { detectUploadedImageMime, saveUploadedMedia } from "@/lib/media/media-store";

const MAX_IMAGE_BYTES = 8 * 1024 * 1024; // 8MB

export async function OPTIONS(req: NextRequest) {
  return corsPreflight(req);
}

/** Uploads up to 8 compressed product photos to DB-backed storage for Vercel & mobile safety. */
export async function POST(req: NextRequest) {
  if (!isDatabaseConfigured()) {
    return withCors(
      req,
      NextResponse.json({ error: "Database not configured." }, { status: 503 })
    );
  }

  const user = await authenticateMarketplaceUser(req);
  if (!user) {
    return withCors(
      req,
      NextResponse.json({ error: "Authentication required." }, { status: 401 })
    );
  }

  const formData = await req.formData().catch(() => null);
  if (!formData) {
    return withCors(
      req,
      NextResponse.json({ error: "Invalid multipart form data." }, { status: 400 })
    );
  }

  const files = [
    ...formData.getAll("images"),
    ...formData.getAll("files"),
    ...formData.getAll("image"),
    ...formData.getAll("file"),
  ].filter((item): item is File => item instanceof File);

  if (files.length === 0) {
    return withCors(
      req,
      NextResponse.json({ error: "Please select at least one image." }, { status: 400 })
    );
  }
  if (files.length > 8) {
    return withCors(
      req,
      NextResponse.json(
        { error: "Maximum 8 images can be uploaded per product." },
        { status: 400 }
      )
    );
  }

  const urls: string[] = [];
  for (const file of files) {
    if (file.size <= 0 || file.size > MAX_IMAGE_BYTES) {
      return withCors(
        req,
        NextResponse.json(
          { error: `Image "${file.name || "photo"}" must be under 8 MB.` },
          { status: 400 }
        )
      );
    }

    const buf = Buffer.from(await file.arrayBuffer());
    const detected = detectUploadedImageMime(buf, file.name);
    if (!detected) {
      return withCors(
        req,
        NextResponse.json(
          { error: "Unsupported image format. Use JPG, PNG, WebP, or GIF." },
          { status: 400 }
        )
      );
    }

    const saved = await saveUploadedMedia({
      ownerId: user.id,
      scope: "product",
      mimeType: detected.mime,
      fileName: file.name || `product${detected.ext}`,
      buffer: buf,
    });
    urls.push(saved.url);
  }

  return withCors(
    req,
    NextResponse.json(
      {
        data: { urls, images: urls },
        urls,
      },
      { status: 201 }
    )
  );
}

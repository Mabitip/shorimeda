import crypto from "node:crypto";
import fs from "node:fs/promises";
import path from "node:path";
import { readUploadedMedia, saveUploadedMedia } from "@/lib/media/media-store";

const PRIVATE_RECEIPT_ROOT = path.resolve(process.cwd(), ".private-receipts");
const MAX_RECEIPT_BYTES = 8 * 1024 * 1024; // 8 MB

export type ReceiptMimeType = "image/jpeg" | "image/png" | "application/pdf";

export interface ValidatedReceiptFile {
  buffer: Buffer;
  mimeType: ReceiptMimeType;
  ext: "jpg" | "png" | "pdf";
  sizeBytes: number;
  sha256: string;
  width?: number;
  height?: number;
}

function readPngDimensions(buf: Buffer): { width: number; height: number } | null {
  if (buf.length < 24) return null;
  const width = buf.readUInt32BE(16);
  const height = buf.readUInt32BE(20);
  if (!width || !height) return null;
  return { width, height };
}

function readJpegDimensions(buf: Buffer): { width: number; height: number } | null {
  let offset = 2;
  while (offset + 9 < buf.length) {
    if (buf[offset] !== 0xff) break;
    const marker = buf[offset + 1];
    if (
      marker === 0xc0 ||
      marker === 0xc1 ||
      marker === 0xc2 ||
      marker === 0xc3
    ) {
      const height = buf.readUInt16BE(offset + 5);
      const width = buf.readUInt16BE(offset + 7);
      if (width > 0 && height > 0) return { width, height };
      return null;
    }
    if (marker === 0xd8 || marker === 0xd9 || (marker >= 0xd0 && marker <= 0xd7)) {
      offset += 2;
      continue;
    }
    const segLen = buf.readUInt16BE(offset + 2);
    if (segLen < 2) break;
    offset += 2 + segLen;
  }
  return null;
}

/** Validates receipt file magic signatures, dimensions, and size against spoofing or corruption. */
export function validateReceiptBuffer(buffer: Buffer): ValidatedReceiptFile {
  if (!buffer || buffer.length < 32) {
    throw new ReceiptValidationError(
      "EMPTY_OR_CORRUPTED_FILE",
      "Receipt file is empty or too small to be a valid payment receipt."
    );
  }
  if (buffer.length > MAX_RECEIPT_BYTES) {
    throw new ReceiptValidationError(
      "FILE_TOO_LARGE",
      "Receipt file exceeds the 8 MB maximum limit."
    );
  }

  let mimeType: ReceiptMimeType | null = null;
  let ext: "jpg" | "png" | "pdf" | null = null;
  let width: number | undefined;
  let height: number | undefined;

  if (buffer[0] === 0xff && buffer[1] === 0xd8 && buffer[2] === 0xff) {
    mimeType = "image/jpeg";
    ext = "jpg";
    const dims = readJpegDimensions(buffer);
    if (dims) {
      width = dims.width;
      height = dims.height;
    }
  } else if (
    buffer[0] === 0x89 &&
    buffer[1] === 0x50 &&
    buffer[2] === 0x4e &&
    buffer[3] === 0x47
  ) {
    mimeType = "image/png";
    ext = "png";
    const dims = readPngDimensions(buffer);
    if (dims) {
      width = dims.width;
      height = dims.height;
    }
  } else if (buffer.subarray(0, 5).toString("ascii") === "%PDF-") {
    mimeType = "application/pdf";
    ext = "pdf";
  }

  if (!mimeType || !ext) {
    throw new ReceiptValidationError(
      "UNSUPPORTED_FILE_TYPE",
      "Only JPG, JPEG, PNG, or PDF payment receipts are supported."
    );
  }

  if (mimeType !== "application/pdf" && width !== undefined && height !== undefined) {
    if (width < 120 || height < 120) {
      throw new ReceiptValidationError(
        "IMAGE_TOO_SMALL",
        "Receipt image resolution is too low to read transaction details. Please upload a clearer screenshot."
      );
    }
  }

  const sha256 = crypto.createHash("sha256").update(buffer).digest("hex");
  return {
    buffer,
    mimeType,
    ext,
    sizeBytes: buffer.length,
    sha256,
    width,
    height,
  };
}

export async function savePrivateReceiptFile(
  file: ValidatedReceiptFile
): Promise<string> {
  try {
    const stored = await saveUploadedMedia({
      ownerId: null,
      scope: "private_receipt",
      mimeType: file.mimeType,
      fileName: `receipt.${file.ext}`,
      buffer: file.buffer,
    });
    return `db:${stored.id}`;
  } catch {
    const now = new Date();
    const folder = `${now.getUTCFullYear()}${String(now.getUTCMonth() + 1).padStart(2, "0")}`;
    const fileName = `rec-${crypto.randomUUID()}.${file.ext}`;
    const relKey = `${folder}/${fileName}`;
    const absPath = resolvePrivateReceiptPath(relKey);
    await fs.mkdir(path.dirname(absPath), { recursive: true });
    await fs.writeFile(absPath, file.buffer);
    return relKey;
  }
}

export function resolvePrivateReceiptPath(storageKey: string): string {
  const cleaned = storageKey.replace(/^\/+/, "").replace(/\\/g, "/");
  const absPath = path.resolve(PRIVATE_RECEIPT_ROOT, cleaned);
  if (!absPath.startsWith(PRIVATE_RECEIPT_ROOT + path.sep)) {
    throw new ReceiptValidationError(
      "INVALID_STORAGE_KEY",
      "Invalid receipt storage path."
    );
  }
  return absPath;
}

export async function readPrivateReceiptFile(
  storageKey: string
): Promise<Buffer | null> {
  if (storageKey.startsWith("db:")) {
    const id = storageKey.slice(3);
    const media = await readUploadedMedia(id, true).catch(() => null);
    if (media) return media.content;
    return null;
  }
  try {
    const absPath = resolvePrivateReceiptPath(storageKey);
    return await fs.readFile(absPath);
  } catch {
    return null;
  }
}

export class ReceiptValidationError extends Error {
  code: string;
  constructor(code: string, message: string) {
    super(message);
    this.code = code;
  }
}

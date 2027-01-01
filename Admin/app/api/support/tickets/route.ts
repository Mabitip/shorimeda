import crypto from "node:crypto";
import { NextRequest, NextResponse } from "next/server";
import { dbQuery, isDatabaseConfigured } from "@/lib/db/pool";
import { corsPreflight, withCors } from "@/lib/api/cors";
import { authenticateMarketplaceUser } from "@/lib/auth/user-token";

export async function OPTIONS(req: NextRequest) {
  return corsPreflight(req);
}

export async function POST(req: NextRequest) {
  if (!isDatabaseConfigured()) {
    return NextResponse.json({ error: "Database not configured." }, { status: 503 });
  }
  const user = await authenticateMarketplaceUser(req).catch(() => null);
  const body = (await req.json().catch(() => null)) as Record<string, unknown> | null;
  const category = String(body?.category ?? "General").trim();
  const subject = String(body?.subject ?? "").trim();
  const description = String(body?.description ?? "").trim();
  const referenceId = String(body?.referenceId ?? "").trim() || null;

  if (!subject || !description) {
    return NextResponse.json(
      { error: "Subject and description are required." },
      { status: 400 }
    );
  }

  const id = `tkt-${crypto.randomUUID().slice(0, 8)}`;
  await dbQuery(
    `INSERT INTO support_tickets (id, user_id, category, subject, description, reference_id)
     VALUES ($1, $2, $3, $4, $5, $6)`,
    [id, user?.id ?? null, category, subject, description, referenceId]
  );

  return withCors(
    req,
    NextResponse.json(
      {
        data: {
          ticketId: id,
          message: `Support ticket ${id} submitted. Our team will respond shortly.`,
        },
      },
      { status: 201 }
    )
  );
}

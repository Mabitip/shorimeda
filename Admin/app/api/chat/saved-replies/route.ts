import crypto from "node:crypto";
import { NextRequest, NextResponse } from "next/server";
import { dbQuery, isDatabaseConfigured } from "@/lib/db/pool";
import { requireMarketplaceUser } from "@/lib/chat/chat-helpers";

const DEFAULT_REPLIES = [
  {
    id: "tpl-available",
    title: "Available",
    content: "Yes, this product is available.",
    isDefault: true,
  },
  {
    id: "tpl-negotiable",
    title: "Negotiable",
    content: "The price is negotiable.",
    isDefault: true,
  },
  {
    id: "tpl-rental-period",
    title: "Rental Period",
    content: "Please tell me your preferred rental period.",
    isDefault: true,
  },
  {
    id: "tpl-contact",
    title: "Contact",
    content: "You can contact me for more information.",
    isDefault: true,
  },
];

export async function GET(req: NextRequest) {
  if (!isDatabaseConfigured()) {
    return NextResponse.json({ error: "Database not configured." }, { status: 503 });
  }
  const user = await requireMarketplaceUser(req);
  if (!user) return NextResponse.json({ error: "Unauthorized." }, { status: 401 });

  const res = await dbQuery<{
    id: string;
    title: string;
    content: string;
    createdAt: string;
  }>(
    `SELECT id, title, content, created_at AS "createdAt"
     FROM seller_saved_replies
     WHERE user_id = $1
     ORDER BY sort_order ASC, created_at DESC
     LIMIT 30`,
    [user.id]
  );

  return NextResponse.json({
    data: {
      items: [
        ...res.rows.map((r) => ({ ...r, isDefault: false })),
        ...DEFAULT_REPLIES,
      ],
    },
  });
}

export async function POST(req: NextRequest) {
  if (!isDatabaseConfigured()) {
    return NextResponse.json({ error: "Database not configured." }, { status: 503 });
  }
  const user = await requireMarketplaceUser(req);
  if (!user) return NextResponse.json({ error: "Unauthorized." }, { status: 401 });

  const body = (await req.json().catch(() => null)) as Record<string, unknown> | null;
  const title = String(body?.title ?? "").trim().slice(0, 60);
  const content = String(body?.content ?? "").trim().slice(0, 400);
  if (!title || !content) {
    return NextResponse.json(
      { error: "Title and reply text are required." },
      { status: 400 }
    );
  }

  const id = `rep-${crypto.randomUUID().slice(0, 10)}`;
  const inserted = await dbQuery(
    `INSERT INTO seller_saved_replies (id, user_id, title, content)
     VALUES ($1, $2, $3, $4)
     RETURNING id, title, content, created_at AS "createdAt"`,
    [id, user.id, title, content]
  );

  return NextResponse.json(
    { data: { ...inserted.rows[0], isDefault: false } },
    { status: 201 }
  );
}

import { NextRequest, NextResponse } from "next/server";
import { dbQuery, isDatabaseConfigured } from "@/lib/db/pool";
import { corsPreflight, withCors } from "@/lib/api/cors";

export async function OPTIONS(req: NextRequest) {
  return corsPreflight(req);
}

export async function GET(req: NextRequest) {
  let faqs: unknown[] = [];
  if (isDatabaseConfigured()) {
    const res = await dbQuery<{ faqs: unknown[] }>(
      `SELECT faqs FROM cms_content WHERE id = 'default' LIMIT 1`
    ).catch(() => ({ rows: [] as Array<{ faqs: unknown[] }> }));
    if (Array.isArray(res.rows[0]?.faqs)) {
      faqs = res.rows[0].faqs;
    }
  }

  return withCors(
    req,
    NextResponse.json({
      data: {
        channels: [
          {
            type: "email",
            label: "Email Support",
            value: "support@shiromeda.et",
            actionUrl: "mailto:support@shiromeda.et",
          },
          {
            type: "phone",
            label: "Customer Care Phone",
            value: "+251 11 000 0000",
            actionUrl: "tel:+251110000000",
          },
        ],
        faqs,
      },
    })
  );
}

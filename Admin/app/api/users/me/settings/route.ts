import { NextRequest, NextResponse } from "next/server";
import { dbQuery, isDatabaseConfigured } from "@/lib/db/pool";
import { corsPreflight, withCors } from "@/lib/api/cors";
import { authenticateMarketplaceUser } from "@/lib/auth/user-token";

export async function OPTIONS(req: NextRequest) {
  return corsPreflight(req);
}

export async function GET(req: NextRequest) {
  if (!isDatabaseConfigured()) {
    return NextResponse.json({ error: "Database not configured." }, { status: 503 });
  }
  const user = await authenticateMarketplaceUser(req);
  if (!user) {
    return NextResponse.json({ error: "Unauthorized." }, { status: 401 });
  }

  const res = await dbQuery<{
    profileVisibility: string;
    showPhoneOnListings: boolean;
    showLocation: boolean;
    locationVisibility: string;
    notificationPrivacy: boolean;
    preferredLanguage: string;
  }>(
    `SELECT
       profile_visibility AS "profileVisibility",
       show_phone_on_listings AS "showPhoneOnListings",
       show_location AS "showLocation",
       location_visibility AS "locationVisibility",
       notification_privacy AS "notificationPrivacy",
       preferred_language AS "preferredLanguage"
     FROM user_settings WHERE user_id = $1 LIMIT 1`,
    [user.id]
  );

  return withCors(
    req,
    NextResponse.json({
      data: res.rows[0] ?? {
        profileVisibility: "public",
        showPhoneOnListings: true,
        showLocation: true,
        locationVisibility: "city_only",
        notificationPrivacy: false,
        preferredLanguage: "en",
      },
    })
  );
}

async function upsertSettings(req: NextRequest) {
  if (!isDatabaseConfigured()) {
    return NextResponse.json({ error: "Database not configured." }, { status: 503 });
  }
  const user = await authenticateMarketplaceUser(req);
  if (!user) {
    return NextResponse.json({ error: "Unauthorized." }, { status: 401 });
  }

  const body = (await req.json().catch(() => null)) as Record<string, unknown> | null;
  if (!body) {
    return NextResponse.json({ error: "Invalid JSON body." }, { status: 400 });
  }

  const res = await dbQuery(
    `INSERT INTO user_settings (
       user_id, profile_visibility, show_phone_on_listings, show_location,
       location_visibility, notification_privacy, preferred_language, updated_at
     ) VALUES ($1, $2, $3, $4, $5, $6, $7, NOW())
     ON CONFLICT (user_id) DO UPDATE SET
       profile_visibility = EXCLUDED.profile_visibility,
       show_phone_on_listings = EXCLUDED.show_phone_on_listings,
       show_location = EXCLUDED.show_location,
       location_visibility = EXCLUDED.location_visibility,
       notification_privacy = EXCLUDED.notification_privacy,
       preferred_language = EXCLUDED.preferred_language,
       updated_at = NOW()
     RETURNING
       profile_visibility AS "profileVisibility",
       show_phone_on_listings AS "showPhoneOnListings",
       show_location AS "showLocation",
       location_visibility AS "locationVisibility",
       notification_privacy AS "notificationPrivacy",
       preferred_language AS "preferredLanguage"`,
    [
      user.id,
      typeof body.profileVisibility === "string" ? body.profileVisibility : "public",
      typeof body.showPhoneOnListings === "boolean" ? body.showPhoneOnListings : true,
      typeof body.showLocation === "boolean" ? body.showLocation : true,
      typeof body.locationVisibility === "string" ? body.locationVisibility : "city_only",
      typeof body.notificationPrivacy === "boolean" ? body.notificationPrivacy : false,
      typeof body.preferredLanguage === "string" ? body.preferredLanguage : "en",
    ]
  );

  return withCors(req, NextResponse.json({ data: res.rows[0] }));
}

export const PATCH = upsertSettings;
export const PUT = upsertSettings;

import crypto from "node:crypto";
import { dbQuery } from "@/lib/db/pool";
import { getOrLoadCached, invalidateCachePrefix } from "@/lib/cache/server-cache";

declare global {
  var __shiromedaLastAdSyncAt: number | undefined;
}

export const AD_DISPLAY_STYLES = [
  "hero_banner",
  "minimal_banner",
  "split_card",
  "compact_card",
  "full_campaign_banner",
  "category_promo",
  "product_promo",
  "floating_card",
] as const;

export type AdDisplayStyle = (typeof AD_DISPLAY_STYLES)[number];

export const AD_PLACEMENTS = [
  "HOME_TOP",
  "HOME_PROMO",
  "BETWEEN_LISTINGS",
  "RENT_SECTION",
  "BUY_SECTION",
  "EXPLORE_SECTION",
  "CATEGORY_PAGE",
  "DISCOVERY_SECTION",
  "SEARCH_RESULTS",
] as const;

export type AdPlacement = (typeof AD_PLACEMENTS)[number];

export const AD_STATUSES = [
  "draft",
  "pending_approval",
  "scheduled",
  "active",
  "paused",
  "expired",
  "archived",
] as const;

export type AdStatus = (typeof AD_STATUSES)[number];

export const AD_AUDIENCES = [
  "all",
  "registered",
  "guest",
  "buyers",
  "vendors",
  "rental_interested",
  "sale_interested",
  "locations",
  "categories",
] as const;

export type AdAudienceType = (typeof AD_AUDIENCES)[number];

export interface AdDesignConfig {
  presetTheme?: string;
  textAlign?: "left" | "center" | "right";
  imagePosition?: "left" | "right" | "top" | "background";
  textPosition?: "left" | "right" | "bottom" | "center";
  backgroundColor?: string;
  textColor?: string;
  buttonColor?: string;
  buttonTextColor?: string;
  borderRadius?: number;
  overlayIntensity?: number;
  bannerHeight?: number;
  focalPointX?: number;
  focalPointY?: number;
  badgeText?: string;
  priceText?: string;
}

export interface AdTargetAudience {
  audience: AdAudienceType;
  locations?: string[];
  categories?: string[];
}

export const AD_PRESET_THEMES: Record<
  string,
  {
    label: string;
    backgroundColor: string;
    textColor: string;
    buttonColor: string;
    buttonTextColor: string;
    overlayIntensity: number;
  }
> = {
  shiromeda_green_gold: {
    label: "Shiromeda Green & Gold",
    backgroundColor: "#0E4B30",
    textColor: "#FFFFFF",
    buttonColor: "#D99B26",
    buttonTextColor: "#1B1B1B",
    overlayIntensity: 0.45,
  },
  elegant_white: {
    label: "Elegant White",
    backgroundColor: "#FFFFFF",
    textColor: "#202820",
    buttonColor: "#0E4B30",
    buttonTextColor: "#FFFFFF",
    overlayIntensity: 0.12,
  },
  premium_dark: {
    label: "Premium Dark",
    backgroundColor: "#162920",
    textColor: "#FFFFFF",
    buttonColor: "#D99B26",
    buttonTextColor: "#1B1B1B",
    overlayIntensity: 0.58,
  },
  modern_minimal: {
    label: "Modern Minimal",
    backgroundColor: "#F8F9F7",
    textColor: "#202820",
    buttonColor: "#0E4B30",
    buttonTextColor: "#FFFFFF",
    overlayIntensity: 0.1,
  },
  ethiopian_heritage: {
    label: "Ethiopian Heritage",
    backgroundColor: "#FAF7F0",
    textColor: "#202820",
    buttonColor: "#D99B26",
    buttonTextColor: "#1B1B1B",
    overlayIntensity: 0.15,
  },
};

export const PLACEMENT_SUPPORTED_STYLES: Record<AdPlacement, AdDisplayStyle[]> = {
  HOME_TOP: ["hero_banner", "minimal_banner", "full_campaign_banner"],
  HOME_PROMO: ["split_card", "compact_card", "full_campaign_banner", "category_promo", "product_promo", "floating_card"],
  BETWEEN_LISTINGS: ["compact_card", "minimal_banner", "split_card", "product_promo"],
  RENT_SECTION: ["split_card", "hero_banner", "compact_card", "product_promo", "minimal_banner"],
  BUY_SECTION: ["compact_card", "split_card", "product_promo", "hero_banner", "minimal_banner"],
  EXPLORE_SECTION: ["full_campaign_banner", "category_promo", "split_card", "hero_banner", "compact_card"],
  CATEGORY_PAGE: ["category_promo", "minimal_banner", "compact_card"],
  DISCOVERY_SECTION: ["split_card", "compact_card", "category_promo", "product_promo"],
  SEARCH_RESULTS: ["compact_card", "minimal_banner", "product_promo"],
};

function parseHexRgb(hex: string): [number, number, number] | null {
  const cleaned = hex.trim().replace(/^#/, "");
  if (!/^[0-9a-fA-F]{6}$/.test(cleaned)) return null;
  const r = parseInt(cleaned.slice(0, 2), 16) / 255;
  const g = parseInt(cleaned.slice(2, 4), 16) / 255;
  const b = parseInt(cleaned.slice(4, 6), 16) / 255;
  return [r, g, b];
}

function relativeLuminance([r, g, b]: [number, number, number]): number {
  const toLinear = (c: number) =>
    c <= 0.03928 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4);
  return 0.2126 * toLinear(r) + 0.7152 * toLinear(g) + 0.0722 * toLinear(b);
}

export function getContrastRatio(hexA: string, hexB: string): number {
  const rgbA = parseHexRgb(hexA);
  const rgbB = parseHexRgb(hexB);
  if (!rgbA || !rgbB) return 0;
  const lumA = relativeLuminance(rgbA);
  const lumB = relativeLuminance(rgbB);
  const brighter = Math.max(lumA, lumB);
  const darker = Math.min(lumA, lumB);
  return (brighter + 0.05) / (darker + 0.05);
}

export function validateDestinationUrl(raw: string): { ok: boolean; value: string; error?: string } {
  const value = raw.trim();
  if (!value) {
    return { ok: true, value: "/discover" };
  }
  const lower = value.toLowerCase();
  if (
    lower.startsWith("javascript:") ||
    lower.startsWith("data:") ||
    lower.startsWith("vbscript:") ||
    lower.startsWith("file:")
  ) {
    return { ok: false, value, error: "Unsafe destination URL scheme is not allowed." };
  }
  if (value.startsWith("/") && !value.startsWith("//")) {
    return { ok: true, value };
  }
  try {
    const parsed = new URL(value);
    if (parsed.protocol !== "https:") {
      return { ok: false, value, error: "External destination URLs must use HTTPS." };
    }
    return { ok: true, value: parsed.toString() };
  } catch {
    return { ok: false, value, error: "Destination URL must be a valid internal /path or https:// URL." };
  }
}

export function sanitizeDesignConfig(input: Partial<AdDesignConfig> | undefined): {
  ok: boolean;
  config: AdDesignConfig;
  error?: string;
} {
  const presetKey =
    input?.presetTheme && AD_PRESET_THEMES[input.presetTheme]
      ? input.presetTheme
      : "shiromeda_green_gold";
  const preset = AD_PRESET_THEMES[presetKey];

  const backgroundColor = input?.backgroundColor || preset.backgroundColor;
  const textColor = input?.textColor || preset.textColor;
  const buttonColor = input?.buttonColor || preset.buttonColor;
  const buttonTextColor = input?.buttonTextColor || preset.buttonTextColor;

  if (getContrastRatio(backgroundColor, textColor) < 3.0) {
    return {
      ok: false,
      config: {},
      error: "Text color contrast against background is too low to read cleanly.",
    };
  }
  if (getContrastRatio(buttonColor, buttonTextColor) < 2.6) {
    return {
      ok: false,
      config: {},
      error: "CTA button text color contrast against button background is too low.",
    };
  }

  const borderRadius = Math.min(28, Math.max(4, Number(input?.borderRadius ?? 16)));
  const overlayIntensity = Math.min(0.85, Math.max(0, Number(input?.overlayIntensity ?? preset.overlayIntensity)));
  const bannerHeight = Math.min(280, Math.max(96, Number(input?.bannerHeight ?? 172)));
  const focalPointX = Math.min(1, Math.max(0, Number(input?.focalPointX ?? 0.5)));
  const focalPointY = Math.min(1, Math.max(0, Number(input?.focalPointY ?? 0.5)));

  return {
    ok: true,
    config: {
      presetTheme: presetKey,
      textAlign: input?.textAlign ?? "left",
      imagePosition: input?.imagePosition ?? "background",
      textPosition: input?.textPosition ?? "left",
      backgroundColor,
      textColor,
      buttonColor,
      buttonTextColor,
      borderRadius,
      overlayIntensity,
      bannerHeight,
      focalPointX,
      focalPointY,
      badgeText: (input?.badgeText ?? "").trim().slice(0, 32),
      priceText: (input?.priceText ?? "").trim().slice(0, 32),
    },
  };
}

export async function getAdvertisementSettings() {
  const { value } = await getOrLoadCached("ads:settings", 60_000, async () => {
    const res = await dbQuery<{
      id: string;
      max_ads_per_placement: number;
      rotation_interval_seconds: number;
      auto_activate_scheduled: boolean;
      auto_expire_ended: boolean;
      enable_floating_promo: boolean;
      analytics_retention_days: number;
      require_approval: boolean;
      updated_at: string;
    }>(`SELECT * FROM advertisement_settings WHERE id = 'default' LIMIT 1`);
    const row = res.rows[0];
    if (!row) {
      return {
        maxAdsPerPlacement: 5,
        rotationIntervalSeconds: 5,
        autoActivateScheduled: true,
        autoExpireEnded: true,
        enableFloatingPromo: true,
        analyticsRetentionDays: 90,
        requireApproval: false,
        updatedAt: new Date().toISOString(),
      };
    }
    return {
      maxAdsPerPlacement: row.max_ads_per_placement,
      rotationIntervalSeconds: row.rotation_interval_seconds,
      autoActivateScheduled: row.auto_activate_scheduled,
      autoExpireEnded: row.auto_expire_ended,
      enableFloatingPromo: row.enable_floating_promo,
      analyticsRetentionDays: row.analytics_retention_days,
      requireApproval: row.require_approval,
      updatedAt: row.updated_at,
    };
  });
  return value;
}

export async function updateAdvertisementSettings(payload: Record<string, unknown>) {
  const maxAdsPerPlacement = Math.min(20, Math.max(1, Number(payload.maxAdsPerPlacement ?? 5)));
  const rotationIntervalSeconds = Math.min(30, Math.max(2, Number(payload.rotationIntervalSeconds ?? 5)));
  const autoActivateScheduled = payload.autoActivateScheduled !== false;
  const autoExpireEnded = payload.autoExpireEnded !== false;
  const enableFloatingPromo = payload.enableFloatingPromo !== false;
  const analyticsRetentionDays = Math.min(365, Math.max(7, Number(payload.analyticsRetentionDays ?? 90)));
  const requireApproval = payload.requireApproval === true;

  await dbQuery(
    `INSERT INTO advertisement_settings (
       id, max_ads_per_placement, rotation_interval_seconds,
       auto_activate_scheduled, auto_expire_ended, enable_floating_promo,
       analytics_retention_days, require_approval, updated_at
     ) VALUES ('default', $1, $2, $3, $4, $5, $6, $7, NOW())
     ON CONFLICT (id) DO UPDATE SET
       max_ads_per_placement = EXCLUDED.max_ads_per_placement,
       rotation_interval_seconds = EXCLUDED.rotation_interval_seconds,
       auto_activate_scheduled = EXCLUDED.auto_activate_scheduled,
       auto_expire_ended = EXCLUDED.auto_expire_ended,
       enable_floating_promo = EXCLUDED.enable_floating_promo,
       analytics_retention_days = EXCLUDED.analytics_retention_days,
       require_approval = EXCLUDED.require_approval,
       updated_at = NOW()`,
    [
      maxAdsPerPlacement,
      rotationIntervalSeconds,
      autoActivateScheduled,
      autoExpireEnded,
      enableFloatingPromo,
      analyticsRetentionDays,
      requireApproval,
    ]
  );
  invalidateCachePrefix("ads:");
  return getAdvertisementSettings();
}

export async function syncScheduledAndExpiredAds(force = false) {
  const now = Date.now();
  if (!force && global.__shiromedaLastAdSyncAt && now - global.__shiromedaLastAdSyncAt < 30_000) {
    return { activated: 0, expired: 0 };
  }
  global.__shiromedaLastAdSyncAt = now;

  const settings = await getAdvertisementSettings();
  let activated = 0;
  let expired = 0;

  const tasks: Promise<void>[] = [];
  if (settings.autoActivateScheduled) {
    tasks.push(
      dbQuery<{ id: string }>(
        `UPDATE advertisements
         SET status = 'active', updated_at = NOW()
         WHERE status = 'scheduled'
           AND start_at IS NOT NULL
           AND start_at <= NOW()
           AND (end_at IS NULL OR end_at > NOW())
         RETURNING id`
      ).then((r) => {
        activated = r.rows.length;
      })
    );
  }
  if (settings.autoExpireEnded) {
    tasks.push(
      dbQuery<{ id: string }>(
        `UPDATE advertisements
         SET status = 'expired', updated_at = NOW()
         WHERE status IN ('active', 'scheduled')
           AND end_at IS NOT NULL
           AND end_at <= NOW()
         RETURNING id`
      ).then((r) => {
        expired = r.rows.length;
      })
    );
  }
  await Promise.all(tasks);

  if (activated > 0 || expired > 0) {
    invalidateCachePrefix("ads:active:");
  }
  return { activated, expired };
}

export async function queryActiveAdvertisements(params: {
  placement?: string;
  audience?: string;
  location?: string;
  category?: string;
  isGuest?: boolean;
  limit?: number;
}) {
  const cacheKey = `ads:active:${params.placement ?? ""}:${params.audience ?? ""}:${params.location ?? ""}:${params.category ?? ""}:${params.isGuest ? "g" : "u"}:${params.limit ?? ""}`;
  const { value } = await getOrLoadCached(cacheKey, 30_000, async () => {
    await syncScheduledAndExpiredAds();
    const settings = await getAdvertisementSettings();
    const maxLimit = Math.min(
      settings.maxAdsPerPlacement,
      Math.max(1, params.limit ?? settings.maxAdsPerPlacement)
    );

    const conds: string[] = [
      `status = 'active'`,
      `(start_at IS NULL OR start_at <= NOW())`,
      `(end_at IS NULL OR end_at > NOW())`,
    ];
    const vals: unknown[] = [];

    if (params.placement) {
      vals.push(params.placement);
      conds.push(`placement = $${vals.length}`);
    }

    if (!settings.enableFloatingPromo) {
      conds.push(`display_style <> 'floating_card'`);
    }

    if (params.isGuest === true) {
      conds.push(
        `COALESCE(target_audience->>'audience', 'all') IN ('all', 'guest', 'buyers', 'rental_interested', 'sale_interested')`
      );
    } else if (params.audience && params.audience !== "all") {
      vals.push(params.audience);
      conds.push(
        `COALESCE(target_audience->>'audience', 'all') IN ('all', $${vals.length})`
      );
    }

    if (params.location) {
      vals.push(params.location);
      conds.push(
        `(jsonb_array_length(COALESCE(target_audience->'locations', '[]'::jsonb)) = 0
          OR COALESCE(target_audience->'locations', '[]'::jsonb) ? $${vals.length})`
      );
    }

    if (params.category) {
      vals.push(params.category);
      conds.push(
        `(jsonb_array_length(COALESCE(target_audience->'categories', '[]'::jsonb)) = 0
          OR COALESCE(target_audience->'categories', '[]'::jsonb) ? $${vals.length})`
      );
    }

    vals.push(maxLimit);
    const res = await dbQuery(
      `SELECT
         id, title, slogan, description,
         image_url AS "imageUrl",
         mobile_image_url AS "mobileImageUrl",
         destination_url AS "destinationUrl",
         button_text AS "buttonText",
         display_style AS "displayStyle",
         design_config AS "designConfig",
         placement,
         target_audience AS "targetAudience",
         status, priority,
         display_order AS "displayOrder",
         start_at AS "startAt",
         end_at AS "endAt",
         timezone,
         created_at AS "createdAt"
       FROM advertisements
       WHERE ${conds.join(" AND ")}
       ORDER BY priority DESC, display_order ASC, created_at DESC
       LIMIT $${vals.length}`,
      vals
    );

    return {
      items: res.rows,
      rotationIntervalSeconds: settings.rotationIntervalSeconds,
    };
  });

  return value;
}

export async function recordAdvertisementEvent(params: {
  advertisementId: string;
  eventType: "impression" | "click";
  userId?: string | null;
  sessionId: string;
  placement?: string;
}) {
  const adRes = await dbQuery<{ id: string; destination_url: string; placement: string }>(
    `SELECT id, destination_url, placement
     FROM advertisements
     WHERE id = $1
     LIMIT 1`,
    [params.advertisementId]
  );
  if (!adRes.rows[0]) {
    return null;
  }

  const placement = params.placement || adRes.rows[0].placement || "HOME_TOP";
  const eventId = `adev_${crypto.randomUUID().replace(/-/g, "").slice(0, 16)}`;

  if (params.eventType === "impression") {
    await dbQuery(
      `INSERT INTO advertisement_analytics (
         id, advertisement_id, event_type, user_id, session_id, placement, event_date
       ) VALUES ($1, $2, 'impression', $3, $4, $5, CURRENT_DATE)
       ON CONFLICT (advertisement_id, COALESCE(user_id, session_id), placement, event_date)
       WHERE event_type = 'impression'
       DO NOTHING`,
      [eventId, params.advertisementId, params.userId ?? null, params.sessionId, placement]
    );
  } else {
    await dbQuery(
      `INSERT INTO advertisement_analytics (
         id, advertisement_id, event_type, user_id, session_id, placement, event_date
       ) VALUES ($1, $2, 'click', $3, $4, $5, CURRENT_DATE)`,
      [eventId, params.advertisementId, params.userId ?? null, params.sessionId, placement]
    );
  }

  return {
    recorded: true,
    advertisementId: params.advertisementId,
    destinationUrl: adRes.rows[0].destination_url,
  };
}

export async function getAdvertisementAnalytics(params?: {
  dateFrom?: string;
  dateTo?: string;
}) {
  await syncScheduledAndExpiredAds();

  const dateConds: string[] = [];
  const vals: unknown[] = [];
  if (params?.dateFrom) {
    vals.push(params.dateFrom);
    dateConds.push(`aa.event_date >= $${vals.length}::date`);
  }
  if (params?.dateTo) {
    vals.push(params.dateTo);
    dateConds.push(`aa.event_date <= $${vals.length}::date`);
  }
  const dateWhere = dateConds.length ? `WHERE ${dateConds.join(" AND ")}` : "";

  const [statusCounts, totalsRes, trendRes, byPlacementRes, byStyleRes, topCampaignsRes] =
    await Promise.all([
      dbQuery<{ status: string; total: number }>(
        `SELECT status, COUNT(*)::int AS total FROM advertisements GROUP BY status`
      ),
      dbQuery<{ impressions: number; unique_impressions: number; clicks: number }>(
        `SELECT
           COUNT(*) FILTER (WHERE aa.event_type = 'impression')::int AS impressions,
           COUNT(DISTINCT CASE WHEN aa.event_type = 'impression' THEN COALESCE(aa.user_id, aa.session_id) END)::int AS unique_impressions,
           COUNT(*) FILTER (WHERE aa.event_type = 'click')::int AS clicks
         FROM advertisement_analytics aa
         ${dateWhere}`,
        vals
      ),
      dbQuery<{ date: string; impressions: number; clicks: number }>(
        `SELECT
           aa.event_date::text AS date,
           COUNT(*) FILTER (WHERE aa.event_type = 'impression')::int AS impressions,
           COUNT(*) FILTER (WHERE aa.event_type = 'click')::int AS clicks
         FROM advertisement_analytics aa
         ${dateWhere}
         GROUP BY aa.event_date
         ORDER BY aa.event_date ASC
         LIMIT 60`,
        vals
      ),
      dbQuery<{ placement: string; impressions: number; clicks: number }>(
        `SELECT
           a.placement,
           COUNT(*) FILTER (WHERE aa.event_type = 'impression')::int AS impressions,
           COUNT(*) FILTER (WHERE aa.event_type = 'click')::int AS clicks
         FROM advertisements a
         LEFT JOIN advertisement_analytics aa ON aa.advertisement_id = a.id
           ${dateConds.length ? `AND ${dateConds.join(" AND ")}` : ""}
         GROUP BY a.placement
         ORDER BY impressions DESC, clicks DESC`,
        vals
      ),
      dbQuery<{ displayStyle: string; impressions: number; clicks: number }>(
        `SELECT
           a.display_style AS "displayStyle",
           COUNT(*) FILTER (WHERE aa.event_type = 'impression')::int AS impressions,
           COUNT(*) FILTER (WHERE aa.event_type = 'click')::int AS clicks
         FROM advertisements a
         LEFT JOIN advertisement_analytics aa ON aa.advertisement_id = a.id
           ${dateConds.length ? `AND ${dateConds.join(" AND ")}` : ""}
         GROUP BY a.display_style
         ORDER BY impressions DESC, clicks DESC`,
        vals
      ),
      dbQuery<{
        id: string;
        title: string;
        placement: string;
        displayStyle: string;
        status: string;
        impressions: number;
        uniqueImpressions: number;
        clicks: number;
      }>(
        `SELECT
           a.id,
           a.title,
           a.placement,
           a.display_style AS "displayStyle",
           a.status,
           COUNT(*) FILTER (WHERE aa.event_type = 'impression')::int AS impressions,
           COUNT(DISTINCT CASE WHEN aa.event_type = 'impression' THEN COALESCE(aa.user_id, aa.session_id) END)::int AS "uniqueImpressions",
           COUNT(*) FILTER (WHERE aa.event_type = 'click')::int AS clicks
         FROM advertisements a
         LEFT JOIN advertisement_analytics aa ON aa.advertisement_id = a.id
           ${dateConds.length ? `AND ${dateConds.join(" AND ")}` : ""}
         GROUP BY a.id, a.title, a.placement, a.display_style, a.status
         ORDER BY clicks DESC, impressions DESC, a.created_at DESC
         LIMIT 20`,
        vals
      ),
    ]);

  const countsByStatus: Record<string, number> = {};
  let totalAds = 0;
  for (const row of statusCounts.rows) {
    countsByStatus[row.status] = row.total;
    totalAds += row.total;
  }

  const impressions = totalsRes.rows[0]?.impressions ?? 0;
  const uniqueImpressions = totalsRes.rows[0]?.unique_impressions ?? 0;
  const clicks = totalsRes.rows[0]?.clicks ?? 0;
  const ctr = impressions > 0 ? Number(((clicks / impressions) * 100).toFixed(2)) : 0;

  return {
    summary: {
      totalAds,
      activeAds: countsByStatus.active ?? 0,
      scheduledAds: countsByStatus.scheduled ?? 0,
      draftAds: countsByStatus.draft ?? 0,
      pausedAds: countsByStatus.paused ?? 0,
      expiredAds: countsByStatus.expired ?? 0,
      impressions,
      uniqueImpressions,
      clicks,
      ctr,
    },
    trend: trendRes.rows,
    byPlacement: byPlacementRes.rows.map((r) => ({
      ...r,
      ctr: r.impressions > 0 ? Number(((r.clicks / r.impressions) * 100).toFixed(2)) : 0,
    })),
    byStyle: byStyleRes.rows.map((r) => ({
      ...r,
      ctr: r.impressions > 0 ? Number(((r.clicks / r.impressions) * 100).toFixed(2)) : 0,
    })),
    topCampaigns: topCampaignsRes.rows.map((r) => ({
      ...r,
      ctr: r.impressions > 0 ? Number(((r.clicks / r.impressions) * 100).toFixed(2)) : 0,
    })),
  };
}

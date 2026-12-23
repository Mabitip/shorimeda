import crypto from "node:crypto";
import { dbQuery } from "@/lib/db/pool";
import { sendFcmPushMessage } from "@/lib/notifications/fcm-admin";

export type NotificationCategory =
  | "orders"
  | "messages"
  | "wallet"
  | "products"
  | "promotions"
  | "system";

export type NotificationPriority = "low" | "normal" | "high" | "urgent";

export interface NotificationPreferenceRow {
  userId: string;
  pushEnabled: boolean;
  messageEnabled: boolean;
  walletEnabled: boolean;
  orderEnabled: boolean;
  rentalEnabled: boolean;
  productEnabled: boolean;
  promotionEnabled: boolean;
  systemEnabled: boolean;
  soundEnabled: boolean;
  vibrationEnabled: boolean;
  hideMessagePreviews: boolean;
  quietHoursEnabled: boolean;
  quietHoursStart: string;
  quietHoursEnd: string;
  updatedAt?: string;
}

export function isWithinQuietHours(
  startHHMM: string,
  endHHMM: string,
  now = new Date()
): boolean {
  const parseMinutes = (s: string): number | null => {
    const m = /^(\d{1,2}):(\d{2})$/.exec(s.trim());
    if (!m) return null;
    const h = Number(m[1]);
    const min = Number(m[2]);
    if (h < 0 || h > 23 || min < 0 || min > 59) return null;
    return h * 60 + min;
  };
  const start = parseMinutes(startHHMM);
  const end = parseMinutes(endHHMM);
  if (start === null || end === null || start === end) return false;
  const cur = now.getHours() * 60 + now.getMinutes();
  return start < end ? cur >= start && cur < end : cur >= start || cur < end;
}

const CHANNEL_BY_CATEGORY: Record<NotificationCategory, string> = {
  messages: "shiromeda_messages",
  wallet: "shiromeda_wallet",
  orders: "shiromeda_orders",
  products: "shiromeda_products",
  promotions: "shiromeda_promotions",
  system: "shiromeda_system",
};

export function inferCategoryFromType(type: string): NotificationCategory {
  const t = type.toLowerCase();
  if (t.includes("message") || t.includes("chat")) return "messages";
  if (t.includes("wallet") || t.includes("topup") || t.includes("payment")) {
    return "wallet";
  }
  if (t.includes("order") || t.includes("rental") || t.includes("refund")) {
    return "orders";
  }
  if (t.includes("product") || t.includes("listing")) return "products";
  if (t.includes("promo") || t.includes("offer") || t.includes("arrival") || t.includes("announcement")) {
    return "promotions";
  }
  return "system";
}

export function sanitizeDeepLink(raw?: string | null): string | null {
  if (!raw) return null;
  const trimmed = raw.trim();
  // Only allow internal app routes starting with '/' to prevent open-redirect abuse
  if (!trimmed.startsWith("/") || trimmed.startsWith("//")) return null;
  return trimmed.slice(0, 240);
}

export async function getUserNotificationPreferences(
  userId: string
): Promise<NotificationPreferenceRow> {
  const res = await dbQuery<{
    userId: string;
    pushEnabled: boolean;
    messageEnabled: boolean;
    walletEnabled: boolean;
    orderEnabled: boolean;
    rentalEnabled: boolean;
    productEnabled: boolean;
    promotionEnabled: boolean;
    systemEnabled: boolean;
    soundEnabled: boolean;
    vibrationEnabled: boolean;
    hideMessagePreviews: boolean;
    quietHoursEnabled: boolean;
    quietHoursStart: string;
    quietHoursEnd: string;
    updatedAt: string;
  }>(
    `SELECT
       user_id AS "userId",
       push_enabled AS "pushEnabled",
       message_enabled AS "messageEnabled",
       wallet_enabled AS "walletEnabled",
       order_enabled AS "orderEnabled",
       rental_enabled AS "rentalEnabled",
       product_enabled AS "productEnabled",
       promotion_enabled AS "promotionEnabled",
       system_enabled AS "systemEnabled",
       COALESCE(sound_enabled, TRUE) AS "soundEnabled",
       COALESCE(vibration_enabled, TRUE) AS "vibrationEnabled",
       COALESCE(hide_message_previews, FALSE) AS "hideMessagePreviews",
       COALESCE(quiet_hours_enabled, FALSE) AS "quietHoursEnabled",
       COALESCE(quiet_hours_start, '22:00') AS "quietHoursStart",
       COALESCE(quiet_hours_end, '07:00') AS "quietHoursEnd",
       updated_at AS "updatedAt"
     FROM user_notification_preferences
     WHERE user_id = $1 LIMIT 1`,
    [userId]
  );

  return (
    res.rows[0] ?? {
      userId,
      pushEnabled: true,
      messageEnabled: true,
      walletEnabled: true,
      orderEnabled: true,
      rentalEnabled: true,
      productEnabled: true,
      promotionEnabled: false,
      systemEnabled: true,
      soundEnabled: true,
      vibrationEnabled: true,
      hideMessagePreviews: false,
      quietHoursEnabled: false,
      quietHoursStart: "22:00",
      quietHoursEnd: "07:00",
    }
  );
}

export async function updateUserNotificationPreferences(
  userId: string,
  patch: Partial<Omit<NotificationPreferenceRow, "userId" | "updatedAt">>
): Promise<NotificationPreferenceRow> {
  const cur = await getUserNotificationPreferences(userId);
  const next = {
    pushEnabled: patch.pushEnabled ?? cur.pushEnabled,
    messageEnabled: patch.messageEnabled ?? cur.messageEnabled,
    walletEnabled: patch.walletEnabled ?? cur.walletEnabled,
    orderEnabled: patch.orderEnabled ?? cur.orderEnabled,
    rentalEnabled: patch.rentalEnabled ?? cur.rentalEnabled,
    productEnabled: patch.productEnabled ?? cur.productEnabled,
    promotionEnabled: patch.promotionEnabled ?? cur.promotionEnabled,
    // Essential security/system updates stay enabled unless server policy allows override
    systemEnabled: patch.systemEnabled ?? cur.systemEnabled,
    soundEnabled: patch.soundEnabled ?? cur.soundEnabled,
    vibrationEnabled: patch.vibrationEnabled ?? cur.vibrationEnabled,
    hideMessagePreviews: patch.hideMessagePreviews ?? cur.hideMessagePreviews,
    quietHoursEnabled: patch.quietHoursEnabled ?? cur.quietHoursEnabled,
    quietHoursStart: patch.quietHoursStart ?? cur.quietHoursStart,
    quietHoursEnd: patch.quietHoursEnd ?? cur.quietHoursEnd,
  };

  await dbQuery(
    `INSERT INTO user_notification_preferences (
       user_id, push_enabled, message_enabled, wallet_enabled,
       order_enabled, rental_enabled, product_enabled, promotion_enabled, system_enabled,
       sound_enabled, vibration_enabled, hide_message_previews,
       quiet_hours_enabled, quiet_hours_start, quiet_hours_end, updated_at
     ) VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,NOW())
     ON CONFLICT (user_id) DO UPDATE SET
       push_enabled = EXCLUDED.push_enabled,
       message_enabled = EXCLUDED.message_enabled,
       wallet_enabled = EXCLUDED.wallet_enabled,
       order_enabled = EXCLUDED.order_enabled,
       rental_enabled = EXCLUDED.rental_enabled,
       product_enabled = EXCLUDED.product_enabled,
       promotion_enabled = EXCLUDED.promotion_enabled,
       system_enabled = EXCLUDED.system_enabled,
       sound_enabled = EXCLUDED.sound_enabled,
       vibration_enabled = EXCLUDED.vibration_enabled,
       hide_message_previews = EXCLUDED.hide_message_previews,
       quiet_hours_enabled = EXCLUDED.quiet_hours_enabled,
       quiet_hours_start = EXCLUDED.quiet_hours_start,
       quiet_hours_end = EXCLUDED.quiet_hours_end,
       updated_at = NOW()`,
    [
      userId,
      next.pushEnabled,
      next.messageEnabled,
      next.walletEnabled,
      next.orderEnabled,
      next.rentalEnabled,
      next.productEnabled,
      next.promotionEnabled,
      next.systemEnabled,
      next.soundEnabled,
      next.vibrationEnabled,
      next.hideMessagePreviews,
      next.quietHoursEnabled,
      next.quietHoursStart,
      next.quietHoursEnd,
    ]
  );

  return { userId, ...next };
}

export async function registerUserDevice(params: {
  userId: string;
  fcmToken: string;
  platform?: string;
  deviceName?: string;
}) {
  const token = params.fcmToken.trim();
  const id = `dev-${crypto.createHash("sha1").update(token).digest("hex").slice(0, 14)}`;
  const platform = ["android", "ios", "web"].includes(
    (params.platform ?? "android").toLowerCase()
  )
    ? (params.platform ?? "android").toLowerCase()
    : "android";

  await dbQuery(
    `INSERT INTO user_devices (id, user_id, fcm_token, platform, device_name, is_active, last_seen_at, updated_at)
     VALUES ($1, $2, $3, $4, $5, TRUE, NOW(), NOW())
     ON CONFLICT (fcm_token) DO UPDATE SET
       user_id = EXCLUDED.user_id,
       platform = EXCLUDED.platform,
       device_name = COALESCE(EXCLUDED.device_name, user_devices.device_name),
       is_active = TRUE,
       last_seen_at = NOW(),
       updated_at = NOW()`,
    [id, params.userId, token, platform, params.deviceName?.slice(0, 100) ?? null]
  );

  // Sync legacy column for backwards compatibility
  await dbQuery(
    `UPDATE users
     SET device_fcm_tokens = (
       SELECT jsonb_agg(DISTINCT val)
       FROM (
         SELECT jsonb_array_elements_text(COALESCE(device_fcm_tokens, '[]'::jsonb)) AS val
         UNION ALL
         SELECT $1::text
       ) t
     )
     WHERE id = $2`,
    [token, params.userId]
  );

  return { id, platform, active: true };
}

export async function deactivateUserDevice(params: {
  userId: string;
  deviceIdOrToken: string;
}) {
  const res = await dbQuery<{ fcm_token: string }>(
    `UPDATE user_devices
     SET is_active = FALSE, updated_at = NOW()
     WHERE user_id = $1 AND (id = $2 OR fcm_token = $2)
     RETURNING fcm_token`,
    [params.userId, params.deviceIdOrToken]
  );

  const token = res.rows[0]?.fcm_token ?? params.deviceIdOrToken;
  await dbQuery(
    `UPDATE users
     SET device_fcm_tokens = COALESCE(
       (SELECT jsonb_agg(v)
        FROM jsonb_array_elements_text(COALESCE(device_fcm_tokens, '[]'::jsonb)) AS v
        WHERE v <> $1),
       '[]'::jsonb
     )
     WHERE id = $2`,
    [token, params.userId]
  );
}

/**
 * Core Shiromeda notification dispatcher.
 * - Deduplicates via `eventKey`.
 * - Preserves essential financial & security records in-app even if push is disabled.
 * - Respects category preferences for push and promotional campaigns.
 * - Sends FCM payloads with Android channel IDs and logs every delivery attempt.
 */
export async function dispatchUserNotification(params: {
  userId: string;
  type: string;
  category?: NotificationCategory;
  priority?: NotificationPriority;
  title: string;
  body: string;
  targetType?: string;
  targetId?: string;
  deepLink?: string | null;
  imageUrl?: string | null;
  eventKey?: string | null;
  expiresAt?: string | null;
  campaignId?: string | null;
  channels?: ("in_app" | "push")[];
  skipPush?: boolean;
}): Promise<{
  notificationId: string | null;
  pushSentCount: number;
  pushFailedCount: number;
  deduplicated?: boolean;
}> {
  const category = params.category ?? inferCategoryFromType(params.type);
  const priority = params.priority ?? (category === "wallet" || params.type === "security_alert" ? "high" : "normal");
  const channels = params.channels ?? ["in_app", "push"];
  const safeDeepLink = sanitizeDeepLink(params.deepLink);
  const prefs = await getUserNotificationPreferences(params.userId);

  const isEssential =
    category === "wallet" ||
    params.type === "security_alert" ||
    params.type.startsWith("account_");

  // Promotional opt-out skips promotional delivery cleanly
  if (category === "promotions" && !prefs.promotionEnabled) {
    if (params.campaignId) {
      await dbQuery(
        `INSERT INTO notification_delivery_logs (id, campaign_id, user_id, delivery_status, error_code)
         VALUES ($1, $2, $3, 'skipped_pref', 'PROMOTIONS_DISABLED')`,
        [`ndl-${crypto.randomUUID().slice(0, 10)}`, params.campaignId, params.userId]
      ).catch(() => {});
    }
    return { notificationId: null, pushSentCount: 0, pushFailedCount: 0 };
  }

  let notificationId: string | null = null;

  if (channels.includes("in_app")) {
    const candidateId = `notif-${crypto.randomUUID().slice(0, 12)}`;
    try {
      const ins = await dbQuery<{ id: string }>(
        `INSERT INTO user_notifications (
           id, user_id, type, category, priority, title, body,
           target_type, target_id, deep_link, image_url, event_key, expires_at
         ) VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13)
         ON CONFLICT (user_id, event_key) WHERE event_key IS NOT NULL DO NOTHING
         RETURNING id`,
        [
          candidateId,
          params.userId,
          params.type,
          category,
          priority,
          params.title.slice(0, 140),
          params.body.slice(0, 500),
          params.targetType ?? null,
          params.targetId ?? null,
          safeDeepLink,
          params.imageUrl ?? null,
          params.eventKey ?? null,
          params.expiresAt ?? null,
        ]
      );
      if (!ins.rows[0]) {
        return {
          notificationId: null,
          pushSentCount: 0,
          pushFailedCount: 0,
          deduplicated: true,
        };
      }
      notificationId = ins.rows[0].id;
    } catch {
      return { notificationId: null, pushSentCount: 0, pushFailedCount: 0 };
    }
  }

  if (params.skipPush || !channels.includes("push")) {
    return { notificationId, pushSentCount: 0, pushFailedCount: 0 };
  }

  const categoryPushAllowed =
    isEssential ||
    (category === "messages" && prefs.messageEnabled) ||
    (category === "orders" && (prefs.orderEnabled || prefs.rentalEnabled)) ||
    (category === "products" && prefs.productEnabled) ||
    (category === "promotions" && prefs.promotionEnabled) ||
    (category === "system" && prefs.systemEnabled);

  if (!prefs.pushEnabled || !categoryPushAllowed) {
    if (notificationId || params.campaignId) {
      await dbQuery(
        `INSERT INTO notification_delivery_logs (id, notification_id, campaign_id, user_id, delivery_status, error_code)
         VALUES ($1, $2, $3, $4, 'skipped_pref', 'PUSH_PREF_DISABLED')`,
        [
          `ndl-${crypto.randomUUID().slice(0, 10)}`,
          notificationId,
          params.campaignId ?? null,
          params.userId,
        ]
      ).catch(() => {});
    }
    return { notificationId, pushSentCount: 0, pushFailedCount: 0 };
  }

  // Respect Quiet Hours for non-essential pushes (never suppress critical wallet/security alerts)
  if (
    !isEssential &&
    prefs.quietHoursEnabled &&
    isWithinQuietHours(prefs.quietHoursStart, prefs.quietHoursEnd)
  ) {
    await dbQuery(
      `INSERT INTO notification_delivery_logs (id, notification_id, campaign_id, user_id, delivery_status, error_code)
       VALUES ($1, $2, $3, $4, 'skipped_quiet_hours', 'QUIET_HOURS_ACTIVE')`,
      [
        `ndl-${crypto.randomUUID().slice(0, 10)}`,
        notificationId,
        params.campaignId ?? null,
        params.userId,
      ]
    ).catch(() => {});
    return { notificationId, pushSentCount: 0, pushFailedCount: 0 };
  }

  const devRes = await dbQuery<{ id: string; fcm_token: string }>(
    `SELECT id, fcm_token FROM user_devices
     WHERE user_id = $1 AND is_active = TRUE
     ORDER BY last_seen_at DESC
     LIMIT 8`,
    [params.userId]
  );

  let tokens = devRes.rows;
  if (tokens.length === 0) {
    const legacy = await dbQuery<{ device_fcm_tokens: string[] }>(
      `SELECT device_fcm_tokens FROM users WHERE id = $1 LIMIT 1`,
      [params.userId]
    );
    const arr = legacy.rows[0]?.device_fcm_tokens ?? [];
    tokens = arr.slice(-5).map((t) => ({ id: "", fcm_token: t }));
  }

  if (tokens.length === 0) {
    return { notificationId, pushSentCount: 0, pushFailedCount: 0 };
  }

  let pushSentCount = 0;
  let pushFailedCount = 0;
  const channelId = CHANNEL_BY_CATEGORY[category] ?? "shiromeda_system";
  // Privacy mode: hide private chat content from device lock screen when enabled
  const pushBody =
    category === "messages" && prefs.hideMessagePreviews
      ? "Open Shiromeda to view this message."
      : params.body;

  for (const dev of tokens) {
    const result = await sendFcmPushMessage({
      token: dev.fcm_token,
      title: params.title,
      body: pushBody,
      channelId,
      priority,
      imageUrl: params.imageUrl,
      soundEnabled: prefs.soundEnabled,
      vibrationEnabled: prefs.vibrationEnabled,
      data: {
        notificationId: notificationId ?? "",
        type: params.type,
        category,
        priority,
        targetType: params.targetType ?? "",
        targetId: params.targetId ?? "",
        deepLink: safeDeepLink ?? "",
        channelId,
      },
    });

    if (!result.configured) {
      break;
    }

    if (result.ok) {
      pushSentCount++;
      await dbQuery(
        `INSERT INTO notification_delivery_logs (id, notification_id, campaign_id, user_id, device_id, delivery_status, provider_message_id)
         VALUES ($1,$2,$3,$4,$5,'sent',$6)`,
        [
          `ndl-${crypto.randomUUID().slice(0, 10)}`,
          notificationId,
          params.campaignId ?? null,
          params.userId,
          dev.id || null,
          result.providerMessageId ?? null,
        ]
      ).catch(() => {});
    } else {
      pushFailedCount++;
      if (result.isInvalidToken && dev.id) {
        await deactivateUserDevice({
          userId: params.userId,
          deviceIdOrToken: dev.id,
        }).catch(() => {});
      }
      await dbQuery(
        `INSERT INTO notification_delivery_logs (id, notification_id, campaign_id, user_id, device_id, delivery_status, error_code, error_message)
         VALUES ($1,$2,$3,$4,$5,$6,$7,$8)`,
        [
          `ndl-${crypto.randomUUID().slice(0, 10)}`,
          notificationId,
          params.campaignId ?? null,
          params.userId,
          dev.id || null,
          result.isInvalidToken ? "invalid_token" : "failed",
          result.errorCode ?? "FCM_FAILED",
          result.errorMessage ?? null,
        ]
      ).catch(() => {});
    }
  }

  return { notificationId, pushSentCount, pushFailedCount };
}

/** Resolves target user IDs for an Admin notification campaign and dispatches in batches of 50. */
export async function dispatchCampaignById(
  campaignId: string,
  options?: { retryFailedOnly?: boolean }
) {
  const cmpRes = await dbQuery<{
    id: string;
    title: string;
    message: string;
    type: string;
    audience: string;
    target_user_ids: string[];
    audience_config: Record<string, unknown>;
    deep_link: string | null;
    image_url: string | null;
    priority: NotificationPriority;
    channels: ("in_app" | "push")[];
    expires_at: string | null;
    delivery_status: string;
  }>(
    `SELECT * FROM notification_campaigns WHERE id = $1 LIMIT 1`,
    [campaignId]
  );

  const cmp = cmpRes.rows[0];
  if (!cmp) {
    return { ok: false, error: "Campaign not found." };
  }
  if (cmp.expires_at && new Date(cmp.expires_at).getTime() < Date.now()) {
    await dbQuery(
      `UPDATE notification_campaigns SET delivery_status = 'expired' WHERE id = $1`,
      [campaignId]
    );
    return { ok: false, error: "Campaign has already expired." };
  }

  let recipientIds: string[] = [];

  if (options?.retryFailedOnly) {
    const failRes = await dbQuery<{ user_id: string }>(
      `SELECT DISTINCT user_id FROM notification_delivery_logs
       WHERE campaign_id = $1 AND delivery_status = 'failed'`,
      [campaignId]
    );
    recipientIds = failRes.rows.map((r) => r.user_id);
  } else {
    const cfg = cmp.audience_config ?? {};
    const statusFilter =
      typeof cfg.accountStatus === "string" && cfg.accountStatus
        ? cfg.accountStatus
        : "active";
    const locFilter =
      typeof cfg.location === "string" && cfg.location.trim()
        ? `%${cfg.location.trim()}%`
        : null;

    if (cmp.audience === "single_user" || cmp.audience === "selected_users") {
      recipientIds = Array.isArray(cmp.target_user_ids)
        ? cmp.target_user_ids.filter(Boolean)
        : [];
    } else if (cmp.audience === "vendors") {
      const q = await dbQuery<{ id: string }>(
        `SELECT DISTINCT u.id FROM users u
         JOIN products p ON p.seller_id = u.id
         WHERE u.status = $1 ${locFilter ? "AND u.location ILIKE $2" : ""}`,
        locFilter ? [statusFilter, locFilter] : [statusFilter]
      );
      recipientIds = q.rows.map((r) => r.id);
    } else if (cmp.audience === "rental_vendors") {
      const q = await dbQuery<{ id: string }>(
        `SELECT DISTINCT u.id FROM users u
         JOIN products p ON p.seller_id = u.id
         WHERE LOWER(p.listing_type) = 'rent' AND u.status = $1 ${locFilter ? "AND u.location ILIKE $2" : ""}`,
        locFilter ? [statusFilter, locFilter] : [statusFilter]
      );
      recipientIds = q.rows.map((r) => r.id);
    } else if (cmp.audience === "sale_vendors") {
      const q = await dbQuery<{ id: string }>(
        `SELECT DISTINCT u.id FROM users u
         JOIN products p ON p.seller_id = u.id
         WHERE LOWER(p.listing_type) = 'buy' AND u.status = $1 ${locFilter ? "AND u.location ILIKE $2" : ""}`,
        locFilter ? [statusFilter, locFilter] : [statusFilter]
      );
      recipientIds = q.rows.map((r) => r.id);
    } else if (cmp.audience === "buyers") {
      const q = await dbQuery<{ id: string }>(
        `SELECT DISTINCT u.id FROM users u
         LEFT JOIN products p ON p.seller_id = u.id
         WHERE p.id IS NULL AND u.status = $1 ${locFilter ? "AND u.location ILIKE $2" : ""}`,
        locFilter ? [statusFilter, locFilter] : [statusFilter]
      );
      recipientIds = q.rows.map((r) => r.id);
    } else {
      const q = await dbQuery<{ id: string }>(
        `SELECT id FROM users WHERE status = $1 ${locFilter ? "AND location ILIKE $2" : ""}`,
        locFilter ? [statusFilter, locFilter] : [statusFilter]
      );
      recipientIds = q.rows.map((r) => r.id);
    }
  }

  let sentCount = 0;
  let failedCount = 0;
  const batchSize = 50;

  for (let i = 0; i < recipientIds.length; i += batchSize) {
    const batch = recipientIds.slice(i, i + batchSize);
    const results = await Promise.all(
      batch.map((uid) =>
        dispatchUserNotification({
          userId: uid,
          type: cmp.type,
          category: inferCategoryFromType(cmp.type),
          priority: cmp.priority,
          title: cmp.title,
          body: cmp.message,
          deepLink: cmp.deep_link,
          imageUrl: cmp.image_url,
          expiresAt: cmp.expires_at,
          campaignId: cmp.id,
          channels: Array.isArray(cmp.channels) ? cmp.channels : ["in_app", "push"],
          eventKey: options?.retryFailedOnly
            ? null
            : `cmp_${cmp.id}_${uid}`,
        })
      )
    );
    for (const res of results) {
      if (res.notificationId || res.pushSentCount > 0) sentCount++;
      failedCount += res.pushFailedCount;
    }
  }

  await dbQuery(
    `UPDATE notification_campaigns
     SET delivery_status = $1,
         sent_count = sent_count + $2,
         failed_count = CASE WHEN $3 THEN $4 ELSE failed_count + $4 END,
         dispatched_at = NOW()
     WHERE id = $5`,
    [
      sentCount > 0 ? "sent" : failedCount > 0 ? "failed" : "sent",
      sentCount,
      Boolean(options?.retryFailedOnly),
      failedCount,
      cmp.id,
    ]
  );

  return { ok: true, targeted: recipientIds.length, sentCount, failedCount };
}

/** Processes any due scheduled notification campaigns safely (idempotent via status check). */
export async function processDueScheduledCampaigns() {
  const due = await dbQuery<{ id: string }>(
    `UPDATE notification_campaigns
     SET delivery_status = 'processing'
     WHERE id IN (
       SELECT id FROM notification_campaigns
       WHERE delivery_status = 'scheduled'
         AND scheduled_at IS NOT NULL
         AND scheduled_at <= NOW()
       ORDER BY scheduled_at ASC
       LIMIT 10
     )
     RETURNING id`
  );

  const summary: { id: string; sentCount?: number; failedCount?: number }[] = [];
  for (const row of due.rows) {
    const res = await dispatchCampaignById(row.id);
    summary.push({
      id: row.id,
      sentCount: res.sentCount,
      failedCount: res.failedCount,
    });
  }
  return { processedCount: summary.length, items: summary };
}

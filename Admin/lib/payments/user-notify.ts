import { dispatchUserNotification } from "@/lib/notifications/notification-service";

/**
 * Backward-compatible wrapper delegating wallet & security alerts
 * to the unified Shiromeda notification dispatcher.
 */
export async function notifyMarketplaceUser(params: {
  userId: string;
  type:
    | "wallet_topup"
    | "wallet_topup_pending"
    | "wallet_transaction"
    | "security_alert"
    | "announcement";
  title: string;
  body: string;
  targetType?: string;
  targetId?: string;
  deepLink?: string;
  eventKey?: string;
}): Promise<void> {
  const deepLink =
    params.deepLink ??
    (params.targetType === "topup_request" || params.targetType === "wallet"
      ? "/wallet"
      : params.type === "security_alert"
        ? "/settings/security"
        : undefined);

  await dispatchUserNotification({
    userId: params.userId,
    type: params.type,
    category: params.type === "security_alert" ? "system" : undefined,
    title: params.title,
    body: params.body,
    targetType: params.targetType,
    targetId: params.targetId,
    deepLink,
    eventKey: params.eventKey ?? null,
  });
}

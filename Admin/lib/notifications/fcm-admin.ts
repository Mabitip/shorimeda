import { cert, getApps, initializeApp, type ServiceAccount } from "firebase-admin/app";
import { getMessaging, type Messaging } from "firebase-admin/messaging";

export interface FcmSendRequest {
  token: string;
  title: string;
  body: string;
  channelId: string;
  priority: "low" | "normal" | "high" | "urgent";
  imageUrl?: string | null;
  soundEnabled: boolean;
  vibrationEnabled: boolean;
  data: Record<string, string>;
}

export interface FcmSendResult {
  ok: boolean;
  providerMessageId?: string;
  errorCode?: string;
  errorMessage?: string;
  isInvalidToken?: boolean;
  configured: boolean;
}

let cachedMessaging: Messaging | null | undefined;

function resolveServiceAccount(): ServiceAccount | null {
  const rawJson = process.env.FIREBASE_SERVICE_ACCOUNT_JSON?.trim();
  if (rawJson) {
    try {
      const parsed = JSON.parse(rawJson) as {
        project_id?: string;
        client_email?: string;
        private_key?: string;
      };
      if (parsed.project_id && parsed.client_email && parsed.private_key) {
        return {
          projectId: parsed.project_id,
          clientEmail: parsed.client_email,
          privateKey: parsed.private_key.replace(/\\n/g, "\n"),
        };
      }
    } catch {
      return null;
    }
  }

  const projectId = process.env.FIREBASE_PROJECT_ID?.trim();
  const clientEmail = process.env.FIREBASE_CLIENT_EMAIL?.trim();
  const privateKey = process.env.FIREBASE_PRIVATE_KEY?.replace(/\\n/g, "\n").trim();

  if (projectId && clientEmail && privateKey) {
    return { projectId, clientEmail, privateKey };
  }
  return null;
}

export function getFirebaseAdminMessaging(): Messaging | null {
  if (cachedMessaging !== undefined) return cachedMessaging;

  const account = resolveServiceAccount();
  if (!account) {
    cachedMessaging = null;
    return null;
  }

  try {
    const app =
      getApps().length > 0
        ? getApps()[0]
        : initializeApp({ credential: cert(account) });
    cachedMessaging = getMessaging(app);
    return cachedMessaging;
  } catch {
    cachedMessaging = null;
    return null;
  }
}

const PERMANENT_TOKEN_ERRORS = new Set([
  "messaging/registration-token-not-registered",
  "messaging/invalid-registration-token",
  "messaging/invalid-argument",
  "NotRegistered",
  "InvalidRegistration",
]);

const TRANSIENT_ERROR_CODES = new Set([
  "messaging/server-unavailable",
  "messaging/internal-error",
  "messaging/unknown-error",
]);

function sleep(ms: number) {
  return new Promise((resolve) => setTimeout(resolve, ms));
}

/**
 * Sends a single device push notification using official Firebase Admin SDK
 * (HTTP v1 FCM API) with exponential-backoff retry on transient failures,
 * falling back to legacy FCM Server Key only if Admin credentials are unset.
 */
export async function sendFcmPushMessage(
  req: FcmSendRequest
): Promise<FcmSendResult> {
  const messaging = getFirebaseAdminMessaging();
  const isHigh = req.priority === "high" || req.priority === "urgent";

  if (messaging) {
    const maxAttempts = 3;
    for (let attempt = 1; attempt <= maxAttempts; attempt++) {
      try {
        const msgId = await messaging.send({
          token: req.token,
          notification: {
            title: req.title.slice(0, 120),
            body: req.body.slice(0, 180),
            imageUrl: req.imageUrl || undefined,
          },
          data: req.data,
          android: {
            priority: isHigh ? "high" : "normal",
            notification: {
              channelId: req.channelId,
              sound: req.soundEnabled ? "default" : undefined,
              defaultVibrateTimings: req.vibrationEnabled,
              imageUrl: req.imageUrl || undefined,
              priority: isHigh ? "high" : "default",
              visibility: "private",
            },
          },
          apns: {
            headers: {
              "apns-priority": isHigh ? "10" : "5",
              "apns-push-type": "alert",
            },
            payload: {
              aps: {
                alert: {
                  title: req.title.slice(0, 120),
                  body: req.body.slice(0, 180),
                },
                sound: req.soundEnabled ? "default" : undefined,
                "mutable-content": 1,
              },
            },
          },
          webpush: {
            headers: {
              Urgency: isHigh ? "high" : "normal",
            },
            notification: {
              title: req.title.slice(0, 120),
              body: req.body.slice(0, 180),
              icon: "/icons/Icon-192.png",
              image: req.imageUrl || undefined,
              requireInteraction: req.priority === "urgent",
            },
            fcmOptions: {
              link: req.data.deepLink ? `/#${req.data.deepLink}` : "/#/notifications",
            },
          },
        });
        return {
          ok: true,
          providerMessageId: msgId,
          configured: true,
        };
      } catch (err) {
        const fcmErr = err as { code?: string; message?: string };
        const code = String(fcmErr?.code || "FCM_SEND_FAILED");
        const message = String(fcmErr?.message || "Push send failed").slice(0, 180);

        if (PERMANENT_TOKEN_ERRORS.has(code)) {
          return {
            ok: false,
            errorCode: code,
            errorMessage: message,
            isInvalidToken: true,
            configured: true,
          };
        }

        if (attempt < maxAttempts && TRANSIENT_ERROR_CODES.has(code)) {
          await sleep(150 * Math.pow(2, attempt - 1));
          continue;
        }

        return {
          ok: false,
          errorCode: code,
          errorMessage: message,
          isInvalidToken: false,
          configured: true,
        };
      }
    }
  }

  // Optional legacy fallback ONLY if FIREBASE_* service account isn't set yet
  const legacyKey = process.env.FCM_SERVER_KEY?.trim();
  if (!legacyKey) {
    return {
      ok: false,
      errorCode: "FCM_NOT_CONFIGURED",
      errorMessage: "Firebase Admin credentials are not configured.",
      configured: false,
    };
  }

  try {
    const fcmRes = await fetch("https://fcm.googleapis.com/fcm/send", {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        Authorization: `key=${legacyKey}`,
      },
      body: JSON.stringify({
        to: req.token,
        priority: isHigh ? "high" : "normal",
        notification: {
          title: req.title.slice(0, 120),
          body: req.body.slice(0, 180),
          android_channel_id: req.channelId,
          sound: req.soundEnabled ? "default" : undefined,
          image: req.imageUrl ?? undefined,
        },
        data: req.data,
      }),
    });

    const payload = (await fcmRes.json().catch(() => ({}))) as {
      success?: number;
      results?: { message_id?: string; error?: string }[];
    };
    const first = payload.results?.[0];
    if (fcmRes.ok && (payload.success ?? 0) > 0) {
      return {
        ok: true,
        providerMessageId: first?.message_id,
        configured: true,
      };
    }

    const code = first?.error || `HTTP_${fcmRes.status}`;
    return {
      ok: false,
      errorCode: code,
      errorMessage: code,
      isInvalidToken: PERMANENT_TOKEN_ERRORS.has(code),
      configured: true,
    };
  } catch (err) {
    return {
      ok: false,
      errorCode: "NETWORK_ERROR",
      errorMessage: err instanceof Error ? err.message.slice(0, 160) : "Network error",
      configured: true,
    };
  }
}

import { OAuth2Client } from "google-auth-library";

export interface VerifiedGoogleProfile {
  sub: string;
  email: string;
  emailVerified: boolean;
  fullName: string;
  avatarUrl: string | null;
}

export class GoogleAuthVerificationError extends Error {
  constructor(
    message: string,
    public readonly code: string,
    public readonly status: number
  ) {
    super(message);
  }
}

interface RateAttempt {
  count: number;
  resetAt: number;
}

const googleAuthAttempts = new Map<string, RateAttempt>();
const MAX_GOOGLE_AUTH_ATTEMPTS = 20;
const GOOGLE_AUTH_WINDOW_MS = 15 * 60 * 1000;

export function checkGoogleAuthRateLimit(key: string): {
  allowed: boolean;
  retryAfterSeconds: number;
} {
  const now = Date.now();
  const entry = googleAuthAttempts.get(key);
  if (!entry || entry.resetAt <= now) {
    googleAuthAttempts.set(key, {
      count: 1,
      resetAt: now + GOOGLE_AUTH_WINDOW_MS,
    });
    return { allowed: true, retryAfterSeconds: 0 };
  }
  if (entry.count >= MAX_GOOGLE_AUTH_ATTEMPTS) {
    return {
      allowed: false,
      retryAfterSeconds: Math.max(1, Math.ceil((entry.resetAt - now) / 1000)),
    };
  }
  entry.count += 1;
  googleAuthAttempts.set(key, entry);
  return { allowed: true, retryAfterSeconds: 0 };
}

let cachedClient: OAuth2Client | null = null;

function getOAuthClient(): OAuth2Client {
  if (!cachedClient) {
    cachedClient = new OAuth2Client();
  }
  return cachedClient;
}

const DEFAULT_PUBLIC_GOOGLE_CLIENT_IDS = [
  "873658549461-sp71v6m7je6bnb5oqhmrk4gpspgrhukh.apps.googleusercontent.com",
  "873658549461-baq4i18e9vliopqj35iv38v2rafd8271.apps.googleusercontent.com",
];

export function getAllowedGoogleClientIds(): string[] {
  const rawList = [
    process.env.GOOGLE_CLIENT_ID,
    process.env.GOOGLE_WEB_CLIENT_ID,
    process.env.GOOGLE_ANDROID_CLIENT_ID,
    process.env.GOOGLE_IOS_CLIENT_ID,
    ...(process.env.GOOGLE_ALLOWED_CLIENT_IDS ?? "").split(","),
  ];

  const unique = new Set<string>();
  for (const item of rawList) {
    const trimmed = item?.trim();
    if (trimmed && !trimmed.startsWith("your-")) {
      unique.add(trimmed);
    }
  }
  if (unique.size === 0) {
    for (const id of DEFAULT_PUBLIC_GOOGLE_CLIENT_IDS) {
      unique.add(id);
    }
  }
  return Array.from(unique);
}

const VALID_GOOGLE_ISSUERS = new Set([
  "accounts.google.com",
  "https://accounts.google.com",
]);

/**
 * Verifies a Google OAuth ID token signature, issuer, expiration, audience,
 * and email verification status using Google's official OAuth2Client.
 */
export async function verifyGoogleIdToken(
  idToken: string
): Promise<VerifiedGoogleProfile> {
  const allowedAudiences = getAllowedGoogleClientIds();
  if (allowedAudiences.length === 0) {
    throw new GoogleAuthVerificationError(
      "Google Sign-In is not configured on the server yet.",
      "GOOGLE_AUTH_NOT_CONFIGURED",
      503
    );
  }

  const trimmedToken = idToken.trim();
  if (!trimmedToken || trimmedToken.split(".").length !== 3) {
    throw new GoogleAuthVerificationError(
      "Invalid Google ID token format.",
      "INVALID_GOOGLE_TOKEN",
      400
    );
  }

  try {
    const client = getOAuthClient();
    const ticket = await client.verifyIdToken({
      idToken: trimmedToken,
      audience: allowedAudiences,
    });
    const payload = ticket.getPayload();
    if (!payload) {
      throw new GoogleAuthVerificationError(
        "Unable to verify Google identity payload.",
        "INVALID_GOOGLE_TOKEN",
        401
      );
    }

    if (!payload.iss || !VALID_GOOGLE_ISSUERS.has(payload.iss)) {
      throw new GoogleAuthVerificationError(
        "Untrusted Google token issuer.",
        "INVALID_GOOGLE_ISSUER",
        401
      );
    }

    const nowSec = Math.floor(Date.now() / 1000);
    if (!payload.exp || payload.exp <= nowSec) {
      throw new GoogleAuthVerificationError(
        "Your Google sign-in token expired. Please try again.",
        "GOOGLE_TOKEN_EXPIRED",
        401
      );
    }

    const sub = payload.sub?.trim();
    const email = payload.email?.trim().toLowerCase();
    const emailVerified = payload.email_verified === true;

    if (!sub || !email) {
      throw new GoogleAuthVerificationError(
        "Google account did not return a verified email identity.",
        "GOOGLE_IDENTITY_INCOMPLETE",
        401
      );
    }

    if (!emailVerified) {
      throw new GoogleAuthVerificationError(
        "Your Google email address must be verified before signing in.",
        "GOOGLE_EMAIL_NOT_VERIFIED",
        403
      );
    }

    const fullName =
      payload.name?.trim() ||
      [payload.given_name, payload.family_name].filter(Boolean).join(" ").trim() ||
      email.split("@")[0] ||
      "Shiromeda Member";

    return {
      sub,
      email,
      emailVerified: true,
      fullName,
      avatarUrl: payload.picture?.trim() || null,
    };
  } catch (err) {
    if (err instanceof GoogleAuthVerificationError) {
      throw err;
    }
    const msg = err instanceof Error ? err.message.toLowerCase() : "";
    if (msg.includes("expired")) {
      throw new GoogleAuthVerificationError(
        "Your Google sign-in token expired. Please try again.",
        "GOOGLE_TOKEN_EXPIRED",
        401
      );
    }
    throw new GoogleAuthVerificationError(
      "Unable to verify Google authentication token.",
      "INVALID_GOOGLE_TOKEN",
      401
    );
  }
}

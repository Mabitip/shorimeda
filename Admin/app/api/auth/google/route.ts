import crypto from "node:crypto";
import { NextRequest, NextResponse } from "next/server";
import { isDatabaseConfigured, withDbTransaction } from "@/lib/db/pool";
import { getClientIp } from "@/lib/auth/session";
import {
  checkGoogleAuthRateLimit,
  GoogleAuthVerificationError,
  verifyGoogleIdToken,
} from "@/lib/auth/google-auth";
import {
  type DbMarketplaceUserRow,
  issueUserTokens,
  serializeMarketplaceUser,
  setUserSessionCookie,
} from "@/lib/auth/user-token";
import { dispatchUserNotification } from "@/lib/notifications/notification-service";

export async function POST(req: NextRequest) {
  if (!isDatabaseConfigured()) {
    return NextResponse.json(
      { error: "Database not configured.", code: "DB_UNAVAILABLE" },
      { status: 503 }
    );
  }

  const clientIp = getClientIp(req);
  const rate = checkGoogleAuthRateLimit(`google_auth:${clientIp}`);
  if (!rate.allowed) {
    return NextResponse.json(
      {
        error: "Too many authentication attempts. Please try again later.",
        code: "RATE_LIMITED",
      },
      {
        status: 429,
        headers: { "Retry-After": String(rate.retryAfterSeconds) },
      }
    );
  }

  const body = (await req.json().catch(() => null)) as Record<
    string,
    unknown
  > | null;
  if (!body) {
    return NextResponse.json(
      { error: "Invalid request body.", code: "INVALID_REQUEST" },
      { status: 400 }
    );
  }

  const idToken = String(body.idToken ?? body.id_token ?? "").trim();
  const confirmLink = body.confirmLink === true;

  if (!idToken) {
    return NextResponse.json(
      { error: "Google ID token is required.", code: "MISSING_ID_TOKEN" },
      { status: 400 }
    );
  }

  let googleProfile;
  try {
    googleProfile = await verifyGoogleIdToken(idToken);
  } catch (err) {
    if (err instanceof GoogleAuthVerificationError) {
      return NextResponse.json(
        { error: err.message, code: err.code },
        { status: err.status }
      );
    }
    return NextResponse.json(
      { error: "Unable to sign in with Google.", code: "GOOGLE_AUTH_FAILED" },
      { status: 401 }
    );
  }

  try {
    const outcome = await withDbTransaction(async (client) => {
      // 1. Check if this Google `sub` is already linked to a Shiromeda account
      const linkedIdentity = await client.query<{
        id: string;
        user_id: string;
      }>(
        `SELECT id, user_id
         FROM user_oauth_identities
         WHERE provider = 'google' AND provider_user_id = $1
         LIMIT 1
         FOR UPDATE`,
        [googleProfile.sub]
      );

      let userRow: DbMarketplaceUserRow | null = null;
      let isNewUser = false;
      let linkedExistingAccount = false;

      if (linkedIdentity.rows.length > 0) {
        const userId = linkedIdentity.rows[0].user_id;
        const userRes = await client.query<DbMarketplaceUserRow>(
          `SELECT u.id, u.full_name, u.username, u.email, u.phone, u.password_hash,
                  u.avatar_url, u.location, u.status, u.is_verified,
                  u.email_verified, u.phone_verified, u.auth_provider,
                  u.wallet_balance_etb, u.created_at
           FROM users u
           WHERE u.id = $1
           LIMIT 1
           FOR UPDATE`,
          [userId]
        );
        userRow = userRes.rows[0] ?? null;

        if (!userRow) {
          throw new GoogleAuthVerificationError(
            "Linked account could not be found.",
            "USER_NOT_FOUND",
            404
          );
        }

        if (userRow.status === "suspended") {
          throw new GoogleAuthVerificationError(
            "Your account has been disabled. Please contact Shiromeda Support.",
            "ACCOUNT_DISABLED",
            403
          );
        }

        // Preserve manually edited profile fields; only populate missing info.
        const updatedUser = await client.query<DbMarketplaceUserRow>(
          `UPDATE users
           SET full_name = CASE
                 WHEN COALESCE(TRIM(full_name), '') = '' OR full_name = 'Shiromeda Member'
                 THEN $2
                 ELSE full_name
               END,
               avatar_url = COALESCE(NULLIF(TRIM(avatar_url), ''), $3),
               email_verified = TRUE,
               is_verified = TRUE,
               last_login_at = NOW()
           WHERE id = $1
           RETURNING id, full_name, username, email, phone, password_hash,
                     avatar_url, location, status, is_verified,
                     email_verified, phone_verified, auth_provider,
                     wallet_balance_etb, created_at`,
          [userRow.id, googleProfile.fullName, googleProfile.avatarUrl]
        );
        userRow = updatedUser.rows[0];

        await client.query(
          `UPDATE user_oauth_identities
           SET verified_email = $2,
               profile_image_url = COALESCE($3, profile_image_url),
               last_login_at = NOW()
           WHERE id = $1`,
          [
            linkedIdentity.rows[0].id,
            googleProfile.email,
            googleProfile.avatarUrl,
          ]
        );
      } else {
        // 2. Check if an account already exists with this Google-verified email
        const existingByEmail = await client.query<DbMarketplaceUserRow>(
          `SELECT u.id, u.full_name, u.username, u.email, u.phone, u.password_hash,
                  u.avatar_url, u.location, u.status, u.is_verified,
                  u.email_verified, u.phone_verified, u.auth_provider,
                  u.wallet_balance_etb, u.created_at
           FROM users u
           WHERE LOWER(u.email) = LOWER($1)
           LIMIT 1
           FOR UPDATE`,
          [googleProfile.email]
        );

        if (existingByEmail.rows.length > 0) {
          const existing = existingByEmail.rows[0];
          if (existing.status === "suspended") {
            throw new GoogleAuthVerificationError(
              "Your account has been disabled. Please contact Shiromeda Support.",
              "ACCOUNT_DISABLED",
              403
            );
          }

          // Require explicit user confirmation before linking an existing
          // password-protected account so users understand their wallet &
          // listings remain intact under the same Shiromeda account.
          if (existing.password_hash && !confirmLink) {
            throw new GoogleAuthVerificationError(
              "An account with this email already exists. Confirm linking to sign in with Google and keep your wallet, products, and orders.",
              "ACCOUNT_LINK_REQUIRED",
              409
            );
          }

          const identityId = `oid-${crypto.randomUUID().slice(0, 12)}`;
          await client.query(
            `INSERT INTO user_oauth_identities (
               id, user_id, provider, provider_user_id, verified_email, profile_image_url
             )
             VALUES ($1, $2, 'google', $3, $4, $5)
             ON CONFLICT (provider, provider_user_id) DO NOTHING`,
            [
              identityId,
              existing.id,
              googleProfile.sub,
              googleProfile.email,
              googleProfile.avatarUrl,
            ]
          );

          const updated = await client.query<DbMarketplaceUserRow>(
            `UPDATE users
             SET full_name = CASE
                   WHEN COALESCE(TRIM(full_name), '') = '' OR full_name = 'Shiromeda Member'
                   THEN $2
                   ELSE full_name
                 END,
                 avatar_url = COALESCE(NULLIF(TRIM(avatar_url), ''), $3),
                 email_verified = TRUE,
                 is_verified = TRUE,
                 last_login_at = NOW()
             WHERE id = $1
             RETURNING id, full_name, username, email, phone, password_hash,
                       avatar_url, location, status, is_verified,
                       email_verified, phone_verified, auth_provider,
                       wallet_balance_etb, created_at`,
            [existing.id, googleProfile.fullName, googleProfile.avatarUrl]
          );
          userRow = updated.rows[0];
          linkedExistingAccount = true;
        } else {
          // 3. First-time user creation with zero duplicate accounts
          const userId = `usr-${crypto.randomUUID().slice(0, 8)}`;
          const usernameBase = googleProfile.fullName
            .toLowerCase()
            .replace(/[^a-z0-9]+/g, "_")
            .replace(/^_|_$/g, "");
          const username = `${usernameBase || "member"}_${userId.slice(-4)}`;

          const insertedUser = await client.query<DbMarketplaceUserRow>(
            `INSERT INTO users (
               id, full_name, username, email, phone, password_hash, avatar_url,
               location, status, is_verified, email_verified, phone_verified,
               auth_provider, wallet_balance_etb, last_login_at
             )
             VALUES (
               $1, $2, $3, $4, NULL, NULL, $5,
               'Addis Ababa, Ethiopia', 'active', TRUE, TRUE, FALSE,
               'google', 0, NOW()
             )
             RETURNING id, full_name, username, email, phone, password_hash,
                       avatar_url, location, status, is_verified,
                       email_verified, phone_verified, auth_provider,
                       wallet_balance_etb, created_at`,
            [
              userId,
              googleProfile.fullName,
              username,
              googleProfile.email,
              googleProfile.avatarUrl,
            ]
          );
          userRow = insertedUser.rows[0];

          const identityId = `oid-${crypto.randomUUID().slice(0, 12)}`;
          await client.query(
            `INSERT INTO user_oauth_identities (
               id, user_id, provider, provider_user_id, verified_email, profile_image_url
             )
             VALUES ($1, $2, 'google', $3, $4, $5)`,
            [
              identityId,
              userRow.id,
              googleProfile.sub,
              googleProfile.email,
              googleProfile.avatarUrl,
            ]
          );
          isNewUser = true;
        }
      }

      const statsRes = await client.query<{
        listings_count: number;
        sales_and_rentals_count: number;
      }>(
        `SELECT
           (SELECT COUNT(*)::int FROM products p WHERE p.seller_id = $1) AS listings_count,
           (SELECT COUNT(*)::int FROM orders o WHERE o.seller_id = $1 OR o.customer_id = $1) AS sales_and_rentals_count`,
        [userRow.id]
      );

      userRow.listings_count = statsRes.rows[0]?.listings_count ?? 0;
      userRow.sales_and_rentals_count =
        statsRes.rows[0]?.sales_and_rentals_count ?? 0;

      return { userRow, isNewUser, linkedExistingAccount };
    });

    if (outcome.isNewUser) {
      void dispatchUserNotification({
        userId: outcome.userRow.id,
        type: "account_created",
        category: "system",
        title: "Welcome to Shiromeda",
        body: "Your Shiromeda marketplace account was created via Google Sign-In.",
        deepLink: "/settings/security",
        eventKey: `welcome_${outcome.userRow.id}`,
      });
    } else if (outcome.linkedExistingAccount) {
      void dispatchUserNotification({
        userId: outcome.userRow.id,
        type: "security_alert",
        category: "system",
        title: "Google Sign-In Linked",
        body: "Google Sign-In was linked to your Shiromeda account.",
        deepLink: "/settings/security",
        eventKey: `google_linked_${outcome.userRow.id}`,
      });
    }

    const tokens = issueUserTokens({
      id: outcome.userRow.id,
      email: outcome.userRow.email,
    });

    const response = NextResponse.json({
      data: {
        ...tokens,
        user: serializeMarketplaceUser(outcome.userRow),
        isNewUser: outcome.isNewUser,
        linkedExistingAccount: outcome.linkedExistingAccount,
      },
    });
    return setUserSessionCookie(response, tokens.accessToken);
  } catch (err) {
    if (err instanceof GoogleAuthVerificationError) {
      return NextResponse.json(
        {
          error: err.message,
          code: err.code,
          details:
            err.code === "ACCOUNT_LINK_REQUIRED"
              ? { email: googleProfile.email }
              : undefined,
        },
        { status: err.status }
      );
    }
    console.error("[Google Auth Error]", err instanceof Error ? err.message : "unknown");
    return NextResponse.json(
      {
        error: "Unable to complete Google sign-in right now.",
        code: "SERVER_ERROR",
      },
      { status: 500 }
    );
  }
}

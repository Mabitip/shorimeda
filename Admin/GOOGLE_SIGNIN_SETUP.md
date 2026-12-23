# Shiromeda – Google Sign-In OAuth Configuration

This document records the platform OAuth identifiers and server environment variables required for **Continue with Google** across the Flutter mobile/web app and Next.js REST API.

## 1. Google Cloud Project & OAuth Consent Screen
- **App Name:** `Shiromeda`
- **User Type:** `External`
- **Scopes:** `openid`, `email`, `profile`

## 2. OAuth 2.0 Client IDs (Configured for Project `shiromeda`)
### A. Web Application Client ID (Backend Audience Verification & Android `serverClientId`)
- **Client ID:** `873658549461-sp71v6m7je6bnb5oqhmrk4gpspgrhukh.apps.googleusercontent.com`
- **Application type:** Web application
- **Authorized JavaScript origins:**
  - `https://shorimeda.vercel.app`
  - `http://localhost`
- **Authorized redirect URIs:**
  - `https://shorimeda.vercel.app/api/auth/callback/google`
- **Where configured:**
  - **Next.js Backend (`Admin/.env.local` and Vercel Project Env Vars):**
    ```env
    GOOGLE_CLIENT_ID=873658549461-sp71v6m7je6bnb5oqhmrk4gpspgrhukh.apps.googleusercontent.com
    ```
  - **Flutter Build (`lib/config/oauth_config.dart`):** Configured as `defaultWebClientId` (overridable via `--dart-define=GOOGLE_WEB_CLIENT_ID=...`)
  - **Flutter Web (`web/index.html`):** Configured via `<meta name="google-signin-client_id">`

### B. Android OAuth Client ID
- **Client ID:** `873658549461-baq4i18e9vliopqj35iv38v2rafd8271.apps.googleusercontent.com`
- **Application type:** Android
- **Package name:** `com.shiromeda.shiromeda`
- **Debug SHA-1 fingerprint (`~/.android/debug.keystore`):**
  `0C:07:05:5A:F2:25:A3:0C:D5:94:7F:11:1C:A4:45:DC:EA:3F:DF:9F`
- **Debug SHA-256 fingerprint:**
  `95:D8:47:C5:67:F6:DF:56:1F:8F:69:62:38:93:D2:7B:83:CE:1B:2E:F3:5E:F3:30:C2:BC:99:FE:85:3B:0E:8F`
- **Release Builds:** Add the Play App Signing / release keystore SHA-1 & SHA-256 fingerprints in Google Cloud Console before publishing to Google Play.

### C. iOS OAuth Client ID (when an `ios/` runner is added)
- **Application type:** iOS
- **Bundle ID:** `com.shiromeda.shiromeda`
- **URL Scheme:** Add the reversed client ID (`com.googleusercontent.apps.<reversed-id>`) under `CFBundleURLTypes` in `ios/Runner/Info.plist` and pass `--dart-define=GOOGLE_IOS_CLIENT_ID=<ios-client-id>`.

## 3. Database Migration
Run inside `Admin/`:
```bash
node scripts/migrate-google-auth.mjs
# Reversible drop of user_oauth_identities:
node scripts/migrate-google-auth.mjs --down
```

## 4. Security Notes
- Never store Google Client Secrets inside Flutter source code.
- Never trust client-supplied email or Google user IDs; `POST /api/auth/google` verifies the Google ID token signature, issuer, expiration, audience (`GOOGLE_CLIENT_ID`), and `email_verified === true` on the Next.js server via `google-auth-library`.

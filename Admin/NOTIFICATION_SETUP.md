# Shiromeda Notification & Push Setup Guide

## 1. Real-Time Architecture Summary
- **In-App Live Delivery**: Authenticated clients connect to `GET /api/notifications/events` (Server-Sent Events / SSE) with automatic exponential backoff reconnect and delta sync (`GET /api/notifications?since=...`).
- **Mobile & Web Push**: Next.js `dispatchUserNotification` sends FCM HTTP v1 payloads via `firebase-admin` (`Admin/lib/notifications/fcm-admin.ts`) across Android (`shiromeda_*` channels), iOS (`apns`), and Web (`webpush` + `web/firebase-messaging-sw.js`).
- **Scheduled, Recurring & Lifecycle Sweeps**: `GET/POST /api/notifications/cron` executes:
  - Scheduled & recurring Admin campaigns (`daily`, `weekly`, `monthly`)
  - 48-hour product expiry warnings & automated expired-listing notifications
  - 24-hour unread conversation reminders

## 2. Firebase & Push Credentials

### Next.js Backend (`Admin/.env.local` & Vercel Environment Variables)
Set either the full JSON string or individual fields (never expose in Flutter client code):
```env
FIREBASE_PROJECT_ID=your-firebase-project-id
FIREBASE_CLIENT_EMAIL=firebase-adminsdk-xxxx@your-project.iam.gserviceaccount.com
FIREBASE_PRIVATE_KEY="-----BEGIN PRIVATE KEY-----\n...\n-----END PRIVATE KEY-----\n"
# Or single variable:
# FIREBASE_SERVICE_ACCOUNT_JSON={"type":"service_account",...}
CRON_SECRET=your-random-cron-secret
```

### Flutter Android (`com.shiromeda.shiromeda`)
1. Download `google-services.json` from Firebase Console -> Project Settings -> Your Android App (`com.shiromeda.shiromeda`).
2. Place it at `c:\shiromeda\android\app\google-services.json` (already wired cleanly in `android/app/build.gradle.kts`).

### Flutter Web Push
1. Ensure Firebase Cloud Messaging Web configuration / VAPID key is enabled in Firebase Console -> Cloud Messaging -> Web Push certificates.
2. Service worker is pre-configured at `c:\shiromeda\web\firebase-messaging-sw.js`.

### Optional Email Channel
Configure `RESEND_API_KEY` and `EMAIL_FROM` (or `EMAIL_WEBHOOK_URL`) in `Admin/.env.local` / Vercel to deliver email notifications when users enable **Email Notifications** in Notification Settings.

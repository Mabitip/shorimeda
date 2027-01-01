/* Shiromeda Web Push Service Worker (Firebase Messaging + Notification Click Routing) */
self.addEventListener("push", (event) => {
  if (!event.data) return;
  let payload = {};
  try {
    payload = event.data.json();
  } catch (_) {
    payload = { notification: { title: "Shiromeda", body: event.data.text() } };
  }

  const notif = payload.notification || {};
  const data = payload.data || {};
  const title = notif.title || data.title || "Shiromeda";
  const body = notif.body || data.body || "You have a new notification.";
  const deepLink = data.deepLink || "/notifications";

  event.waitUntil(
    self.registration.showNotification(title, {
      body,
      icon: notif.icon || "/icons/Icon-192.png",
      badge: "/icons/Icon-192.png",
      image: notif.image || data.imageUrl || undefined,
      data: { deepLink },
      tag: data.notificationId || "shiromeda-push",
    })
  );
});

self.addEventListener("notificationclick", (event) => {
  event.notification.close();
  const deepLink = event.notification?.data?.deepLink || "/notifications";
  const targetUrl = "/#" + deepLink;

  event.waitUntil(
    clients.matchAll({ type: "window", includeUncontrolled: true }).then((windowClients) => {
      for (const client of windowClients) {
        if ("focus" in client) {
          client.navigate(targetUrl);
          return client.focus();
        }
      }
      if (clients.openWindow) {
        return clients.openWindow(targetUrl);
      }
      return null;
    })
  );
});

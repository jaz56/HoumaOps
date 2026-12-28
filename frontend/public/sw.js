// Service worker: lets the page open without network. It never handles /api:
// the app itself keeps the last known state and the reports waiting to be sent.
const CACHE = "houmaops";
const FILES = [
  "/",
  "/index.js",
  "/index.css",
  "/baloo-bhaijaan-2-latin-wght-normal.woff2",
  "/baloo-bhaijaan-2-arabic-wght-normal.woff2",
  "/icon.svg",
  "/manifest.webmanifest",
];

self.addEventListener("install", (event) => {
  self.skipWaiting(); // a new version does not wait for the old tabs to close
  event.waitUntil(caches.open(CACHE).then((cache) => cache.addAll(FILES)));
});

self.addEventListener("activate", (event) => event.waitUntil(self.clients.claim()));

self.addEventListener("fetch", (event) => {
  const { pathname } = new URL(event.request.url);
  if (FILES.includes(pathname)) event.respondWith(networkFirst(pathname));
});

// The network gives the newest version. After 3 seconds, or on an error, use the copy.
async function networkFirst(pathname) {
  const cache = await caches.open(CACHE);
  try {
    const response = await fetch(pathname, { signal: AbortSignal.timeout(3000) });
    if (!response.ok) throw new Error(`HTTP ${response.status}`);
    await cache.put(pathname, response.clone());
    return response;
  } catch {
    return (await cache.match(pathname)) ?? Response.error();
  }
}

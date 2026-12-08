// Service worker mínimo: deixa o Rumo instalável e mostra uma página simples sem conexão.
// Dados do projeto não ficam em cache: o quadro é sempre o do servidor.
const OFFLINE = "/offline.html"

self.addEventListener("install", (event) => {
  event.waitUntil(caches.open("rumo-v1").then((cache) => cache.addAll([OFFLINE, "/icon.svg"])))
  self.skipWaiting()
})

self.addEventListener("activate", (event) => event.waitUntil(self.clients.claim()))

self.addEventListener("fetch", (event) => {
  if (event.request.mode !== "navigate") return
  event.respondWith(fetch(event.request).catch(() => caches.match(OFFLINE)))
})

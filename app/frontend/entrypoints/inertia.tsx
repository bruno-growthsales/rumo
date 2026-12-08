import { createInertiaApp } from '@inertiajs/react'
import { actionCable } from '@inertiajs/core/actionCable'
import { createConsumer } from '@rails/actioncable'
import { applyTheme, watchSystemTheme } from '@/lib/theme'

applyTheme()
watchSystemTheme()

// Instalável no celular (PWA).
if ('serviceWorker' in navigator && import.meta.env.PROD) {
  navigator.serviceWorker.register('/service-worker.js').catch(() => {})
}

void createInertiaApp({
  pages: '../pages',
  serverHead: true,
  title: (title) => (title ? `${title} · Rumo` : 'Rumo'),
  strictMode: true,
  // Props marcadas com InertiaRails.live atualizam sozinhas quando alguém muda o projeto.
  live: actionCable({ consumer: () => createConsumer() }),
  defaults: {
    form: { forceIndicesArrayFormatInFormData: false, withAllErrors: true },
    visitOptions: () => ({ queryStringArrayFormat: 'brackets' }),
  },
}).catch((error) => {
  if (document.getElementById('app')) throw error
  console.error('Inertia root element not found.')
})

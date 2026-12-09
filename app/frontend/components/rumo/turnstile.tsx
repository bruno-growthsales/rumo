import { useEffect, useRef } from 'react'
import { usePage } from '@inertiajs/react'
import { useI18n } from '@/lib/i18n'

type TurnstileApi = {
  render: (el: HTMLElement, opts: Record<string, unknown>) => string
  reset: (id: string) => void
  remove: (id: string) => void
}
declare global {
  interface Window { turnstile?: TurnstileApi }
}

const SRC = 'https://challenges.cloudflare.com/turnstile/v0/api.js?render=explicit'
let loading: Promise<TurnstileApi> | null = null

// Carrega o script da Cloudflare uma vez só, na primeira tela que precisar.
function load(): Promise<TurnstileApi> {
  if (window.turnstile) return Promise.resolve(window.turnstile)
  loading ??= new Promise((resolve, reject) => {
    const s = document.createElement('script')
    s.src = SRC
    s.async = true
    s.onload = () => (window.turnstile ? resolve(window.turnstile) : reject(new Error('turnstile')))
    s.onerror = () => { loading = null; reject(new Error('turnstile')) }
    document.head.appendChild(s)
  })
  return loading
}

// Cloudflare Turnstile dentro do formulário: o widget põe o token num campo
// escondido (cf-turnstile-response) que vai junto no envio. Sem chave
// configurada no servidor, não aparece nada. O token vale uma vez: depois de
// cada envio (processing volta a false) o widget gera outro.
export function Turnstile({ processing }: { processing: boolean }) {
  const { turnstileSiteKey } = usePage().props as { turnstileSiteKey?: string | null }
  const { locale } = useI18n()
  const box = useRef<HTMLDivElement>(null)
  const id = useRef<string | null>(null)
  const sent = useRef(false)

  useEffect(() => {
    if (!turnstileSiteKey || !box.current) return
    let alive = true
    load()
      .then((ts) => {
        if (!alive || !box.current) return
        id.current = ts.render(box.current, { sitekey: turnstileSiteKey, theme: 'auto', language: locale.toLowerCase(), size: 'flexible' })
      })
      .catch(() => {})
    return () => {
      alive = false
      if (id.current) window.turnstile?.remove(id.current)
      id.current = null
    }
  }, [turnstileSiteKey, locale])

  useEffect(() => {
    if (processing) sent.current = true
    else if (sent.current && id.current) {
      sent.current = false
      window.turnstile?.reset(id.current)
    }
  }, [processing])

  if (!turnstileSiteKey) return null
  return <div ref={box} data-turnstile="" className="min-h-[65px]" />
}

import { useEffect, useState } from 'react'
import { cn } from '@/lib/utils'
import { useProject } from './context'

type Similar = { id: number; title: string; stage: number; stageName: string; projectId: number }

// Só pergunta ao servidor a partir de 8 letras, para não avisar com qualquer palavra solta.
const MIN_LETTERS = 8
const letters = (s: string) => s.replace(/[^\p{L}]/gu, '').length

// "Já existe algo parecido?": enquanto se digita o título de um card novo, até 3 cards
// do projeto parecidos (título por trigramas e, com IA ligada, sentido por embeddings,
// no servidor). Só avisa; não impede criar.
// except: o card que não conta (o pai, numa subtarefa).
export function SimilarCards({ projectId, text, except, className }: { projectId: number; text: string; except?: number; className?: string }) {
  const { t } = useProject().i18n
  const [items, setItems] = useState<Similar[]>([])
  const q = text.trim()
  const enough = letters(q) >= MIN_LETTERS

  useEffect(() => {
    if (!enough) return setItems([])
    const ctrl = new AbortController()
    const timer = setTimeout(() => {
      const params = new URLSearchParams({ q, ...(except ? { except: String(except) } : {}) })
      fetch(`/projects/${projectId}/cards/similar?${params}`, { headers: { Accept: 'application/json' }, signal: ctrl.signal })
        .then((r) => (r.ok ? r.json() : []))
        .then(setItems)
        .catch(() => {})
    }, 250)
    return () => {
      clearTimeout(timer)
      ctrl.abort()
    }
  }, [q, enough, projectId, except])

  if (!enough || !items.length) return null
  return (
    <div role="status" aria-live="polite" data-testid="similar-cards" className={cn('rounded-md border border-dashed border-line bg-paper-2 px-3 py-2 text-sm', className)}>
      <p className="text-xs font-medium text-ink-2">{t('similar.title')}</p>
      <ul className="mt-1 grid gap-0.5">
        {items.map((c) => (
          <li key={c.id}>
            {/* Nova aba: o que já foi digitado aqui continua no formulário. */}
            <a
              href={`/projects/${c.projectId}?card=${c.id}`}
              target="_blank"
              rel="noopener noreferrer"
              aria-label={t('similar.open', { title: c.title })}
              className="flex items-baseline gap-2 rounded-sm text-ink hover:text-brand hover:underline focus-visible:outline-2 focus-visible:outline-brand"
            >
              <span className="truncate">{c.title}</span>
              <span className="shrink-0 text-xs text-ink-3">{c.stageName}</span>
            </a>
          </li>
        ))}
      </ul>
      <p className="mt-1 text-xs text-ink-3">{t('similar.hint')}</p>
    </div>
  )
}

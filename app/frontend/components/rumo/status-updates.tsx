import { useState } from 'react'
import type { Card, Health, StatusEntry } from '@/types'
import { api } from '@/lib/actions'
import { useI18n, type Key } from '@/lib/i18n'
import { cn } from '@/lib/utils'
import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { Segmented } from './segmented'
import { useProject } from './context'

export const HEALTHS: Health[] = ['on_track', 'at_risk', 'off_track']
const NOTE_MAX = 280
// Mesmos tons da situação das metas; vermelho só para o que já saiu do prazo.
const TONE: Record<Health, string> = { on_track: 'bg-ok-50 text-ok-fg', at_risk: 'bg-warn-50 text-warn-fg', off_track: 'bg-danger-50 text-danger-2' }

// Selo de saúde da última atualização de status.
// Fora do projeto também (jornada do objetivo): o idioma vem da página.
export function HealthBadge({ health, className }: { health: Health; className?: string }) {
  const { t } = useI18n()
  return <span className={cn('inline-flex h-5 items-center rounded-full px-2 text-xs font-medium whitespace-nowrap', TONE[health], className)}>{t(`team.healths.${health}` as Key)}</span>
}

// Status do card no drawer: postar uma atualização curta e ver as anteriores (só acrescenta).
export function StatusUpdates({ card, items, bare }: { card: Card; items: StatusEntry[]; bare?: boolean }) {
  const ctx = useProject()
  const { t, fmt } = ctx.i18n
  const [health, setHealth] = useState<Health>(card.status?.health ?? 'on_track')
  const [note, setNote] = useState('')
  // Enquanto o histórico do card carrega, mostra ao menos a última.
  const list = items.length ? items : card.status ? [card.status] : []
  return (
    <section className="grid gap-3" aria-label={t('team.status.title')}>
      {!bare && <h3 className="text-sm font-semibold">{t('team.status.title')}</h3>}
      {card.canEdit && card.stage < 4 && (
        <form
          className="grid gap-2"
          onSubmit={(e) => {
            e.preventDefault()
            api.postStatus(card.id, health, note, 'card', () => setNote(''))
          }}
        >
          <Segmented<Health> value={health} label={t('team.status.health')} options={HEALTHS.map((h) => [h, t(`team.healths.${h}` as Key)])} onChange={setHealth} />
          <div className="flex gap-2">
            <Input value={note} maxLength={NOTE_MAX} onChange={(e) => setNote(e.target.value)} placeholder={t('team.status.note')} aria-label={t('team.status.note')} className="bg-paper" />
            <Button type="submit" size="sm" className="h-9">{t('team.status.post')}</Button>
          </div>
        </form>
      )}
      {list.length === 0 ? (
        <p className="text-sm text-muted-foreground">{t('team.status.empty')}</p>
      ) : (
        <ul className="grid gap-2">
          {list.map((s) => (
            <li key={s.id} className="grid gap-1 rounded-lg border bg-paper-3 p-3 text-sm">
              <div className="flex items-center justify-between gap-2 text-xs text-muted-foreground">
                <HealthBadge health={s.health} />
                <span>
                  <span className="font-medium text-ink">{s.userName}</span> · <time dateTime={s.at}>{fmt(s.at)}, {s.at.slice(11, 16)}</time>
                </span>
              </div>
              {s.note && <p className="whitespace-pre-wrap">{s.note}</p>}
            </li>
          ))}
        </ul>
      )}
    </section>
  )
}

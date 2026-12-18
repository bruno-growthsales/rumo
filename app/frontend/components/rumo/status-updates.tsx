import { useState } from 'react'
import { ChevronDown } from 'lucide-react'
import type { Card, Health } from '@/types'
import { api } from '@/lib/actions'
import { useI18n, type Key } from '@/lib/i18n'
import { cn } from '@/lib/utils'
import { Input } from '@/components/ui/input'
import { Popover, PopoverContent, PopoverTrigger } from '@/components/ui/popover'
import { Chip, ChipText, PopTitle, type ChipSize, type ChipTone } from './chip'
import { useProject } from './context'

export const HEALTHS: Health[] = ['on_track', 'at_risk', 'off_track']
const NOTE_MAX = 280
// Mesmos tons da situação das metas; vermelho só para o que já saiu do prazo.
const TONE: Record<Health, string> = { on_track: 'bg-ok-50 text-ok-fg', at_risk: 'bg-warn-50 text-warn-fg', off_track: 'bg-danger-50 text-danger-2' }
const CHIP_TONE: Record<Health, ChipTone> = { on_track: 'ok', at_risk: 'warn', off_track: 'danger' }
const DOT: Record<Health, string> = { on_track: 'bg-ok', at_risk: 'bg-warn-fg', off_track: 'bg-danger' }

// Selo de saúde da última atualização de status.
// Fora do projeto também (jornada do objetivo): o idioma vem da página.
export function HealthBadge({ health, className }: { health: Health; className?: string }) {
  const { t } = useI18n()
  return <span className={cn('inline-flex h-5 items-center rounded-full px-2 text-xs font-medium whitespace-nowrap', TONE[health], className)}>{t(`team.healths.${health}` as Key)}</span>
}

// Saúde do card num clique: o chip abre as três opções; escolher já posta a atualização
// (StatusUpdate só acrescenta). A nota é opcional e vai junto se for escrita antes.
// As anteriores aparecem no Histórico do card (registros status.*).
export function HealthChip({ card, size, via = 'card' }: { card: Card; size?: ChipSize; via?: string }) {
  const ctx = useProject()
  const { t, fmt } = ctx.i18n
  const [open, setOpen] = useState(false)
  const [note, setNote] = useState('')
  const [sending, setSending] = useState(false)
  const current = card.status?.health ?? null
  const text = current ? t(`team.healths.${current}` as Key) : t('chips.health.none')
  const label = `${t('chips.health.label')}: ${text}`
  const canPost = card.canEdit && card.stage < 4
  if (!canPost)
    return current ? <ChipText size={size} tone={CHIP_TONE[current]} aria-label={label}>{text}</ChipText> : null
  const post = (h: Health) => {
    setSending(true)
    api.postStatus(card.id, h, note.trim(), via, () => {
      setNote('')
      setOpen(false)
    })
    // O aviso de erro vem do servidor; o botão volta a funcionar de todo jeito.
    window.setTimeout(() => setSending(false), 600)
  }
  return (
    <Popover open={open} onOpenChange={setOpen}>
      <PopoverTrigger asChild>
        <Chip size={size} tone={current ? CHIP_TONE[current] : 'empty'} aria-label={label} className="font-medium">
          {text}
          <ChevronDown className="opacity-60" aria-hidden="true" />
        </Chip>
      </PopoverTrigger>
      <PopoverContent align="start" className="w-72 gap-2 p-2">
        <PopTitle>{t('chips.health.pick')}</PopTitle>
        <Input
          value={note}
          maxLength={NOTE_MAX}
          onChange={(e) => setNote(e.target.value)}
          placeholder={t('chips.health.noteHint')}
          aria-label={t('chips.health.note')}
          className="h-8 bg-paper-3 text-sm"
          onKeyDown={(e) => e.key === 'Enter' && current && (e.preventDefault(), post(current))}
        />
        <div role="group" aria-label={t('chips.health.pick')} className="grid gap-0.5">
          {HEALTHS.map((h) => (
            <button
              key={h}
              type="button"
              disabled={sending}
              aria-pressed={current === h}
              onClick={() => post(h)}
              className={cn('flex min-h-9 items-center gap-2.5 rounded-md px-2 text-left text-sm hover:bg-paper-2 disabled:opacity-60', current === h && 'bg-paper-2 font-medium')}
            >
              <span className={cn('size-2 shrink-0 rounded-full', DOT[h])} aria-hidden="true" />
              {t(`team.healths.${h}` as Key)}
            </button>
          ))}
        </div>
        {card.status && (
          <p className="px-1 text-xs text-muted-foreground">
            {t('chips.health.last', { who: card.status.userName, date: fmt(card.status.at) })}
            {card.status.note && <span className="block truncate text-ink-3" title={card.status.note}>“{card.status.note}”</span>}
            <span className="block">{t('chips.health.older')}</span>
          </p>
        )}
      </PopoverContent>
    </Popover>
  )
}

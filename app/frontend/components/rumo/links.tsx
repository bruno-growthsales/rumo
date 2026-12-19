import { useEffect, useState } from 'react'
import { ChevronDown, ChevronRight, Link2, Lock, Search, X } from 'lucide-react'
import type { Card, CardLink, Dependency, LinkedCard } from '@/types'
import { api } from '@/lib/actions'
import type { Key } from '@/lib/i18n'
import { cn } from '@/lib/utils'
import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { Label } from '@/components/ui/label'
import { Popover, PopoverContent, PopoverTrigger } from '@/components/ui/popover'
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/components/ui/select'
import { Tooltip, TooltipContent, TooltipTrigger } from '@/components/ui/tooltip'
import { Chip, ChipText, PopTitle, type ChipSize } from './chip'
import { useProject } from './context'
import { linkCode } from './log-text'

const KINDS = ['blocked_by', 'blocks', 'relates', 'duplicates'] as const
const TYPES: Dependency[] = ['fs', 'ss', 'ff', 'sf']

type Hit = { type: string; cardId: number; cardTitle: string; projectName: string }

// Código da ligação do ponto de vista do card (o mesmo formato do histórico).
const codeOf = (l: CardLink) => {
  if (l.kind === 'blocks') return [l.out ? 'blocks' : 'blocked_by', l.type, l.lag].join(':')
  if (l.kind === 'duplicates') return l.out ? 'duplicates' : 'duplicated_by'
  return 'relates'
}

// Selo "Bloqueado por N" com as predecessoras na dica (quadro, lista e Fazer).
export function BlockedBadge({ card, className }: { card: Card; className?: string }) {
  const ctx = useProject()
  const { t } = ctx.i18n
  const list = card.blockedBy ?? []
  if (!list.length || card.stage >= 4) return null
  const label = t('n.blockedBy', { count: list.length })
  const names = list.map((b) => `${b.title ?? t('links.hidden')} · ${ctx.stage(b.stage)}`)
  return (
    <Tooltip>
      <TooltipTrigger asChild>
        <span tabIndex={0} className={cn('inline-flex shrink-0 items-center gap-1 rounded-full bg-warn-50 px-2 py-0.5 text-xs whitespace-nowrap text-warn-fg', className)} aria-label={`${label}: ${names.join('; ')}`} data-testid="blocked-badge">
          <Lock className="size-3" aria-hidden="true" />
          {label}
        </span>
      </TooltipTrigger>
      <TooltipContent>
        <ul>
          {names.map((n, i) => (
            <li key={list[i].id}>{n}</li>
          ))}
        </ul>
      </TooltipContent>
    </Tooltip>
  )
}

// Dependências direto no topo do card: "Bloqueado por N", "N ligações" ou "Dependências".
// O popover lista as ligações (× remove) e busca um card pelo título para ligar. Por padrão
// a ligação nova é "bloqueado por", fim → início, sem folga; o resto fica em "Mais opções".
export function DepsChip({ card, size }: { card: Card; size?: ChipSize }) {
  const ctx = useProject()
  const { t } = ctx.i18n
  const [open, setOpen] = useState(false)
  const [more, setMore] = useState(false)
  const [kind, setKind] = useState<(typeof KINDS)[number]>('blocked_by')
  const [type, setType] = useState<Dependency>('fs')
  const [lag, setLag] = useState('0')
  const [q, setQ] = useState('')
  const [hits, setHits] = useState<Hit[]>([])
  const [error, setError] = useState<string | null>(null)
  useEffect(() => {
    setQ('')
    setError(null)
    setMore(false)
    setKind('blocked_by')
    setType('fs')
    setLag('0')
  }, [card.id])

  const links = card.links ?? []
  const linked = new Set([card.id, ...links.map((l) => l.card.id)])
  // Busca nos projetos da pessoa (o servidor ainda confere se dá pra editar os dois).
  useEffect(() => {
    if (q.trim().length < 2) return setHits([])
    const ctrl = new AbortController()
    const id = setTimeout(() => {
      fetch(`/search?q=${encodeURIComponent(q.trim())}`, { headers: { Accept: 'application/json' }, signal: ctrl.signal })
        .then((r) => r.json())
        .then((list: Hit[]) => setHits(list.filter((h) => h.type === 'card')))
        .catch(() => {})
    }, 200)
    return () => {
      clearTimeout(id)
      ctrl.abort()
    }
  }, [q])

  const canEdit = card.canEdit && card.stage !== 5
  const blocked = card.stage < 4 ? card.blockedBy ?? [] : []
  const text = blocked.length ? t('n.blockedBy', { count: blocked.length }) : links.length ? t('chips.deps.links', { count: links.length }) : t('chips.deps.none')
  const tone = blocked.length ? 'warn' : links.length ? 'plain' : 'empty'
  const label = `${t('chips.deps.title')}: ${text}`
  if (!links.length && !canEdit) return null
  if (!canEdit) return <ChipText size={size} tone={tone} aria-label={label}>{blocked.length > 0 && <Lock aria-hidden="true" />}{text}</ChipText>

  const blocking = kind === 'blocks' || kind === 'blocked_by'
  const add = (other: number) => {
    setError(null)
    api.link(card.id, { other_id: other, kind, ...(blocking ? { dependency: type, lag_days: Number(lag) || 0 } : {}) }, ctx.via, () => setQ(''), (errors) => setError(Object.values(errors)[0] ?? null))
  }
  const name = (c: LinkedCard) => c.title ?? t('links.hidden')
  const local = (c: LinkedCard) => ctx.project.cards.some((x) => x.id === c.id)
  const stillBlocking = new Set(blocked.map((b) => b.id))
  const shown = hits.filter((h) => !linked.has(h.cardId))

  return (
    <Popover open={open} onOpenChange={setOpen}>
      <PopoverTrigger asChild>
        <Chip size={size} tone={tone} aria-label={label} data-testid={blocked.length ? 'deps-blocked' : undefined}>
          {blocked.length ? <Lock aria-hidden="true" /> : <Link2 aria-hidden="true" />}
          {text}
        </Chip>
      </PopoverTrigger>
      <PopoverContent align="start" className="w-[min(24rem,calc(100vw-2rem))] gap-2 p-2">
        <PopTitle>{t('chips.deps.title')}</PopTitle>
        {links.length > 0 ? (
          // Uma ligação por linha: título em cima (até 2 linhas) e, embaixo, o tipo e a etapa.
          // min-w-0 em tudo porque item de grid não encolhe sozinho e empurrava o × para fora.
          <ul className="grid min-w-0 grid-cols-1 gap-0.5" aria-label={t('chips.deps.title')}>
            {links.map((l) => (
              <li key={l.id} className="flex min-w-0 items-start gap-2 rounded-md px-1.5 py-1.5 hover:bg-paper-2">
                <div className="grid min-w-0 flex-1 gap-0.5">
                  {local(l.card) ? (
                    <button type="button" className="line-clamp-2 min-w-0 text-left text-sm break-words hover:underline" onClick={() => { setOpen(false); ctx.openCard(l.card.id) }}>
                      {name(l.card)}
                    </button>
                  ) : (
                    <span className="line-clamp-2 min-w-0 text-sm break-words">
                      {name(l.card)}
                      {l.card.projectName && <span className="text-muted-foreground"> · {l.card.projectName}</span>}
                    </span>
                  )}
                  <span className="flex min-w-0 flex-wrap items-center gap-x-1.5 text-xs">
                    <span className={stillBlocking.has(l.card.id) && !l.out ? 'text-warn-fg' : 'text-muted-foreground'}>{linkCode(ctx.i18n, codeOf(l))}</span>
                    <span className="text-muted-2" aria-hidden="true">·</span>
                    <span className={l.card.stage >= 4 ? 'text-ok-fg' : 'text-muted-foreground'}>{ctx.stage(l.card.stage)}</span>
                  </span>
                </div>
                <Button variant="ghost" size="icon-xs" className="shrink-0" aria-label={t('links.remove', { title: name(l.card) })} onClick={() => api.unlink(l.id, ctx.via)}>
                  <X />
                </Button>
              </li>
            ))}
          </ul>
        ) : (
          <p className="px-1 text-sm text-muted-foreground">{t('chips.deps.empty')}</p>
        )}
        <div className="grid gap-1.5 border-t pt-2">
          <div className="relative">
            <Search className="pointer-events-none absolute top-1/2 left-2.5 size-3.5 -translate-y-1/2 text-muted-foreground" aria-hidden="true" />
            <Input autoFocus value={q} onChange={(e) => setQ(e.target.value)} placeholder={t('links.search')} aria-label={t('links.searchLabel')} className="h-9 bg-paper-3 pl-8" />
          </div>
          {q.trim().length >= 2 && (
            <ul className="grid max-h-56 min-w-0 grid-cols-1 gap-0.5 overflow-y-auto" aria-label={t('links.add')}>
              {shown.map((h) => (
                <li key={h.cardId}>
                  <button type="button" className="flex w-full items-center gap-2 rounded-md px-2 py-1.5 text-left text-sm hover:bg-paper-2" onClick={() => add(h.cardId)}>
                    <span className="min-w-0 flex-1 truncate">{h.cardTitle}</span>
                    <span className="truncate text-xs text-muted-foreground">{h.projectName}</span>
                  </button>
                </li>
              ))}
              {!shown.length && <li className="px-2 py-1.5 text-sm text-muted-foreground">{t('links.noResults')}</li>}
            </ul>
          )}
          {error && <p className="text-sm text-danger-2" role="alert">{error}</p>}
          <button type="button" aria-expanded={more} onClick={() => setMore(!more)} className="inline-flex items-center gap-1 justify-self-start rounded-md px-1 text-xs text-muted-foreground hover:text-ink">
            {more ? <ChevronDown className="size-3.5" aria-hidden="true" /> : <ChevronRight className="size-3.5" aria-hidden="true" />}
            {t('chips.deps.options')}
            {!more && <span className="text-ink-3">· {[t(`links.kinds.${kind}` as Key), blocking ? t(`links.types.${type}` as Key) : null].filter(Boolean).join(' · ')}</span>}
          </button>
          {more && (
            <div className="grid gap-2 sm:grid-cols-[1fr_1fr_4.5rem]">
              <div className="grid gap-1">
                <Label className="text-xs">{t('links.kind')}</Label>
                <Select value={kind} onValueChange={(v) => setKind(v as typeof kind)}>
                  <SelectTrigger size="sm" className="w-full bg-paper-3" aria-label={t('links.kind')}>
                    <SelectValue />
                  </SelectTrigger>
                  <SelectContent>
                    {KINDS.map((k) => (
                      <SelectItem key={k} value={k}>
                        {t(`links.kinds.${k}` as Key)}
                      </SelectItem>
                    ))}
                  </SelectContent>
                </Select>
              </div>
              {blocking && (
                <>
                  <div className="grid gap-1">
                    <Label className="text-xs">{t('links.type')}</Label>
                    <Select value={type} onValueChange={(v) => setType(v as Dependency)}>
                      <SelectTrigger size="sm" className="w-full bg-paper-3" aria-label={t('links.type')}>
                        <SelectValue />
                      </SelectTrigger>
                      <SelectContent>
                        {TYPES.map((k) => (
                          <SelectItem key={k} value={k}>
                            {t(`links.types.${k}` as Key)}
                          </SelectItem>
                        ))}
                      </SelectContent>
                    </Select>
                  </div>
                  <div className="grid gap-1">
                    <Label htmlFor={`link-lag-${card.id}`} className="text-xs">{t('links.lag')}</Label>
                    <Input id={`link-lag-${card.id}`} type="number" step={1} min={-365} max={365} value={lag} onChange={(e) => setLag(e.target.value)} className="h-8 bg-paper-3" />
                  </div>
                </>
              )}
            </div>
          )}
        </div>
      </PopoverContent>
    </Popover>
  )
}

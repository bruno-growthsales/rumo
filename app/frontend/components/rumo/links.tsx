import { useEffect, useState } from 'react'
import { Link2, Lock, X } from 'lucide-react'
import type { Card, CardLink, Dependency, LinkedCard } from '@/types'
import { api } from '@/lib/actions'
import type { Key } from '@/lib/i18n'
import { cn } from '@/lib/utils'
import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { Label } from '@/components/ui/label'
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/components/ui/select'
import { Tooltip, TooltipContent, TooltipTrigger } from '@/components/ui/tooltip'
import { useProject } from './context'
import { linkCode } from './log-text'

const KINDS = ['blocks', 'blocked_by', 'relates', 'duplicates'] as const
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

// Seção "Ligações" do card: lista, remoção e nova ligação por busca de card.
// bare: sem o título (o painel do card já mostra o da seção recolhível).
export function CardLinks({ card, bare }: { card: Card; bare?: boolean }) {
  const ctx = useProject()
  const { t } = ctx.i18n
  const [kind, setKind] = useState<(typeof KINDS)[number]>('blocks')
  const [type, setType] = useState<Dependency>('fs')
  const [lag, setLag] = useState('0')
  const [q, setQ] = useState('')
  const [hits, setHits] = useState<Hit[]>([])
  const [error, setError] = useState<string | null>(null)
  useEffect(() => {
    setQ('')
    setError(null)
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
  if (!links.length && !canEdit) return null
  const blocking = kind === 'blocks' || kind === 'blocked_by'
  const add = (other: number) => {
    setError(null)
    api.link(card.id, { other_id: other, kind, ...(blocking ? { dependency: type, lag_days: Number(lag) || 0 } : {}) }, ctx.via, () => setQ(''), (errors) => setError(Object.values(errors)[0] ?? null))
  }
  const name = (c: LinkedCard) => c.title ?? t('links.hidden')
  const local = (c: LinkedCard) => ctx.project.cards.some((x) => x.id === c.id)

  return (
    <section className="grid grid-cols-1 gap-2" aria-label={t('links.title')}>
      {!bare && (
        <h3 className="flex items-center gap-1.5 text-sm font-semibold">
          <Link2 className="size-4" aria-hidden="true" />
          {t('links.title')}
        </h3>
      )}
      {links.length > 0 ? (
        <ul className="divide-y border-t">
          {links.map((l) => (
            <li key={l.id} className="flex min-h-10 items-center gap-3 py-1.5">
              <span className="w-32 shrink-0 text-xs text-muted-foreground">{linkCode(ctx.i18n, codeOf(l))}</span>
              {local(l.card) ? (
                <button type="button" className="min-w-0 flex-1 truncate text-left text-sm" onClick={() => ctx.openCard(l.card.id)}>
                  {name(l.card)}
                </button>
              ) : (
                <span className="min-w-0 flex-1 truncate text-sm">
                  {name(l.card)}
                  {l.card.projectName && <span className="text-muted-foreground"> · {l.card.projectName}</span>}
                </span>
              )}
              <span className={cn('text-xs whitespace-nowrap', l.card.stage >= 4 ? 'text-ok-fg' : 'text-muted-foreground')}>{ctx.stage(l.card.stage)}</span>
              {canEdit && (
                <Button variant="ghost" size="icon" className="size-7" aria-label={t('links.remove', { title: name(l.card) })} onClick={() => api.unlink(l.id, ctx.via)}>
                  <X />
                </Button>
              )}
            </li>
          ))}
        </ul>
      ) : (
        <p className="border-t pt-3 text-sm text-muted-foreground">{t('links.empty')}</p>
      )}
      {canEdit && (
        <div className="grid gap-2 rounded-md border border-line bg-paper-2 p-3">
          <div className="grid gap-2 sm:grid-cols-[1fr_1fr_6rem]">
            <div className="grid gap-1">
              <Label className="text-xs">{t('links.kind')}</Label>
              <Select value={kind} onValueChange={(v) => setKind(v as typeof kind)}>
                <SelectTrigger className="w-full bg-paper-3" aria-label={t('links.kind')}>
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
                    <SelectTrigger className="w-full bg-paper-3" aria-label={t('links.type')}>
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
                  <Label htmlFor="link-lag" className="text-xs">{t('links.lag')}</Label>
                  <Input id="link-lag" type="number" step={1} min={-365} max={365} value={lag} onChange={(e) => setLag(e.target.value)} className="bg-paper-3" />
                </div>
              </>
            )}
          </div>
          <Input value={q} onChange={(e) => setQ(e.target.value)} placeholder={t('links.search')} aria-label={t('links.searchLabel')} className="h-9 bg-paper-3" />
          {q.trim().length >= 2 && (
            <ul className="grid gap-0.5" aria-label={t('links.add')}>
              {hits.filter((h) => !linked.has(h.cardId)).map((h) => (
                <li key={h.cardId}>
                  <button type="button" className="flex w-full items-center gap-2 rounded-md px-2 py-1.5 text-left text-sm hover:bg-paper-3" onClick={() => add(h.cardId)}>
                    <span className="min-w-0 flex-1 truncate">{h.cardTitle}</span>
                    <span className="truncate text-xs text-muted-foreground">{h.projectName}</span>
                  </button>
                </li>
              ))}
              {!hits.some((h) => !linked.has(h.cardId)) && <li className="px-2 py-1.5 text-sm text-muted-foreground">{t('links.noResults')}</li>}
            </ul>
          )}
          {error && <p className="text-sm text-danger-2" role="alert">{error}</p>}
        </div>
      )}
    </section>
  )
}

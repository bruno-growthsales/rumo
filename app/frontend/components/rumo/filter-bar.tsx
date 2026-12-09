import { useMemo, useRef, useState } from 'react'
import { Search, X } from 'lucide-react'
import { Button } from '@/components/ui/button'
import { DECISIONS, SITUATIONS } from '@/lib/rumo'
import type { Key } from '@/lib/i18n'
import { cn } from '@/lib/utils'
import { passCard } from '@/lib/filtering'
import { useProject } from './context'

export type Filter = { t: 'sit' | 'nota' | 'area' | 'exec' | 'pessoa' | 'etapa'; v: string }

type Props = { filters: Filter[]; text: string; onChange: (filters: Filter[], text: string) => void }

export function FilterBar({ filters, text, onChange }: Props) {
  const ctx = useProject()
  const { t } = ctx.i18n
  const KIND = (k: Filter['t']) => t(`filter.kinds.${k}` as Key)
  const [open, setOpen] = useState(false)
  const input = useRef<HTMLInputElement>(null)

  const lists = useMemo(() => {
    // Juntando projetos, as áreas de todos aparecem, com o projeto ao lado para não confundir nomes iguais.
    const names = new Map((ctx.project.projects ?? []).map((p) => [p.id, p.name]))
    const areas = ctx.project.areas.map((a) => ({ v: String(a.id), label: ctx.all && a.projectId ? `${a.name} · ${names.get(a.projectId) ?? ''}` : a.name }))
    const lists: [Filter['t'], { v: string; label: string }[]][] = [
      ['sit', Object.keys(SITUATIONS).map((v) => ({ v, label: t(`filter.sit.${v}` as Key) }))],
      ['nota', DECISIONS.map((v) => ({ v, label: t(`decisions.${v}` as Key) }))],
      ['etapa', [0, 1, 2, 3, 4].map((i) => ({ v: String(i), label: ctx.stage(i) }))],
      ['area', areas],
      ['exec', areas],
      ['pessoa', ctx.project.members.map((m) => ({ v: String(m.id), label: m.name }))],
    ]
    return lists
  }, [ctx, t])
  // Quantos cards cada sugestão traz (como no design), contando os que não estão cancelados.
  const counts = useMemo(() => {
    const live = ctx.project.cards.filter((c) => c.stage !== 5)
    const l = { areaName: (id: number | null) => (id ? ctx.areas.get(id)?.name ?? '' : ''), memberName: (id: number) => ctx.members.get(id)?.name ?? '', modeOf: ctx.modeOf, today: ctx.today }
    const out = new Map<string, number>()
    lists.forEach(([k, items]) => items.forEach((i) => out.set(`${k}:${i.v}`, live.filter((c) => passCard(c, [{ t: k, v: i.v }], '', l)).length)))
    return out
  }, [ctx, lists])
  const w = text.trim().toLowerCase()
  const groups = lists.map(([k, items]) => [k, w ? items.filter((i) => i.label.toLowerCase().includes(w)) : items] as const).filter(([, items]) => items.length)

  const label = (f: Filter) => lists.flatMap(([k, items]) => (k === f.t ? items : [])).find((i) => i.v === f.v)?.label ?? f.v
  const toggle = (f: Filter) => {
    const on = filters.some((x) => x.t === f.t && x.v === f.v)
    onChange(on ? filters.filter((x) => x.t !== f.t || x.v !== f.v) : [...filters, f], '')
    input.current?.focus()
  }

  return (
    <div className="relative w-full max-w-[640px]" role="search">
      {open && <div className="fixed inset-0 z-10" onClick={() => setOpen(false)} aria-hidden="true" />}
      <div
        className={cn('relative z-20 flex min-h-10 flex-wrap items-center gap-1.5 rounded-lg border border-line-3 bg-paper-3 px-2.5 py-1', open && 'ring-3 ring-ring/10')}
        onClick={() => {
          setOpen(true)
          input.current?.focus()
        }}
      >
        <Search className="size-4 text-muted-foreground" aria-hidden="true" />
        {filters.map((f) => (
          <button
            key={f.t + f.v}
            type="button"
            onClick={(e) => {
              e.stopPropagation()
              toggle(f)
            }}
            className="inline-flex h-7 items-center gap-1 rounded-md bg-paper-4 px-2 text-xs"
            aria-label={t('filter.remove', { kind: KIND(f.t), value: label(f) })}
          >
            <span className="text-muted-foreground">{KIND(f.t)}:</span> {label(f)} <X className="size-3" aria-hidden="true" />
          </button>
        ))}
        <input
          ref={input}
          value={text}
          onChange={(e) => {
            onChange(filters, e.target.value)
            setOpen(true)
          }}
          onFocus={() => setOpen(true)}
          onKeyDown={(e) => {
            if (e.key === 'Escape') setOpen(false)
            // Enter escolhe a primeira sugestão que bate com o texto.
            if (e.key === 'Enter' && w && groups[0]) {
              e.preventDefault()
              toggle({ t: groups[0][0], v: groups[0][1][0].v })
            }
            if (e.key === 'Backspace' && !text && filters.length) onChange(filters.slice(0, -1), '')
          }}
          placeholder={filters.length ? '' : t('filter.placeholder')}
          aria-label={t('filter.label')}
          className="h-8 min-w-[120px] flex-1 bg-transparent text-sm outline-none placeholder:text-muted-foreground"
        />
        {(filters.length > 0 || text) && (
          <Button variant="ghost" size="sm" onClick={(e) => { e.stopPropagation(); onChange([], '') }}>
            {t('common.clear')}
          </Button>
        )}
      </div>
      {open && groups.length > 0 && (
        <div className="absolute inset-x-0 top-full z-20 mt-1 max-h-[60vh] overflow-y-auto rounded-lg border bg-paper-3 p-2 shadow-pop">
          {groups.map(([kind, items]) => (
            <div key={kind} role="group" aria-label={KIND(kind)} className="flex flex-wrap items-center gap-1.5 px-1 py-1.5">
              <span className="w-20 shrink-0 text-xs text-muted-foreground">{KIND(kind)}</span>
              {items.map((i) => {
                const on = filters.some((x) => x.t === kind && x.v === i.v)
                return (
                  <button
                    key={i.v}
                    type="button"
                    aria-pressed={on}
                    onClick={() => toggle({ t: kind, v: i.v })}
                    className={cn('h-8 rounded-md border px-2.5 text-xs', on ? 'border-ink bg-ink text-paper' : 'border-line-3 bg-paper hover:bg-paper-2')}
                  >
                    {i.label} <span className={cn('tabular-nums', on ? 'text-paper/70' : 'text-muted-foreground')}>{counts.get(`${kind}:${i.v}`) ?? 0}</span>
                  </button>
                )
              })}
            </div>
          ))}
        </div>
      )}
    </div>
  )
}

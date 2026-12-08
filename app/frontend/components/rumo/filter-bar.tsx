import { useMemo, useRef, useState } from 'react'
import { Search, X } from 'lucide-react'
import { Button } from '@/components/ui/button'
import { DECISIONS, SITUATIONS } from '@/lib/rumo'
import { cn } from '@/lib/utils'
import { useProject } from './context'

export type Filter = { t: 'sit' | 'nota' | 'area' | 'pessoa' | 'etapa'; v: string }
const KIND: Record<Filter['t'], string> = { sit: 'Situação', nota: 'Decisão', area: 'Área', pessoa: 'Pessoa', etapa: 'Etapa' }

type Props = { filters: Filter[]; text: string; onChange: (filters: Filter[], text: string) => void }

export function FilterBar({ filters, text, onChange }: Props) {
  const ctx = useProject()
  const [open, setOpen] = useState(false)
  const input = useRef<HTMLInputElement>(null)

  const groups = useMemo(() => {
    const lists: [Filter['t'], { v: string; label: string }[]][] = [
      ['sit', Object.entries(SITUATIONS).map(([v, [label]]) => ({ v, label }))],
      ['nota', DECISIONS.map((v) => ({ v, label: v }))],
      ['etapa', ctx.stageNames.slice(0, 5).map((label, i) => ({ v: String(i), label }))],
      ['area', ctx.project.areas.map((a) => ({ v: String(a.id), label: a.name }))],
      ['pessoa', ctx.project.members.map((m) => ({ v: String(m.id), label: m.name }))],
    ]
    const w = text.trim().toLowerCase()
    return lists.map(([t, items]) => [t, w ? items.filter((i) => i.label.toLowerCase().includes(w)) : items] as const).filter(([, items]) => items.length)
  }, [ctx, text])

  const label = (f: Filter) => groups.flatMap(([t, items]) => (t === f.t ? items : [])).find((i) => i.v === f.v)?.label ?? labelOf(ctx, f)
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
            aria-label={`Remover filtro ${KIND[f.t]}: ${label(f)}`}
          >
            <span className="text-muted-foreground">{KIND[f.t]}:</span> {label(f)} <X className="size-3" aria-hidden="true" />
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
            if (e.key === 'Backspace' && !text && filters.length) onChange(filters.slice(0, -1), '')
          }}
          placeholder={filters.length ? '' : 'Filtrar por texto, situação, área, pessoa…'}
          aria-label="Filtrar"
          className="h-8 min-w-[120px] flex-1 bg-transparent text-sm outline-none placeholder:text-muted-foreground"
        />
        {(filters.length > 0 || text) && (
          <Button variant="ghost" size="sm" onClick={(e) => { e.stopPropagation(); onChange([], '') }}>
            Limpar
          </Button>
        )}
      </div>
      {open && groups.length > 0 && (
        <div className="absolute inset-x-0 top-full z-20 mt-1 max-h-[60vh] overflow-y-auto rounded-lg border bg-paper-3 p-2 shadow-pop">
          {groups.map(([t, items]) => (
            <div key={t} role="group" aria-label={KIND[t]} className="flex flex-wrap items-center gap-1.5 px-1 py-1.5">
              <span className="w-20 shrink-0 text-xs text-muted-foreground">{KIND[t]}</span>
              {items.map((i) => {
                const on = filters.some((x) => x.t === t && x.v === i.v)
                return (
                  <button
                    key={i.v}
                    type="button"
                    aria-pressed={on}
                    onClick={() => toggle({ t, v: i.v })}
                    className={cn('h-8 rounded-md border px-2.5 text-xs', on ? 'border-ink bg-ink text-paper' : 'border-line-3 bg-paper hover:bg-paper-2')}
                  >
                    {i.label}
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

function labelOf(ctx: ReturnType<typeof useProject>, f: Filter) {
  if (f.t === 'area') return ctx.areas.get(Number(f.v))?.name ?? f.v
  if (f.t === 'pessoa') return ctx.members.get(Number(f.v))?.name ?? f.v
  if (f.t === 'etapa') return ctx.stageNames[Number(f.v)]
  if (f.t === 'sit') return SITUATIONS[f.v]?.[0] ?? f.v
  return f.v
}

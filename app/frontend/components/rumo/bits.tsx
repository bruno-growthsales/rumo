import type { ReactNode } from 'react'
import { CalendarDays } from 'lucide-react'
import type { Color } from '@/types'
import { COLORS, range } from '@/lib/rumo'
import { cn } from '@/lib/utils'
import { Popover, PopoverContent, PopoverTrigger } from '@/components/ui/popover'
import { Label } from '@/components/ui/label'

export function Pill({ color, children, className }: { color: Color; children: ReactNode; className?: string }) {
  return (
    <span className={cn('inline-flex h-6 items-center rounded-full px-2 text-xs font-medium whitespace-nowrap', className)} style={{ background: COLORS[color].bg, color: COLORS[color].fg }}>
      {children}
    </span>
  )
}

export function Bar({ value, total, late, className }: { value: number; total: number; late?: boolean; className?: string }) {
  const pct = total ? Math.round((value / total) * 100) : 0
  return (
    <span className={cn('relative inline-block h-1.5 w-16 overflow-hidden rounded-full bg-paper-4', className)} role="img" aria-label={`${value} de ${total} concluídos`}>
      <span className={cn('absolute inset-y-0 left-0 rounded-full', late ? 'bg-terra' : 'bg-ink')} style={{ width: `${pct}%` }} />
    </span>
  )
}

type DatesProps = {
  start?: string | null
  end?: string | null
  onChange?: (start: string | null, end: string | null) => void
  name?: string
  late?: boolean
  need?: boolean
  single?: boolean
}

// Período compacto ("3 a 9 dez") que abre dois campos de data.
export function DateRange({ start, end, onChange, name = 'Datas', late, need, single }: DatesProps) {
  const text = range(start, end) || 'Datas'
  const tone = late ? 'bg-terra-100 text-terra-2' : need && !end ? 'text-terra-2 border-dashed border-terra-2' : end ? 'text-ink' : 'text-muted-foreground'
  const chip = (
    <span className={cn('inline-flex h-7 items-center gap-1 rounded-md border border-transparent px-1.5 text-xs whitespace-nowrap', tone, onChange && 'hover:border-line-3')}>
      <CalendarDays className="size-3.5" aria-hidden="true" />
      {text}
    </span>
  )
  if (!onChange) return <span aria-label={`${name}: ${text}`}>{chip}</span>
  return (
    <Popover>
      <PopoverTrigger asChild>
        <button type="button" aria-label={`${name}: ${range(start, end) || 'definir'}`}>{chip}</button>
      </PopoverTrigger>
      <PopoverContent className="w-72" align="start">
        <div className="grid grid-cols-2 gap-3">
          {!single && (
            <div className="grid gap-1.5">
              <Label htmlFor="dr-start">Início</Label>
              <input id="dr-start" type="date" className="h-9 rounded-md border border-input bg-paper-3 px-2 text-sm" value={start ?? ''} onChange={(e) => onChange(e.target.value || null, end ?? null)} />
            </div>
          )}
          <div className={cn('grid gap-1.5', single && 'col-span-2')}>
            <Label htmlFor="dr-end">{single ? name : 'Prazo'}</Label>
            <input id="dr-end" type="date" className="h-9 rounded-md border border-input bg-paper-3 px-2 text-sm" min={start ?? undefined} value={end ?? ''} onChange={(e) => onChange(start ?? null, e.target.value || null)} />
          </div>
        </div>
      </PopoverContent>
    </Popover>
  )
}

export function Empty({ children }: { children: ReactNode }) {
  return <p className="rounded-lg border border-dashed border-line-3 p-6 text-center text-sm text-muted-foreground">{children}</p>
}

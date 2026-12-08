import { useState } from 'react'
import { Check, Plus } from 'lucide-react'
import type { Member } from '@/types'
import { COLORS } from '@/lib/rumo'
import { cn } from '@/lib/utils'
import { useI18n } from '@/lib/i18n'
import { Popover, PopoverContent, PopoverTrigger } from '@/components/ui/popover'

type FaceProps = { people: Member[]; need?: boolean; size?: 'sm' | 'md'; className?: string }

// Iniciais coloridas; mais de dois responsáveis vira "+N".
export function Faces({ people, need, size = 'sm', className }: FaceProps) {
  const dim = size === 'sm' ? 'size-6 text-[10px]' : 'size-8 text-xs'
  if (!people.length)
    return (
      <span
        className={cn(dim, 'inline-flex items-center justify-center rounded-full border border-dashed', need ? 'border-danger-2 text-danger-2' : 'border-muted-foreground text-muted-foreground', className)}
      >
        <Plus className="size-3" aria-hidden="true" />
      </span>
    )
  const shown = people.length > 2 ? people.slice(0, 1) : people
  return (
    <span className={cn('inline-flex items-center', className)}>
      {shown.map((p, i) => (
        <span
          key={p.id}
          className={cn(dim, 'inline-flex items-center justify-center rounded-full font-semibold', i && '-ml-1 ring-2 ring-paper-3')}
          style={{ background: COLORS[p.color].bg, color: COLORS[p.color].fg }}
        >
          {p.initials}
        </span>
      ))}
      {people.length > 2 && (
        <span className={cn(dim, '-ml-1 inline-flex items-center justify-center rounded-full bg-paper-4 font-semibold text-ink-3 ring-2 ring-paper-3')}>
          +{people.length - 1}
        </span>
      )}
    </span>
  )
}

type PickerProps = {
  members: Member[]
  value: number[]
  onChange?: (ids: number[]) => void
  multiple?: boolean
  need?: boolean
  disabled?: boolean
  label?: string
}

// Botão com as iniciais que abre a lista de pessoas do projeto.
export function PeoplePicker({ members, value, onChange, multiple = true, need, disabled, label }: PickerProps) {
  const { t } = useI18n()
  const [open, setOpen] = useState(false)
  label = label ?? t('people.owners')
  const chosen = members.filter((m) => value.includes(m.id))
  const text = chosen.length ? chosen.map((m) => m.name).join(', ') : t('people.nobody')
  if (disabled || !onChange) return <span title={text} aria-label={`${label}: ${text}`}><Faces people={chosen} need={need} /></span>
  const pick = (id: number | null) => {
    if (id === null) onChange([])
    else if (!multiple) onChange(value.includes(id) ? [] : [id])
    else onChange(value.includes(id) ? value.filter((x) => x !== id) : [...value, id])
    if (!multiple) setOpen(false)
  }
  return (
    <Popover open={open} onOpenChange={setOpen}>
      <PopoverTrigger asChild>
        <button type="button" className="rounded-full outline-offset-2" aria-label={`${label}: ${text}`} title={text}>
          <Faces people={chosen} need={need} />
        </button>
      </PopoverTrigger>
      <PopoverContent className="w-64 p-1" align="start">
        <p className="px-2 pt-1.5 pb-1 text-xs text-muted-foreground">{multiple ? t('people.pickMany') : t('people.pickOne')}</p>
        <ul role="listbox" aria-multiselectable={multiple}>
          {members.map((m) => {
            const on = value.includes(m.id)
            return (
              <li key={m.id}>
                <button
                  type="button"
                  role="option"
                  aria-selected={on}
                  onClick={() => pick(m.id)}
                  className={cn('flex min-h-11 w-full items-center gap-2 rounded-md px-2 text-left text-sm hover:bg-paper-2', on && 'bg-paper-2')}
                >
                  <Faces people={[m]} />
                  <span className="flex-1 truncate">{m.name}</span>
                  {on && <Check className="size-4" aria-hidden="true" />}
                </button>
              </li>
            )
          })}
          {value.length > 0 && (
            <li>
              <button type="button" onClick={() => pick(null)} className="flex min-h-11 w-full items-center gap-2 rounded-md px-2 text-left text-sm text-muted-foreground hover:bg-paper-2">
                {t('common.clear')}
              </button>
            </li>
          )}
        </ul>
      </PopoverContent>
    </Popover>
  )
}

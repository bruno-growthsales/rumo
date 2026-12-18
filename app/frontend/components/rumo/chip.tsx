import { useState, type ComponentProps, type ReactNode } from 'react'
import { Check, ChevronDown } from 'lucide-react'
import type { Card } from '@/types'
import { api } from '@/lib/actions'
import { cn } from '@/lib/utils'
import { Popover, PopoverContent, PopoverTrigger } from '@/components/ui/popover'
import { PeoplePicker } from './person'
import { areaName, useProject } from './context'

// Pílulas do topo do card (e das linhas de subtarefa): etapa, responsável, área, saúde,
// tempo e dependências. Mesma altura e borda; o tom diz o estado.
export type ChipTone = 'plain' | 'empty' | 'need' | 'ok' | 'warn' | 'danger' | 'brand'
export type ChipSize = 'sm' | 'md'

const TONES: Record<ChipTone, string> = {
  plain: 'border-line-3 bg-paper-3 text-ink',
  empty: 'border-dashed border-line-3 text-muted-foreground',
  need: 'border-dashed border-danger-2 text-danger-2',
  ok: 'border-transparent bg-ok-50 text-ok-fg',
  warn: 'border-transparent bg-warn-50 text-warn-fg',
  danger: 'border-transparent bg-danger-50 text-danger-2',
  brand: 'border-transparent bg-brand-50 text-brand-2',
}
const SIZES: Record<ChipSize, string> = { sm: 'h-6 gap-1 px-2 text-xs [&_svg]:size-3', md: 'h-8 gap-1.5 px-3 text-sm [&_svg]:size-3.5' }

export const chipClass = (tone: ChipTone = 'plain', size: ChipSize = 'md') =>
  cn('inline-flex max-w-full shrink-0 items-center rounded-full border whitespace-nowrap tabular-nums transition-colors [&_svg]:shrink-0', SIZES[size], TONES[tone])

// Pílula clicável: hover escurece um tom, foco com anel da marca.
const pressable = 'outline-none hover:brightness-[0.97] focus-visible:ring-[3px] focus-visible:ring-ring/50 disabled:pointer-events-none disabled:opacity-60 aria-expanded:brightness-[0.95]'

export function Chip({ tone, size, className, ...props }: ComponentProps<'button'> & { tone?: ChipTone; size?: ChipSize }) {
  return <button type="button" className={cn(chipClass(tone, size), pressable, className)} {...props} />
}

// Só leitura (sem permissão ou card cancelado): mesma forma, sem cara de botão.
export function ChipText({ tone, size, className, ...props }: ComponentProps<'span'> & { tone?: ChipTone; size?: ChipSize }) {
  return <span className={cn(chipClass(tone, size), className)} {...props} />
}

// Etapa: só mostra; mover fica no menu ⋯ e no rodapé.
export function StageChip({ card, size }: { card: Card; size?: ChipSize }) {
  const ctx = useProject()
  return (
    <ChipText size={size} className="border-transparent bg-ink font-medium text-paper-3">
      {ctx.stage(card.stage)}
    </ChipText>
  )
}

// Responsável pelo card: rosto e nome; abre a lista de pessoas do projeto.
export function OwnerChip({ card, need, size }: { card: Card; need?: boolean; size?: ChipSize }) {
  const ctx = useProject()
  const { t } = ctx.i18n
  const scope = ctx.scopeOf(card)
  const owner = card.ownerId ? ctx.members.get(card.ownerId) : null
  const label = t('card.fields.owner')
  return (
    <span data-field="owner_id" className="inline-flex">
      <PeoplePicker
        members={scope.members}
        value={card.ownerId ? [card.ownerId] : []}
        multiple={false}
        need={need}
        label={label}
        disabled={!card.canEdit || card.stage === 5}
        className={cn(chipClass(owner ? 'plain' : need ? 'need' : 'empty', size), pressable, 'pl-1')}
        onChange={(ids) => api.updateCard(card.id, { owner_id: ids[0] ?? null }, ctx.via)}
      >
        <span className={cn('max-w-40 truncate', !owner && 'pr-0.5')}>{owner?.name ?? t('chips.ownerNone')}</span>
      </PeoplePicker>
    </span>
  )
}

// Área do card e, nos problemas a partir do Planejamento, a área que executa.
export function AreaChip({ card, need, needExec, withExec, size }: { card: Card; need?: boolean; needExec?: boolean; withExec?: boolean; size?: ChipSize }) {
  const ctx = useProject()
  const { t } = ctx.i18n
  const [open, setOpen] = useState(false)
  const scope = ctx.scopeOf(card)
  const area = areaName(ctx, card.areaId)
  const exec = withExec ? areaName(ctx, card.execAreaId) : ''
  const text = [area || t('chips.areaNone'), exec && exec !== area ? exec : null].filter(Boolean).join(' → ')
  const tone: ChipTone = need || needExec ? 'need' : area ? 'plain' : 'empty'
  const label = `${t('chips.area')}: ${text}`
  if (!card.canEdit || card.stage === 5)
    return <ChipText size={size} tone={area ? 'plain' : 'empty'} aria-label={label}>{text}</ChipText>
  const pick = (field: 'area_id' | 'exec_area_id', id: number) => {
    api.updateCard(card.id, { [field]: id }, ctx.via)
    if (!withExec) setOpen(false)
  }
  const group = (field: 'area_id' | 'exec_area_id', title: string, value: number | null, missing?: boolean) => (
    <div className="grid gap-0.5" data-field={field}>
      <p className={cn('px-2 pt-1 pb-0.5 text-xs text-muted-foreground', missing && 'text-danger-2')}>{title}</p>
      <ul role="listbox" aria-label={title}>
        {scope.areas.map((a) => (
          <li key={a.id}>
            <button type="button" role="option" aria-selected={value === a.id} onClick={() => pick(field, a.id)} className={cn('flex min-h-9 w-full items-center gap-2 rounded-md px-2 text-left text-sm hover:bg-paper-2', value === a.id && 'bg-paper-2 font-medium')}>
              <span className="flex-1 truncate">{a.name}</span>
              {value === a.id && <Check className="size-4" aria-hidden="true" />}
            </button>
          </li>
        ))}
      </ul>
    </div>
  )
  return (
    <span data-field={needExec && !need ? 'exec_area_id' : 'area_id'} className="inline-flex">
      <Popover open={open} onOpenChange={setOpen}>
        <PopoverTrigger asChild>
          <Chip size={size} tone={tone} aria-label={label}>
            <span className="max-w-48 truncate">{text}</span>
            <ChevronDown className="opacity-60" aria-hidden="true" />
          </Chip>
        </PopoverTrigger>
        <PopoverContent align="start" className="w-64 gap-1 p-1">
          {group('area_id', t('chips.areaPick'), card.areaId, need)}
          {withExec && <div className="border-t pt-1">{group('exec_area_id', t('chips.execPick'), card.execAreaId, needExec)}</div>}
        </PopoverContent>
      </Popover>
    </span>
  )
}

// Título pequeno dentro dos popovers dos chips.
export function PopTitle({ children, aside }: { children: ReactNode; aside?: ReactNode }) {
  return (
    <div className="flex min-h-7 items-center justify-between gap-2 px-1">
      <p className="text-xs font-semibold text-ink">{children}</p>
      {aside}
    </div>
  )
}

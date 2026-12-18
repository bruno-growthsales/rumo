import { useEffect, useRef, useState } from 'react'
import { ChevronDown, ChevronRight, Plus, Star, X } from 'lucide-react'
import type { Card, Why } from '@/types'
import { api } from '@/lib/actions'
import { cn } from '@/lib/utils'
import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { useProject } from './context'

// 5 Porquês: a cadeia de "por quê?" até a causa raiz, antes das ideias. As ações saem do
// painel do card (X-Rumo-Via: card). Limite e histórico ficam no servidor (Why, Card#add_why!).
const VIA = 'card'
const LIMIT = 5

// Causa raiz que vale: a marcada ou, sem marca, o último por quê (Card#root_why).
export const rootWhyOf = (c: Card): Why | null => c.whys.find((w) => w.id === c.rootWhyId) ?? null

// Referência no editor de ideia: a ideia nasce para atacar esta causa.
export function RootCauseNote({ card }: { card: Card }) {
  const { t } = useProject().i18n
  const why = rootWhyOf(card)
  if (card.task || !why) return null
  return (
    <p className="flex min-w-0 items-start gap-2 rounded-md border border-line bg-paper px-3 py-2 text-sm" data-testid="root-cause-note">
      <Star className="mt-0.5 size-3.5 shrink-0 fill-current text-brand" aria-hidden="true" />
      <span className="min-w-0">
        <span className="font-medium text-ink-3">{t('why.reference')}:</span> <span className="break-words text-ink">{why.body}</span>
      </span>
    </p>
  )
}

// Seção "Causa raiz". Na Ideia fica aberta e editável; depois, recolhida e só leitura,
// com "Editar" para quem pode editar o card.
export function RootCause({ card, missing }: { card: Card; missing?: boolean }) {
  const ctx = useProject()
  const { t } = ctx.i18n
  const [open, setOpen] = useState(false)
  const [editing, setEditing] = useState(false)
  useEffect(() => {
    setOpen(false)
    setEditing(false)
  }, [card.id])
  const canEdit = card.canEdit && card.stage !== 5
  const root = rootWhyOf(card)

  if (card.stage === 0 || editing)
    return (
      <section className="grid gap-1" aria-labelledby={`why-title-${card.id}`} data-testid="root-cause" data-field="root_cause">
        <div className="flex min-h-8 items-center gap-2">
          <h3 id={`why-title-${card.id}`} className={cn('text-sm font-semibold', missing && 'text-danger-2')}>{t('why.title')}</h3>
          {editing && (
            <Button variant="ghost" size="sm" className="ml-auto text-muted-foreground" onClick={() => setEditing(false)}>
              {t('common.close')}
            </Button>
          )}
        </div>
        <p className="text-xs text-muted-foreground">{t('why.hint')}</p>
        <Chain card={card} root={root} editable={canEdit} />
      </section>
    )

  return (
    <section className="border-t pt-1" aria-label={t('why.title')} data-testid="root-cause" data-field="root_cause">
      <button type="button" className="flex min-h-10 w-full min-w-0 items-center gap-2 text-left text-sm font-semibold hover:text-ink" aria-expanded={open} onClick={() => setOpen(!open)}>
        {open ? <ChevronDown className="size-4 shrink-0 text-muted-foreground" aria-hidden="true" /> : <ChevronRight className="size-4 shrink-0 text-muted-foreground" aria-hidden="true" />}
        <span className="shrink-0">{t('why.title')}</span>
        {root && <span className="min-w-0 truncate font-normal text-muted-foreground">{root.body}</span>}
      </button>
      {open && (
        <div className="grid gap-2 pt-1 pb-4 pl-6">
          <Chain card={card} root={root} editable={false} />
          {canEdit && (
            <Button variant="ghost" size="sm" className="justify-self-start text-muted-foreground" onClick={() => setEditing(true)}>
              {t('why.edit')}
            </Button>
          )}
        </div>
      )}
    </section>
  )
}

// A cadeia: números ligados por uma linha, a causa raiz em destaque. Enter salva e
// passa para o próximo; no campo novo, Enter cria o próximo por quê.
function Chain({ card, root, editable }: { card: Card; root: Why | null; editable: boolean }) {
  const { t } = useProject().i18n
  const box = useRef<HTMLDivElement>(null)
  const [text, setText] = useState('')
  useEffect(() => setText(''), [card.id])
  const whys = card.whys
  const canAdd = editable && whys.length < LIMIT
  // Foco no campo seguinte (o próximo por quê ou o campo novo).
  const focusAfter = (i: number) => box.current?.querySelectorAll<HTMLInputElement>('input[data-why]')[i + 1]?.focus()
  const add = () => {
    const v = text.trim()
    if (v) api.addWhy(card.id, v, VIA, () => setText(''))
  }
  if (!whys.length && !canAdd) return <p className="text-sm text-muted-foreground">{t('why.empty')}</p>
  return (
    <div ref={box} className="relative grid gap-1">
      {/* Linha que encadeia os números. */}
      {whys.length + (canAdd ? 1 : 0) > 1 && <span className="absolute top-5 bottom-5 left-[15px] w-px bg-line-3" aria-hidden="true" />}
      <ol className="grid gap-1" aria-label={t('why.title')}>
        {whys.map((w, i) => (
          <WhyRow key={w.id} w={w} isRoot={root?.id === w.id} editable={editable} onNext={() => focusAfter(i)} />
        ))}
      </ol>
      {canAdd && (
        <div className="relative flex min-h-10 items-center gap-2 pl-1" data-escape-local>
          <span className="z-[1] flex size-6 shrink-0 items-center justify-center rounded-full border border-dashed border-line-3 bg-paper text-muted-2" aria-hidden="true">
            <Plus className="size-3.5" />
          </span>
          <Input
            data-why
            value={text}
            className="h-9 bg-paper-3 text-sm"
            placeholder={t('why.addHint')}
            aria-label={t('why.addLabel')}
            onChange={(e) => setText(e.target.value)}
            onKeyDown={(e) => {
              if (e.key === 'Enter') {
                e.preventDefault()
                add()
              } else if (e.key === 'Escape' && text) {
                e.stopPropagation()
                setText('')
              }
            }}
          />
        </div>
      )}
      {editable && whys.length >= LIMIT && <p className="pl-10 text-xs text-muted-foreground">{t('why.limit')}</p>}
      {editable && whys.length > 1 && !whys.some((w) => w.root) && <p className="pl-10 text-xs text-muted-foreground">{t('why.lastCounts')}</p>}
    </div>
  )
}

function WhyRow({ w, isRoot, editable, onNext }: { w: Why; isRoot: boolean; editable: boolean; onNext: () => void }) {
  const { t } = useProject().i18n
  const [v, setV] = useState(w.body)
  useEffect(() => setV(w.body), [w.body])
  const commit = () => {
    const next = v.trim()
    if (!next) setV(w.body)
    else if (next !== w.body) api.updateWhy(w.id, next, VIA)
  }
  return (
    <li className={cn('relative flex min-h-10 items-center gap-2 rounded-md pr-1 pl-1', isRoot && 'bg-brand-50')} data-testid="why" data-root={isRoot || undefined}>
      <span className={cn('z-[1] flex size-6 shrink-0 items-center justify-center rounded-full border text-xs font-semibold tabular-nums', isRoot ? 'border-brand bg-brand text-paper' : 'border-line-3 bg-paper text-ink-3')} aria-hidden="true">
        {w.number}
      </span>
      {editable ? (
        <Input
          data-why
          data-escape-local
          value={v}
          className="h-9 flex-1 bg-paper-3 text-sm"
          placeholder={t('why.ask')}
          aria-label={t('why.nth', { n: w.number })}
          onChange={(e) => setV(e.target.value)}
          onBlur={commit}
          onKeyDown={(e) => {
            if (e.key === 'Enter') {
              e.preventDefault()
              commit()
              onNext()
            } else if (e.key === 'Escape') {
              e.stopPropagation()
              setV(w.body)
              e.currentTarget.blur()
            }
          }}
        />
      ) : (
        <span className="min-w-0 flex-1 py-1.5 text-sm break-words">{w.body}</span>
      )}
      {isRoot && <span className="shrink-0 text-xs font-medium text-brand-2">{t('why.marked')}</span>}
      {editable && (
        <>
          <Button
            variant="ghost"
            size="icon-xs"
            aria-pressed={w.root}
            className={cn(w.root ? 'text-brand hover:text-brand' : 'text-muted-2 hover:text-ink')}
            aria-label={w.root ? t('why.unmark', { text: w.body }) : t('why.mark', { text: w.body })}
            onClick={() => api.markRootWhy(w.id, !w.root, VIA)}
          >
            <Star className={cn(w.root && 'fill-current')} />
          </Button>
          <Button variant="ghost" size="icon-xs" className="text-muted-2 hover:text-ink" aria-label={t('why.remove', { text: w.body })} onClick={() => api.removeWhy(w.id, VIA)}>
            <X />
          </Button>
        </>
      )}
      {!editable && w.root && <Star className="size-3.5 shrink-0 fill-current text-brand" aria-hidden="true" />}
    </li>
  )
}

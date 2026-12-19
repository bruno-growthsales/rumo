import { useState } from 'react'
import { ArrowDown, ArrowUp, SlidersHorizontal } from 'lucide-react'
import type { Board, Color, Prioritization } from '@/types'
import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { Label } from '@/components/ui/label'
import { Checkbox } from '@/components/ui/checkbox'
import { Dialog, DialogContent, DialogDescription, DialogHeader, DialogTitle, DialogTrigger } from '@/components/ui/dialog'
import { send } from '@/lib/actions'
import { COLORS, columnName, stageName } from '@/lib/rumo'
import { useI18n } from '@/lib/i18n'
import { cn } from '@/lib/utils'

type Col = { id: string; on: boolean; name: string }
type Props = { projectId: number; board: Board; stageColors: Color[]; allColumns: string[]; ice?: Prioritization; via?: string; onSaved?: () => void }

const ICE_KEYS = ['impact', 'confidence', 'ease', 'reach', 'effort', 'urgency', 'risk_reduction'] as const
// Critérios que cada método usa (os nomes dos outros ficam guardados).
const METHOD_KEYS: Record<Exclude<Prioritization, 'none'>, (typeof ICE_KEYS)[number][]> = { ice: ['impact', 'confidence', 'ease'], rice: ['reach', 'impact', 'confidence', 'effort'], matrix: ['impact', 'ease'], wsjf: ['impact', 'urgency', 'risk_reduction', 'effort'], moscow: [] }

// Visíveis primeiro, na ordem escolhida; as ocultas depois, na ordem padrão.
const initialCols = (board: Board, all: string[]): Col[] =>
  [...board.listColumns, ...all.filter((c) => !board.listColumns.includes(c))].map((id) => ({ id, on: board.listColumns.includes(id), name: board.columnNames[id] ?? '' }))

// Etapas (nome e cor), colunas da lista (mostrar, nome, ordem) e nomes dos critérios da priorização.
// Grava em Project#board.
export function BoardEditor({ projectId, board, stageColors, allColumns, ice, via, onSaved }: Props) {
  const i18n = useI18n()
  const { t } = i18n
  const [stages, setStages] = useState(board.stages.map((s) => ({ name: s.name ?? '', color: s.color })))
  const [cols, setCols] = useState<Col[]>(() => initialCols(board, allColumns))
  const [iceNames, setIceNames] = useState<Record<string, string>>(() => Object.fromEntries(ICE_KEYS.map((k) => [k, board.iceNames?.[k] ?? ''])))
  const putCol = (i: number, d: Partial<Col>) => setCols(cols.map((c, j) => (j === i ? { ...c, ...d } : c)))
  const moveCol = (i: number, n: number) => {
    const l = cols.slice()
    l.splice(i + n, 0, l.splice(i, 1)[0])
    setCols(l)
  }
  const save = () =>
    send('patch', `/projects/${projectId}`, { board: { stages, list_columns: cols.filter((c) => c.on).map((c) => c.id), column_names: Object.fromEntries(cols.map((c) => [c.id, c.name])), ice_names: iceNames } }, { via, onSuccess: onSaved })
  const reset = () =>
    send('patch', `/projects/${projectId}`, { board: { stages: stages.map(() => ({ name: '', color: '' })), list_columns: [], column_names: Object.fromEntries(allColumns.map((c) => [c, ''])), ice_names: Object.fromEntries(ICE_KEYS.map((k) => [k, ''])) } }, { via, onSuccess: onSaved })
  const defaultName = (id: string) => columnName(i18n, null, id)

  return (
    <div className="grid gap-6">
      <section className="rounded-xl border bg-paper-3 p-5">
        <h2 className="font-semibold">{t('settings.board.stages')}</h2>
        <p className="mb-4 text-sm text-muted-foreground">{t('settings.board.stagesHint')}</p>
        <div className="grid gap-3">
          {stages.map((s, i) => (
            <div key={i} className="flex flex-wrap items-center gap-3">
              <span className="size-3 rounded-full" style={{ background: COLORS[s.color].dot }} aria-hidden="true" />
              <Input className="max-w-[260px]" maxLength={40} value={s.name} placeholder={stageName(i18n, null, i)} aria-label={t('settings.board.stageName', { n: i + 1 })} onChange={(e) => setStages(stages.map((x, j) => (j === i ? { ...x, name: e.target.value } : x)))} />
              <div role="radiogroup" aria-label={t('settings.board.stageColor', { n: i + 1 })} className="flex gap-1.5">
                {stageColors.map((c) => (
                  <button key={c} type="button" role="radio" aria-checked={s.color === c} aria-label={t(`colors.${c}`)} onClick={() => setStages(stages.map((x, j) => (j === i ? { ...x, color: c } : x)))} className={cn('size-8 rounded-full ring-offset-2 ring-offset-paper-3', s.color === c && 'ring-2 ring-ink')} style={{ background: COLORS[c].bg, border: `2px solid ${COLORS[c].dot}` }} />
                ))}
              </div>
            </div>
          ))}
        </div>
      </section>
      <section className="rounded-xl border bg-paper-3 p-5">
        <h2 className="font-semibold">{t('settings.board.columns')}</h2>
        <p className="mb-4 text-sm text-muted-foreground">{t('settings.board.columnsHint')}</p>
        <ul className="grid gap-2">
          {cols.map((c, i) => (
            <li key={c.id} className="flex items-center gap-2">
              <Checkbox checked={c.on} aria-label={t('settings.board.showColumn', { name: c.name || defaultName(c.id) })} onCheckedChange={(v) => putCol(i, { on: !!v })} />
              <Input className={cn('max-w-[260px]', !c.on && 'text-muted-foreground')} maxLength={40} value={c.name} placeholder={defaultName(c.id)} aria-label={t('settings.board.columnName', { name: defaultName(c.id) })} onChange={(e) => putCol(i, { name: e.target.value })} />
              <Button type="button" variant="ghost" size="icon" disabled={i === 0} aria-label={t('settings.board.columnUp', { name: c.name || defaultName(c.id) })} onClick={() => moveCol(i, -1)}>
                <ArrowUp className="size-4" />
              </Button>
              <Button type="button" variant="ghost" size="icon" disabled={i === cols.length - 1} aria-label={t('settings.board.columnDown', { name: c.name || defaultName(c.id) })} onClick={() => moveCol(i, 1)}>
                <ArrowDown className="size-4" />
              </Button>
            </li>
          ))}
        </ul>
      </section>
      {/* O MoSCoW não tem critérios para renomear. */}
      {ice && ice !== 'none' && METHOD_KEYS[ice].length > 0 && (
        <section className="rounded-xl border bg-paper-3 p-5">
          <h2 className="font-semibold">{t('settings.board.ice')}</h2>
          <p className="mb-4 text-sm text-muted-foreground">{t('settings.board.iceHint')}</p>
          <div className="grid gap-3 sm:grid-cols-3">
            {METHOD_KEYS[ice].map((k) => {
              // No WSJF o impacto é o valor para o negócio e o esforço, o tamanho do trabalho.
              const standard = i18n.list(`criteria.${ice === 'wsjf' && k === 'impact' ? 'value' : ice === 'wsjf' && k === 'effort' ? 'jobSize' : k}`)[0]
              return (
                <div key={k} className="grid gap-1.5">
                  <Label htmlFor={`ice-name-${k}`}>{standard}</Label>
                  <Input id={`ice-name-${k}`} maxLength={40} value={iceNames[k]} placeholder={standard} onChange={(e) => setIceNames({ ...iceNames, [k]: e.target.value })} />
                </div>
              )
            })}
          </div>
        </section>
      )}
      <div className="flex gap-2">
        <Button onClick={save}>{t('settings.board.save')}</Button>
        <Button variant="ghost" onClick={reset}>
          {t('settings.board.reset')}
        </Button>
      </div>
    </div>
  )
}

// Botão ao lado de Kanban/Lista: abre o mesmo editor das Configurações › Quadro.
export function BoardEditorDialog(props: Omit<Props, 'onSaved'>) {
  const { t } = useI18n()
  const [open, setOpen] = useState(false)
  return (
    <Dialog open={open} onOpenChange={setOpen}>
      <DialogTrigger asChild>
        <Button type="button" variant="outline" size="icon" aria-label={t('settings.board.dialog')} title={t('settings.board.dialog')}>
          <SlidersHorizontal className="size-4" />
        </Button>
      </DialogTrigger>
      <DialogContent className="max-h-[85vh] overflow-y-auto sm:max-w-[640px]">
        <DialogHeader>
          <DialogTitle>{t('settings.board.dialog')}</DialogTitle>
          <DialogDescription>{t('settings.board.dialogHint')}</DialogDescription>
        </DialogHeader>
        {/* Monta de novo a cada abertura: começa do que está salvo. */}
        {open && <BoardEditor {...props} onSaved={() => setOpen(false)} />}
      </DialogContent>
    </Dialog>
  )
}

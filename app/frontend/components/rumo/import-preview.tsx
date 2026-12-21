import { useState } from 'react'
import { toast } from 'sonner'
import { router } from '@inertiajs/react'
import { Eye, Sparkles, Upload } from 'lucide-react'
import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { Dialog, DialogContent, DialogDescription, DialogFooter, DialogHeader, DialogTitle } from '@/components/ui/dialog'
import { useI18n, type Key } from '@/lib/i18n'

type Field = 'problem' | 'area' | 'desired' | 'idea' | 'impact' | 'confidence' | 'ease' | 'evidence' | 'reach' | 'effort' | 'urgency' | 'risk_reduction' | 'moscow'
type Preview = {
  headers: string[]
  sample: string[][]
  rows: number
  mapping: Partial<Record<Field, string>>
  fields: Field[]
  required: Field[]
  source: 'auto' | 'ai'
  aiError: 'over_budget' | 'failed' | null
  aiAvailable: boolean
}

function csrf() {
  return document.querySelector<HTMLMetaElement>('meta[name="csrf-token"]')?.content ?? ''
}

// Importação em dois passos: a prévia (JSON, nada gravado) mostra o mapeamento coluna → campo,
// proposto pelo nome ou pela IA; a pessoa ajusta e só então confirma a importação.
export function ImportPreview({ projectId }: { projectId: number }) {
  const { t } = useI18n()
  const [file, setFile] = useState<File | null>(null)
  const [preview, setPreview] = useState<Preview | null>(null)
  // Campo de cada coluna (cabeçalho → campo); vazio = ignorar.
  const [columns, setColumns] = useState<Record<string, Field | ''>>({})
  const [loading, setLoading] = useState(false)
  const [sending, setSending] = useState(false)

  async function load(e: React.FormEvent) {
    e.preventDefault()
    if (!file) return
    setLoading(true)
    const body = new FormData()
    body.append('file', file)
    try {
      const res = await fetch(`/projects/${projectId}/import/preview`, { method: 'POST', body, headers: { Accept: 'application/json', 'X-CSRF-Token': csrf(), 'X-Rumo-Via': 'import' } })
      const data = await res.json()
      if (!res.ok) return void toast.error(data.error)
      const p = data as Preview
      const byHeader: Record<string, Field | ''> = Object.fromEntries(p.headers.map((h) => [h, '']))
      for (const [field, header] of Object.entries(p.mapping)) if (header && byHeader[header] === '') byHeader[header] = field as Field
      setColumns(byHeader)
      setPreview(p)
    } finally {
      setLoading(false)
    }
  }

  // Cada campo vale para uma coluna só: escolher de novo tira da coluna anterior.
  function choose(header: string, field: Field | '') {
    setColumns((prev) => Object.fromEntries(Object.entries(prev).map(([h, f]) => [h, h === header ? field : field && f === field ? '' : f])))
  }

  const chosen = new Set(Object.values(columns).filter(Boolean))
  const ready = !!preview && preview.required.every((f) => chosen.has(f))

  function confirm() {
    if (!file || !preview) return
    const mapping = Object.fromEntries(Object.entries(columns).filter(([, f]) => f).map(([h, f]) => [f, h]))
    setSending(true)
    router.post(`/projects/${projectId}/import`, { file, mapping } as never, {
      forceFormData: true,
      headers: { 'X-Rumo-Via': 'import' },
      onSuccess: () => setPreview(null),
      onFinish: () => setSending(false),
    })
  }

  const status = !preview ? null : preview.aiError ? t(preview.aiError === 'over_budget' ? 'importPreview.aiOverBudget' : 'importPreview.aiFailed') : preview.source === 'ai' ? t('importPreview.byAi') : Object.values(columns).some((f) => !f) ? t('importPreview.manual') : t('importPreview.byName')

  return (
    <>
      <form onSubmit={load} className="flex flex-wrap items-center gap-2">
        <Input type="file" name="file" accept=".csv,text/csv" required onChange={(e) => setFile(e.target.files?.[0] ?? null)} className="max-w-[320px] bg-paper" aria-label={t('settings.project.import')} />
        <Button type="submit" disabled={loading || !file}>
          <Eye /> {t('importPreview.preview')}
        </Button>
      </form>

      <Dialog open={!!preview} onOpenChange={(o) => !o && setPreview(null)}>
        <DialogContent className="max-h-[90vh] overflow-y-auto sm:max-w-3xl">
          <DialogHeader>
            <DialogTitle>{t('importPreview.title')}</DialogTitle>
            <DialogDescription>{t('importPreview.description')}</DialogDescription>
          </DialogHeader>
          {preview && (
            <div className="grid gap-4">
              <p className="flex items-center gap-1.5 text-sm text-ink-3" role="status">
                {preview.source === 'ai' && <Sparkles className="size-4 text-brand" aria-hidden />}
                {status} <span className="text-muted-foreground">· {t('importPreview.rows', { count: preview.rows })}</span>
              </p>
              <table className="w-full text-sm">
                <thead>
                  <tr className="text-left text-xs text-muted-foreground">
                    <th className="py-1 pr-3 font-medium">{t('importPreview.column')}</th>
                    <th className="py-1 pr-3 font-medium">{t('importPreview.field')}</th>
                    <th className="py-1 font-medium">{t('importPreview.sample')}</th>
                  </tr>
                </thead>
                <tbody>
                  {preview.headers.map((h, i) => (
                    <tr key={h} className="border-t align-top">
                      <td className="py-2 pr-3 font-medium text-ink">{h}</td>
                      <td className="py-2 pr-3">
                        <select aria-label={h} value={columns[h] ?? ''} onChange={(e) => choose(h, e.target.value as Field | '')} className="h-8 w-full min-w-[160px] rounded-md border border-input bg-paper px-2 text-sm text-ink">
                          <option value="">{t('importPreview.ignore')}</option>
                          {preview.fields.map((f) => (
                            <option key={f} value={f}>
                              {t(`importPreview.fields.${f}` as Key)}
                            </option>
                          ))}
                        </select>
                      </td>
                      <td className="py-2 text-xs text-muted-foreground">{preview.sample.map((r) => r[i]).filter(Boolean).slice(0, 3).join(' · ')}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
              {!ready && <p className="text-sm text-danger-2">{t('importPreview.required')}</p>}
            </div>
          )}
          <DialogFooter>
            <Button variant="outline" onClick={() => setPreview(null)}>
              {t('common.cancel')}
            </Button>
            <Button onClick={confirm} disabled={!ready || sending}>
              <Upload /> {t('importPreview.confirm', { count: preview?.rows ?? 0 })}
            </Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>
    </>
  )
}

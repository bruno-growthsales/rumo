import type { LogEntry } from '@/types'
import type { I18n, Key } from '@/lib/i18n'
import { hm } from '@/lib/duration'

// Monta o texto de um registro do histórico no idioma de quem lê.
// Registros guardam chaves (what) e valores neutros (datas ISO, número da etapa).
export function logText(i18n: I18n, e: LogEntry, stage: (n: number) => string) {
  const { t, dates } = i18n
  const label = t(`log.${e.what}` as Key)
  const value = (v: string | null) => {
    if (v === null || v === '') return ''
    if (e.what === 'stage' || e.what === 'created') return stage(Number(v))
    if (e.what === 'field.ice_enabled') return t(v === 'true' ? 'card.ice.on' : 'card.ice.off')
    // Método de priorização guardado como chave (none, ice, rice, matrix, wsjf, moscow).
    if (e.what === 'project.prioritization') return t(`prioritization.methods.${v}` as Key)
    if (e.what === 'project.ai_enabled') return t(v === 'true' ? 'ai.on' : 'ai.off')
    // Categoria do MoSCoW guardada como chave (must, should, could, wont).
    if (e.what === 'solution.moscow') return t(`moscow.${v}` as Key)
    // Notas como valores neutros ("8·8·8", "500·8·7·2", "8·6", "8·6·3·2"): ficam como estão.
    if (e.what.startsWith('solution.') && ['ice', 'rice', 'matrix', 'wsjf'].includes(e.what.slice(9))) return v
    if (e.what === 'field.hit') return t(`hits.${v}` as Key)
    // Título do pai e do filho ficam como digitados (sem virar data).
    if (e.what === 'field.parent_id' || e.what === 'child.created') return v
    if (e.what === 'solution.usage') return t(`log.usage.${v}` as Key)
    // Estimativa guardada em horas decimais ("1.33"); mostra em h:min.
    if (e.what === 'field.estimate_hours') return hm(Number(v) * 60)
    // Nome da métrica como está nas Metas.
    if (e.what.startsWith('metric.')) return v
    return dates(v)
  }
  // Atualização de status: a chave da saúde no "what" e a nota como digitada.
  if (e.what.startsWith('status.')) return { label: t('team.log', { health: t(`team.healths.${e.what.slice(7)}` as Key) }), from: '', to: e.to ?? '' }
  // Etapa pulada: o que ficou para trás (chaves de requisito) e a justificativa, como digitada.
  if (e.what === 'stage.skip') {
    const keys = (e.from ?? '').split(',').filter(Boolean)
    return { label: t('log.skip'), from: keys.map((k) => t(`req.${k}` as Key)).join(', '), to: e.to ?? t('log.noReason') }
  }
  // 5 Porquês: número do por quê e textos como digitados (sem virar data).
  if (e.what === 'why.added' || e.what === 'why.removed') return { label: t(e.what === 'why.added' ? 'why.log.added' : 'why.log.removed', { n: e.from ?? '' }), from: '', to: e.to ?? '' }
  if (e.what === 'why.changed') return { label: t('why.log.changed'), from: e.from ?? '', to: e.to || t('log.empty') }
  if (e.what === 'field.root_cause') return { label: t('why.log.root'), from: e.from ?? '', to: e.to || t('log.empty') }
  // Passo/solução que virou subtarefa: o "de" guarda só o id antigo (não aparece); o título vai como digitado.
  if (['step.converted', 'step.folded', 'solution.converted', 'step.assignees', 'idea.used', 'idea.returned'].includes(e.what)) return { label, from: '', to: e.to ?? '' }
  // Ligação: código neutro (blocks:fs:2, relates, duplicated_by...) e o título do outro card.
  if (e.what === 'link.created' || e.what === 'link.removed') return { label, from: linkCode(i18n, e.from ?? ''), to: e.to ?? '' }
  // ICE do card vazio: volta a seguir o projeto.
  if (e.what === 'field.ice_enabled' && !e.to) return { label, from: value(e.from), to: t('log.iceFollow') }
  const from = value(e.from)
  const to = value(e.to) || (e.from ? t('log.empty') : '')
  return { label: label.startsWith('log.') ? e.what : label, from, to }
}

// "blocked_by:ss:2" vira "Bloqueado por · Início → início · +2 d".
export function linkCode({ t }: I18n, code: string) {
  const [dir, type, lag] = code.split(':')
  const parts = [t(`links.kinds.${dir}` as Key)]
  if (type) parts.push(t(`links.types.${type}` as Key))
  if (lag && Number(lag) !== 0) parts.push(t('links.lagShort', { lag: Number(lag) > 0 ? `+${lag}` : lag }))
  return parts.join(' · ')
}

export const viaText =({ t }: I18n, via: string | null) => (via ? t(`log.via.${via}` as Key).replace(/^log\.via\./, '') : t('log.system'))

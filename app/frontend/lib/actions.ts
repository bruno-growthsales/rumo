import { router } from '@inertiajs/react'

type Method = 'post' | 'patch' | 'delete'
type Opts = { via?: string; onSuccess?: () => void; onFinish?: () => void; onError?: (errors: Record<string, string>) => void; only?: string[] }

// Toda mudança volta para a mesma tela, sem perder rolagem e estado.
// O cabeçalho X-Rumo-Via diz ao histórico onde a mudança aconteceu.
export function send(method: Method, url: string, data: Record<string, unknown> = {}, opts: Opts = {}) {
  router.visit(url, {
    method,
    data: data as never,
    preserveScroll: true,
    preserveState: true,
    headers: opts.via ? { 'X-Rumo-Via': opts.via } : {},
    onSuccess: () => opts.onSuccess?.(),
    onFinish: () => opts.onFinish?.(),
    onError: (errors) => opts.onError?.(Object.fromEntries(Object.entries(errors).map(([k, v]) => [k, Array.isArray(v) ? v[0] : v]))),
  })
}

export const api = {
  createCard: (projectId: number, data: Record<string, unknown>, via = 'new_problem') => send('post', `/projects/${projectId}/cards`, data, { via }),
  updateCard: (id: number, data: Record<string, unknown>, via?: string) => send('patch', `/cards/${id}`, data, { via }),
  // reason: justificativa para pular o que a etapa pede (modo aviso).
  move: (id: number, stage: number, via?: string, reason?: string, onSuccess?: () => void) => send('post', `/cards/${id}/move`, reason ? { stage, reason } : { stage }, { via, onSuccess }),
  // children: cancela junto os cards filhos abertos.
  cancel: (id: number, reason: string, via?: string, onSuccess?: () => void, children = false) => send('post', `/cards/${id}/cancel`, children ? { reason, children: 1 } : { reason }, { via, onSuccess }),
  // Card filho criado na hora, sem sair do pai.
  createChild: (projectId: number, parentId: number, title: string, via?: string, onSuccess?: () => void) =>
    send('post', `/projects/${projectId}/cards`, { title, parent_id: parentId }, { via, onSuccess }),
  // undo: volta para a etapa de antes do cancelamento (senão, Ideia).
  reopen: (id: number, via?: string, undo = false) => send('post', `/cards/${id}/reopen`, undo ? { undo: true } : {}, { via }),
  createSolution: (cardId: number, solution: Record<string, unknown>, via?: string, onSuccess?: () => void) =>
    send('post', `/cards/${cardId}/solutions`, { solution }, { via, onSuccess }),
  updateSolution: (id: number, solution: Record<string, unknown>, via?: string, onSuccess?: () => void) =>
    send('patch', `/solutions/${id}`, { solution }, { via, onSuccess }),
  toggle: (id: number, field: 'in_use' | 'done' | 'blocked', via?: string) => send('post', `/solutions/${id}/toggle`, { field }, { via }),
  toggleStep: (id: number, stepId: number, via?: string) => send('post', `/solutions/${id}/toggle_step`, { step_id: stepId }, { via }),
  // Passos do checklist do card (e ações em passos de solução: marcar e virar subtarefa).
  createStep: (cardId: number, step: Record<string, unknown>, via?: string, onSuccess?: () => void) => send('post', `/cards/${cardId}/steps`, { step }, { via, onSuccess }),
  updateStep: (id: number, step: Record<string, unknown>, via?: string, onSuccess?: () => void) => send('patch', `/steps/${id}`, { step }, { via, onSuccess }),
  toggleCardStep: (id: number, via?: string) => send('post', `/steps/${id}/toggle`, {}, { via }),
  removeStep: (id: number, via?: string) => send('delete', `/steps/${id}`, {}, { via }),
  stepToSubtask: (id: number, via?: string) => send('post', `/steps/${id}/to_subtask`, {}, { via }),
  reorderSteps: (cardId: number, ids: number[], via?: string) => send('post', `/cards/${cardId}/steps/reorder`, { ids }, { via }),
  removeSolution: (id: number, via?: string) => send('delete', `/solutions/${id}`, {}, { via }),
  restoreSolution: (id: number, via?: string) => send('post', `/solutions/${id}/restore`, {}, { via }),
  markRead: (keys: string[], onFinish?: () => void) => send('post', '/notification_reads', { keys }, { onFinish }),
  reorderCards: (projectId: number, ids: number[], via?: string) => send('post', `/projects/${projectId}/cards/reorder`, { ids }, { via }),
  reorderSolutions: (cardId: number, ids: number[], via?: string) => send('post', `/cards/${cardId}/solutions/reorder`, { ids }, { via }),
  comment: (cardId: number, body: string, onSuccess?: () => void) => send('post', `/cards/${cardId}/comments`, { body }, { onSuccess }),
  deleteComment: (id: number) => send('delete', `/comments/${id}`),
  postStatus: (cardId: number, health: string, note: string, via?: string, onSuccess?: () => void) => send('post', `/cards/${cardId}/status_updates`, { health, note }, { via, onSuccess }),
  // kind: blocks (este bloqueia o outro), blocked_by, relates ou duplicates.
  link: (cardId: number, data: { other_id: number; kind: string; dependency?: string; lag_days?: number }, via?: string, onSuccess?: () => void, onError?: (errors: Record<string, string>) => void) =>
    send('post', `/cards/${cardId}/links`, data, { via, onSuccess, onError }),
  unlink: (id: number, via?: string) => send('delete', `/card_links/${id}`, {}, { via }),
  // Gantt: início e prazo (a regra do set_dates); push empurra as sucessoras em conflito.
  dates: (id: number, dates: { starts_on?: string; due_date?: string }, push = false, via = 'gantt') => send('patch', `/cards/${id}/dates`, push ? { ...dates, push: 1 } : dates, { via }),
}

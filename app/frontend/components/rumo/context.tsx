import { createContext, useContext } from 'react'
import type { Area, Card, Member, Permission, Prio, Project, ProjectScope, Solution } from '@/types'
import type { I18n } from '@/lib/i18n'
import { stageName } from '@/lib/rumo'

// Projeto do card com as pessoas e áreas dele (para responsáveis e área do card).
export type Scope = ProjectScope & { members: Member[]; areas: Area[] }

export type Ctx = {
  project: Project
  permission: Permission
  // Visão "Todos os projetos": cards de vários projetos na mesma tela.
  all: boolean
  // Início das URLs das telas: /projects/todos ou /projects/:id.
  base: string
  today: string
  meId: number
  members: Map<number, Member>
  areas: Map<number, Area>
  via: string
  i18n: I18n
  stage: (n: number) => string
  // Priorização, permissões, pessoas e áreas vêm sempre do projeto do card.
  scopeOf: (card: Card) => Scope
  prioOf: (card: Card) => Prio
  // Nota do card no método do projeto dele; null com a nota desligada no card.
  scoreOf: (card: Card) => number | null
  // ice: nota ligada em algum projeto ou card da tela.
  ice: boolean
  // Card de projeto em modo tarefas (sem travas, com prazo próprio).
  taskOf: (card: Card) => boolean
  tasks: boolean
  openCard: (id: number) => void
  editSolution: (card: Card, solution?: Solution | null) => void
  // add: abre já com o formulário de nova ideia/solução (o "+" do quadro e da lista).
  quickCard: (id: number, add?: boolean) => void
  newProblemFrom?: (originId: number) => void
}

export const ProjectContext = createContext<Ctx | null>(null)

export function useProject() {
  const ctx = useContext(ProjectContext)
  if (!ctx) throw new Error('useProject fora do ProjectContext')
  return ctx
}

// Escopos por projeto. Num projeto só, o escopo é ele mesmo com a permissão da página.
export function makeScopes(project: Project, permission: Permission): Map<number, Scope> {
  const list: ProjectScope[] = project.projects ?? [{ id: project.id, name: project.name, iceMode: project.iceMode, prioritization: project.prioritization, prio: project.prio, iceNames: project.board.iceNames, flow: project.flow, lockMode: project.lockMode, staleDays: project.staleDays, permission, memberIds: project.members.map((m) => m.id) }]
  return new Map(
    list.map((p) => {
      const ids = new Set(p.memberIds)
      const areas = project.projects ? project.areas.filter((a) => a.projectId === p.id) : project.areas
      return [p.id, { ...p, members: project.members.filter((m) => ids.has(m.id)), areas }]
    }),
  )
}

export const makeStage = (i18n: I18n, project: Project) => (n: number) => stageName(i18n, project, n)
export const areaName = (ctx: Ctx, id: number | null) => (id ? ctx.areas.get(id)?.name ?? '' : '')
export const peopleOf = (ctx: Ctx, ids: number[]) => ids.map((id) => ctx.members.get(id)).filter((m): m is Member => !!m)

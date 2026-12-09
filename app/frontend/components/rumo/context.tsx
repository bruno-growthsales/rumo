import { createContext, useContext } from 'react'
import type { Area, Card, Member, Permission, Project, Solution } from '@/types'
import type { I18n } from '@/lib/i18n'
import { stageName } from '@/lib/rumo'

export type Ctx = {
  project: Project
  permission: Permission
  today: string
  meId: number
  members: Map<number, Member>
  areas: Map<number, Area>
  via: string
  i18n: I18n
  stage: (n: number) => string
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

export const makeStage = (i18n: I18n, project: Project) => (n: number) => stageName(i18n, project, n)
export const areaName = (ctx: Ctx, id: number | null) => (id ? ctx.areas.get(id)?.name ?? '' : '')
export const peopleOf = (ctx: Ctx, ids: number[]) => ids.map((id) => ctx.members.get(id)).filter((m): m is Member => !!m)

import { createContext, useContext } from 'react'
import type { Area, Card, Criteria, Member, Permission, Project, Solution } from '@/types'

export type Ctx = {
  project: Project
  permission: Permission
  today: string
  meId: number
  members: Map<number, Member>
  areas: Map<number, Area>
  criteria: Criteria
  stageNames: string[]
  via: string
  openCard: (id: number) => void
  editSolution: (card: Card, solution?: Solution | null) => void
}

export const ProjectContext = createContext<Ctx | null>(null)

export function useProject() {
  const ctx = useContext(ProjectContext)
  if (!ctx) throw new Error('useProject fora do ProjectContext')
  return ctx
}

export const areaName = (ctx: Ctx, id: number | null) => (id ? ctx.areas.get(id)?.name ?? '' : '')
export const peopleOf = (ctx: Ctx, ids: number[]) => ids.map((id) => ctx.members.get(id)).filter((m): m is Member => !!m)

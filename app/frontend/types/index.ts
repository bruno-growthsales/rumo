export type FlashData = {
  // Token do MCP recém-criado: aparece uma vez só.
  apiToken?: { id: number; token: string }
  // Acesso dado na hora: a senha provisória aparece uma vez só.
  access?: { email: string; password: string }
  notice?: string
  alert?: string
  moved?: { cardId: number; from: number; to: number }
  canceled?: { cardId: number; message: string }
  removed?: { solutionId: number; message: string }
  // Mudança de etapa recusada por requisito: abre o modal rápido do card.
  // reason: o projeto (modo aviso) pede justificativa para pular o que falta (missing).
  refused?: { cardId: number; to: number; reason?: boolean; missing?: Requirement[] }
  // Card criado com "Salvar e criar ideias": abre o modal rápido dele.
  quick?: number
}

export type Color = 'cinza' | 'azul' | 'dourado' | 'verde' | 'terracota' | 'preto'
export type IceMode = 'media' | 'produto'
// Priorização do projeto (none desliga). Card com a nota ligada num projeto sem método usa o ICE.
export type Prioritization = 'none' | 'ice' | 'rice' | 'matrix' | 'wsjf' | 'moscow'
export type Method = Exclude<Prioritization, 'none'>
// O que basta para calcular nota e decisão como o servidor (Prioritization): método, modo do ICE e,
// no RICE e no WSJF, os cortes pela posição no projeto ([mínimo para começar, mínimo para esperar]).
export type Prio = { method: Method; mode: IceMode; cuts: [number, number] | null }
// Quadrante da matriz Impacto × Esforço.
export type Quadrant = 'quick_win' | 'big_bet' | 'filler' | 'avoid'
// Campos de nota de uma ideia (todos os métodos: trocar o método não apaga nada).
// Categoria do MoSCoW, da mais forte para a mais fraca.
export type Moscow = 'must' | 'should' | 'could' | 'wont'
export type Scores = {
  ice: [number, number, number]
  reach: number | null
  effort: number | null
  // WSJF: urgência e redução de risco (o valor para o negócio é o impacto, ice[0]).
  urgency: number | null
  riskReduction: number | null
  moscow: Moscow | null
}
// problems: etapas com travas; tasks: tarefas que andam livres.
export type Flow = 'problems' | 'tasks'
// strict: só avança com o que a etapa pede; warn: pula com justificativa; free: pula livre.
export type LockMode = 'strict' | 'warn' | 'free'
export type Role = 'admin' | 'gestor' | 'colaborador' | 'leitor'
export type Decision = 'start' | 'wait' | 'skip' | 'none'
export type NoticeKind = 'prazo' | 'falta' | 'resp' | 'etapa' | 'trava' | 'medicao' | 'mencao' | 'status'

export type AuthUser = { id: number; name: string; email: string; initials: string; avatarInitials: string | null; autoInitials: string; avatarUrl: string | null; color: Color; job: string | null; locale: string | null; systemAdmin?: boolean }

export type Notice = {
  kind: NoticeKind
  key: string
  project_id: number
  card_id: number
  title: string
  sub: string
  params: { days?: number; count?: number; from?: number; to?: number }
  at: string | null
  actor: string | null
  hot: boolean
  rank: number
  seen: boolean
  group: 'need' | 'news'
}

export type SharedProps = {
  locale: 'pt-BR' | 'en' | 'es'
  locales: string[]
  auth?: { user: AuthUser }
  projects?: { id: number; name: string; admin?: boolean }[]
  // Lista do sino (prop opcional, só quando ele abre) e contador de não lidas.
  notifications?: Notice[]
  unreadNotifications?: number
  invitations?: Invitation[]
  // Cronômetro aberto de quem está logado (um por pessoa).
  timer?: RunningTimer | null
}

export type RunningTimer = { id: number; cardId: number; cardTitle: string; projectId: number; startedAt: string }
export type TimeEntry = { id: number; cardId: number; userId: number; startedAt: string; endedAt: string | null; source: 'timer' | 'manual'; via: string | null; note: string | null; seconds: number }
// Tempo tirado do histórico (TimeReport): uma linha por card; o BI soma as que passam nos filtros.
export type TimeRow = {
  id: number
  stageDays: number[]
  leadDays: number | null
  cycleDays: number | null
  idleDays: number | null
  trackedHours: number
  totalHours: number
  estimateHours: number | null
  people: { id: number; execDays: number; trackedHours: number }[]
}
export type TimeReport = { from: string; to: string; days: number; staleDays: number; rows: TimeRow[] }

// Convite pendente de quem está logado: só o projeto e quem convidou.
export type Invitation = { id: number; projectName: string; inviterName: string | null }
// Convite pendente visto pelo administrador: só o e-mail digitado e o tipo de cadastro.
export type PendingInvitation = { id: number; email: string; role: Role }

export type Member = { id: number; name: string; initials: string; avatarUrl: string | null; color: Color; job: string | null; email: string; role: Role; areaId: number | null; membershipId: number }
export type Area = { id: number; name: string; projectId?: number }
// Projeto onde a pessoa pode criar problema (seletor do Novo problema).
// anyStage: o card pode nascer em qualquer etapa; canAddArea: pode criar área ali mesmo.
export type CreatableProject = { id: number; name: string; flow: Flow; anyStage: boolean; canAddArea: boolean; areas: Area[] }

// Subtarefa vista do card de cima: feita (Finalizado), responsável, prazo que vale e trava
// (predecessora aberta). idea: os campos de nota da ideia de origem, quando veio de uma.
export type Sub = { id: number; title: string; done: boolean; stage: number; ownerId: number | null; startsOn: string | null; dueOn: string | null; blocked: boolean; idea: Scores | null; position: number }

// Ideia: opção com nota ICE. Usada (inUse), virou a subtarefa subtaskId e sai da lista de ideias.
export type Solution = Scores & {
  id: number
  title: string
  evidence: string | null
  position: number
  inUse: boolean
  subtaskId: number | null
  startsOn: string | null
  dueOn: string | null
  readyCriteria: string | null
  fallbackPlan: string | null
  assigneeIds: number[]
}

// 5 Porquês: um por quê da cadeia (position 0-4); root marca a causa raiz.
export type Why = { id: number; position: number; number: number; body: string; root: boolean }

export type ReqKey =
  | 'problem' | 'impact' | 'area' | 'idea_scored' | 'choose_solution' | 'solutions_owner_due' | 'owner' | 'exec_area' | 'kpi' | 'goal'
  | 'measure_start' | 'measure_end' | 'finish_solutions' | 'delivery' | 'measure_over' | 'result' | 'hit'
  | 'blocked_by' | 'blocked_finish' | 'root_cause'
export type Requirement = { key: ReqKey; ok: boolean; field: string | null; params: { date?: string | null } }

export type Card = {
  id: number
  projectId: number
  stage: number
  position: number
  title: string
  impact: string | null
  areaId: number | null
  execAreaId: number | null
  ownerId: number | null
  originCardId: number | null
  kpi: string | null
  // Métricas das Metas que o card promete mover (ligação CardMetric).
  metrics: CardMetricRef[]
  goal: string | null
  pivot: string | null
  measureStart: string | null
  measureEnd: string | null
  // Período do card (início e prazo), em qualquer projeto.
  startsOn: string | null
  dueDate: string | null
  // Card pai (subtarefas em níveis) e quantos filhos não cancelados já finalizaram.
  parentId: number | null
  childrenDone: number
  childrenTotal: number
  // Card de projeto em modo tarefas.
  task: boolean
  impediments: string | null
  delivery: string | null
  evidenceData: string | null
  resultReal: string | null
  hit: 'hit' | 'missed' | null
  learned: string | null
  cancelReason: string | null
  createdAt: string
  updatedAt: string
  requirements: Requirement[]
  commentCount: number
  canEdit: boolean
  canMove: boolean
  // Nota ligada no card (a escolha dele ou a do projeto); iceEnabled: a escolha do próprio card (null segue o projeto).
  scored: boolean
  iceEnabled: boolean | null
  // Horas estimadas e lançadas (cronômetro e manuais).
  estimateHours: number | null
  trackedHours: number
  // Ideias do card (as usadas também, para a nota).
  solutions: Solution[]
  // 5 Porquês e a causa raiz que vale (a marcada ou, sem marca, o último por quê).
  whys: Why[]
  rootWhyId: number | null
  // Prazo que vale: o do card ou o mais próximo das subtarefas abertas.
  dueOn: string | null
  // Subtarefas diretas não canceladas, resumidas (a árvore completa vem dos cards do projeto).
  subtasks: Sub[]
  // Subtarefa que veio de uma ideia: a ideia de origem e a nota dela.
  solutionId: number | null
  idea: Scores | null
  // Última atualização de status e última atividade (histórico ou comentário).
  status: StatusEntry | null
  lastActivityAt: string
  // Ligações com outros cards e as predecessoras que ainda impedem o próximo passo.
  links: CardLink[]
  blockedBy: LinkedCard[]
}

// Métrica ligada ao card: linkId desfaz a ligação; current/target na unidade da métrica.
export type CardMetricRef = { linkId: number; id: number; name: string; unit: string | null; current: number; target: number }

// Atualização de status do card: saúde (chave) e nota como digitada.
export type Health = 'on_track' | 'at_risk' | 'off_track'
export type StatusEntry = { id: number; health: Health; note: string | null; at: string; userId: number | null; userName: string }

export type LinkKind = 'blocks' | 'relates' | 'duplicates'
export type Dependency = 'fs' | 'ss' | 'ff' | 'sf'
// Outro card de uma ligação; sem título quando é de projeto em que a pessoa não entra.
export type LinkedCard = { id: number; projectId: number; title: string | null; projectName: string | null; stage: number; type?: Dependency | null }
// out: este card é a origem (bloqueia, duplica); senão, o destino.
export type CardLink = { id: number; kind: LinkKind; out: boolean; type: Dependency | null; lag: number; card: LinkedCard }

export type Board = { stages: { name: string | null; color: Color }[]; listColumns: string[]; columnNames: Record<string, string>; iceNames: IceNames }

// Nome que o projeto dá a cada critério do ICE; sem nome, vale a tradução padrão.
export type IceNames = Partial<Record<'impact' | 'confidence' | 'ease' | 'reach' | 'effort' | 'urgency' | 'risk_reduction', string>>

export type Project = {
  id: number
  name: string
  iceMode: IceMode
  prioritization: Prioritization
  prio: Prio
  flow: Flow
  lockMode: LockMode
  // Dias sem atividade em Executando até o card contar como parado.
  staleDays: number
  board: Board
  areas: Area[]
  members: Member[]
  cards: Card[]
  // Só na visão "Todos os projetos": o escopo de cada projeto juntado.
  all?: boolean
  projects?: ProjectScope[]
  // Só na aba Cronograma: caminho crítico, conflitos de datas e fim previsto.
  gantt?: GanttInfo
}

// Datas ISO. conflicts: cards que começam antes do que as dependências permitem, com as datas mais cedo.
export type GanttInfo = { critical: number[]; finish: string | null; conflicts: Record<string, { startsOn: string; dueDate: string }> }

export type Permission = { role: Role | null; admin: boolean; manager: boolean; canCreate: boolean; canMove: boolean; canCancel: boolean; aiEnabled?: boolean }

// O projeto de um card: modo ICE, permissões e quem pode ser responsável nele.
export type ProjectScope = { id: number; name: string; iceMode: IceMode; prioritization: Prioritization; prio: Prio; iceNames: IceNames; flow: Flow; lockMode: LockMode; staleDays: number; permission: Permission; memberIds: number[] }

export type LogEntry = {
  seq: number
  at: string
  by: string
  kind: string
  what: string
  from: string | null
  to: string | null
  via: string | null
  solutionId: number | null
  stage: number | null
  cardId: number | null
  cardTitle: string | null
  digest: string
}

export type CommentEntry = { id: number; body: string; at: string; userId: number; userName: string; mine: boolean }
export type CardHistory = { logs: LogEntry[]; comments: CommentEntry[]; statuses?: StatusEntry[]; timeEntries?: TimeEntry[] }

export type View = 'quadro' | 'decidir' | 'fazer' | 'medir' | 'bi' | 'equipe' | 'cronograma'

// Metas da empresa (/metas). Chaves e valores neutros; o cliente traduz.
export type ObjectiveStatus = 'on_track' | 'at_risk' | 'off_track' | 'done'
export type Proposal = { proposed: boolean; batchId: string | null }

export type MetricStats = Proposal & {
  id: number
  name: string
  unit: string | null
  objectiveId: number | null
  parentId: number | null
  direction: 'up' | 'down'
  startValue: number
  targetValue: number
  currentValue: number
  startOn: string | null
  dueOn: string | null
  lastReadOn: string | null
  progress: number
  remaining: number
  reached: boolean
  requiredPace: number | null
  currentPace: number | null
  projection: string | null
  onPace: boolean
}

export type Initiative = Proposal & { linkId: number; cardId: number; title: string; project: { id: number; name: string }; stage: number; stageName: string }

export type MetricPanel = MetricStats & { series: { date: string; value: number }[]; initiatives: Initiative[]; hiddenInitiatives: number }

export type ObjectiveBrief = Proposal & {
  id: number
  title: string
  pillar: { id: number; name: string } | null
  owner: { id: number; name: string } | null
  dueOn: string | null
  status: ObjectiveStatus
  progress: number | null
  keyResults: MetricStats[]
}

export type StrategyLogEntry = { seq: number; at: string; by: string; what: string; subject: string; label: string | null; from: string | null; to: string | null; via: string | null }

// Jornada do objetivo (ObjectiveJourney): eventos com chaves neutras, do mais novo ao mais antigo.
export type JourneyMilestone = 'created' | 'executing' | 'finished' | 'status'
export type JourneyEvent =
  | { type: 'log'; on: string; at: string; what: string; label: string | null; from: string | null; to: string | null; by: string; via: string | null }
  | { type: 'reading'; on: string; at: string; metric: { id: number; name: string; unit: string | null }; value: number; by: string; via: string | null }
  | {
      type: 'card'; on: string; at: string; milestone: JourneyMilestone; by: string; via?: string | null; health?: Health; note?: string | null
      card: { id: number; title: string; projectId: number; projectName: string; url: string | null }; metrics: string[]
    }
export type Journey = { objective: { id: number; title: string }; events: JourneyEvent[]; hidden: { on: string; milestone: JourneyMilestone; count: number }[]; hiddenCount: number }

export type ObjectivePanel = ObjectiveBrief & { metrics: MetricPanel[]; idleLevers: { id: number; name: string }[]; history: StrategyLogEntry[] }

export type StrategyOverview = {
  canEdit: boolean
  pillars: { id: number; name: string; objectives: ObjectiveBrief[] }[]
  withoutPillar: ObjectiveBrief[]
  pendingBatches: { batchId: string | null; count: number; at: string }[]
}

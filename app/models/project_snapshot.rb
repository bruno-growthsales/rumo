# Tudo o que as telas do projeto precisam, num formato pronto para o React.
class ProjectSnapshot
  def initialize(project, user, today: Date.current)
    @project = project
    @user = user
    @today = today
    @permission = Permission.new(user, project)
  end

  def to_h
    {
      id: @project.id,
      name: @project.name,
      iceMode: @project.ice_mode,
      # Método do projeto (none desliga) e o que o cliente usa para calcular nota e decisão.
      prioritization: @project.prioritization,
      prio: @project.prio_payload,
      flow: @project.flow,
      lockMode: @project.lock_mode,
      staleDays: @project.status_stale_days,
      board: @project.board_payload,
      areas: @project.areas.map { |a| { id: a.id, name: a.name, projectId: @project.id } },
      members: members,
      cards: cards.map { |c| card(c) }
    }
  end

  # O que a visão "Todos os projetos" precisa do projeto de cada card: nome, priorização,
  # permissões e quem pode ser escolhido como responsável.
  def scope
    { id: @project.id, name: @project.name, iceMode: @project.ice_mode, prioritization: @project.prioritization, prio: @project.prio_payload, iceNames: @project.ice_names, flow: @project.flow, lockMode: @project.lock_mode, staleDays: @project.status_stale_days, permission: @permission.to_h, memberIds: @project.memberships.map(&:user_id) }
  end

  def members
    @project.memberships.includes(:user).map do |m|
      u = m.user
      { id: u.id, name: u.name, initials: u.initials, avatarUrl: u.avatar_url, color: u.color, job: u.job, email: u.email_address, role: m.role, areaId: m.area_id, membershipId: m.id }
    end.sort_by { |m| m[:name].downcase }
  end

  private
    def cards
      @project.cards.includes(:project, :owner, :comments, :parent, :source_idea, { children: [ :children, :source_idea, { incoming_links: :from_card } ] }, { card_metrics: { metric: :readings } }, { outgoing_links: { to_card: :project }, incoming_links: { from_card: :project } }, solutions: [ :assignees, :subtask ], whys: []).order(:stage, :position, :id)
    end

    # Última atualização de status e última atividade de cada card (aba Equipe e selo de saúde).
    def card_ids = @card_ids ||= @project.cards.ids
    def statuses = @statuses ||= StatusUpdate.latest_by_card(card_ids)
    def activity = @activity ||= TeamStatus.last_activity(card_ids)
    # Horas lançadas por card (cronômetro e manuais), numa consulta só. O cronômetro aberto
    # fica de fora: o cliente soma o tempo dele ao vivo (props.timer).
    def tracked = @tracked ||= TimeEntry.joins(:card).where(cards: { project_id: @project.id }).where.not(ended_at: nil).seconds_by_card

    def card(c)
      {
        id: c.id, projectId: c.project_id, stage: c.stage_number, position: c.position, title: c.title, impact: c.impact,
        areaId: c.area_id, execAreaId: c.exec_area_id, ownerId: c.owner_id, originCardId: c.origin_card_id,
        kpi: c.kpi, goal: c.goal, pivot: c.pivot,
        # Métricas das Metas que o card promete mover (Resultado esperado).
        metrics: c.linked_metrics.map { |l| { linkId: l.id, id: l.metric_id, name: l.metric.name, unit: l.metric.unit, current: l.metric.current_value.to_f, target: l.metric.target_value.to_f } },
        measureStart: c.measure_start&.iso8601, measureEnd: c.measure_end&.iso8601, task: @project.tasks?,
        # Período do card (todos os projetos) e o card pai (subtarefas em níveis).
        startsOn: c.starts_on&.iso8601, dueDate: c.due_date&.iso8601, parentId: c.parent_id,
        # Prazo que vale: o do card ou o mais próximo das subtarefas abertas.
        dueOn: c.due_on&.iso8601,
        # Subtarefa que veio de uma ideia: a ideia de origem e a nota dela.
        solutionId: c.solution_id, idea: c.source_idea && scores(c.source_idea),
        # Subtarefas diretas (não canceladas), resumidas para as telas que leem só o card (Fazer, filtros, pendências).
        subtasks: c.live_children.map { |k| subtask(k) },
        childrenDone: c.live_children.count(&:finished?), childrenTotal: c.live_children.size,
        impediments: c.impediments, delivery: c.delivery, evidenceData: c.evidence_data,
        resultReal: c.result_real, hit: c.hit, learned: c.learned, cancelReason: c.cancel_reason,
        createdAt: c.created_at.iso8601, updatedAt: c.updated_at.iso8601,
        requirements: c.requirements(@today),
        commentCount: c.comments.size,
        status: statuses[c.id]&.to_h, lastActivityAt: (activity[c.id] || c.updated_at).iso8601,
        canEdit: @permission.can_edit?(c),
        canMove: @permission.can_move?(c),
        # scored: nota ligada no card (a escolha dele ou a do projeto); iceEnabled: a escolha do card (nil segue o projeto).
        scored: c.scored?, iceEnabled: c.ice_enabled,
        # Estimado x real (horas lançadas).
        estimateHours: c.estimate_hours&.to_f, trackedHours: (tracked.fetch(c.id, 0) / 3600.0).round(2),
        # Ligações com outros cards e as predecessoras que ainda impedem o próximo passo.
        links: c.links.map { |l| link(c, l) }, blockedBy: c.blocked_by.map { |l| linked(l.from_card).merge(type: l.dependency) },
        # Ideias do card (as usadas também, para a nota; inUse marca as que viraram subtarefa).
        solutions: c.solutions.map { |s| solution(s) },
        # 5 Porquês e a causa raiz que vale (a marcada ou, sem marca, a última).
        whys: c.whys.map(&:to_h), rootWhyId: c.root_why&.id
      }
    end

    def link(card, l)
      { id: l.id, kind: l.kind, out: l.from_card_id == card.id, type: l.dependency, lag: l.lag_days, card: linked(l.other(card)) }
    end

    # Card de outro projeto em que a pessoa não entra aparece sem título.
    def linked(other)
      visible = other.project_id == @project.id || visible_project_ids.include?(other.project_id)
      { id: other.id, projectId: other.project_id, title: visible ? other.title : nil, projectName: visible ? other.project.name : nil, stage: other.stage_number }
    end

    def visible_project_ids = @visible_project_ids ||= @user ? @user.projects.pluck(:id) : []

    def subtask(k)
      { id: k.id, title: k.title, done: k.finished?, stage: k.stage_number, ownerId: k.owner_id, startsOn: k.starts_on&.iso8601,
        dueOn: k.due_on&.iso8601, blocked: k.blocked?, idea: k.source_idea && scores(k.source_idea), position: k.position }
    end

    # Campos de nota da ideia (todos os métodos; o cliente usa os do método do projeto).
    def scores(s)
      { ice: s.ice, reach: s.reach, effort: s.effort&.to_f, urgency: s.urgency, riskReduction: s.risk_reduction, moscow: s.moscow }
    end

    def solution(s)
      {
        id: s.id, title: s.title, **scores(s), evidence: s.evidence, position: s.position,
        inUse: s.in_use, subtaskId: s.subtask&.id,
        startsOn: s.starts_on&.iso8601, dueOn: s.due_on&.iso8601,
        readyCriteria: s.ready_criteria, fallbackPlan: s.fallback_plan,
        assigneeIds: s.assignees.map(&:id)
      }
    end
end

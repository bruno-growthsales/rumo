# O que o MCP faz em nome de uma pessoa: consultar, analisar e agir nos cards (tarefas).
# Tudo parte de user.projects e passa pela Permission; as mudanças usam os mesmos métodos
# de modelo da interface, então entram no histórico (com origem "mcp") e no tempo real.
class TaskApi
  class Error < StandardError; end
  class Denied < Error; end

  STATUSES = %w[open finished canceled all].freeze
  # "description" é o campo impact (impacto desejado / descrição da tarefa).
  CARD_FIELDS = %w[title description area_id exec_area_id owner_id parent_id starts_on due_date kpi goal pivot measure_start measure_end
                   impediments delivery evidence_data result_real hit learned ice_enabled estimate_hours].freeze
  # Campos de cada item de create_many (ref e parent_ref ligam itens do mesmo lote).
  MANY_FIELDS = %i[project_id parent_id title description area_id owner_id starts_on due_date first_subtask stage ice_enabled].freeze
  MANY_LIMIT = 100
  SOLUTION_FIELDS = %w[title impact confidence ease reach effort urgency risk_reduction moscow evidence starts_on due_on ready_criteria fallback_plan assignee_ids].freeze
  # Campos aceitos pelos apelidos antigos de passo (add_step/update_step), em termos de subtarefa.
  STEP_FIELDS = %w[title starts_on due_on assignee_ids].freeze
  # Profundidade máxima da árvore de subtarefas devolvida por get_task.
  TREE_DEPTH = 6
  STALE_AFTER = 14.days

  attr_reader :user, :today

  def initialize(user, base_url: nil, today: Date.current)
    @user = user
    @base_url = base_url
    @today = today
  end

  # Consultas

  def projects
    user.projects.order(:name).includes(:areas, memberships: :user).map { |p| project_info(p) }
  end

  def tasks(project_ids: nil, status: "open", stage: nil, mine: false, person_id: nil, late: false, query: nil, limit: 50)
    scope = cards_in(project_ids)
    scope = status_scope(scope, status)
    scope = scope.where(stage: stage_number!(stage)) unless stage.nil? || stage == ""
    scope = scope.where("cards.title ILIKE ?", "%#{ActiveRecord::Base.sanitize_sql_like(query)}%") if query.present?
    list = scope.order(:project_id, :stage, :position, :id).to_a
    who = mine ? user.id : person_id&.to_i
    list.select! { |c| involves?(c, who) } if who
    list.select! { |c| late?(c) } if late
    limit = limit.to_i.clamp(1, 200)
    { total: list.size, shown: [ list.size, limit ].min, tasks: list.first(limit).map { |c| summary(c) } }
  end

  def task(id)
    c = find_card(id)
    perm = permission(c.project)
    summary(c).merge(
      fields: CARD_FIELDS.index_with { |f| field_value(c, f) },
      can_edit: perm.can_edit?(c), can_move: perm.can_move?(c),
      origin_task_id: c.origin_card_id,
      cancel_reason: c.cancel_reason,
      # Tarefa › subtarefas (cards filhos, em qualquer nível). Ideias à parte: a usada vira subtarefa.
      subtasks: c.children.map { |k| child_info(k) },
      ideas: c.ideas.map { |s| solution_info(s) },
      # 5 Porquês (fluxo de problemas) e a causa raiz que vale: a marcada ou, sem marca, a última.
      whys: c.whys.map(&:to_h),
      root_cause: c.root_why&.then { |w| { id: w.id, number: w.number, body: w.body, marked: w.root } },
      source_idea: c.source_idea && solution_info(c.source_idea),
      links: c.links.map { |l| link_info(c, l) },
      blocked_by: c.blocked_by.map { |l| link_info(c, l) },
      # Datas mais cedo pelas dependências (só cálculo; nada muda sozinho).
      earliest: c.earliest_dates&.transform_values { it.respond_to?(:iso8601) ? it.iso8601 : it },
      comments: c.comments.includes(:user).last(30).map { |m| { id: m.id, by: m.user.name, at: m.created_at.iso8601, body: m.body } },
      history: c.activity_logs.order(:seq).last(40).map { |l| { at: l.created_at.iso8601, by: l.actor_name, what: l.what, from: l.from_value, to: l.to_value, via: l.via } }
    )
  end

  # Visão geral para análise: por projeto e no total.
  def analyze(project_ids: nil)
    projects = scoped_projects(project_ids).includes(:areas, memberships: :user).order(:name).to_a
    cards = Card.where(project: projects).includes(:project, :owner, :area, { children: [ :owner, :children, { incoming_links: :from_card } ] }, { incoming_links: :from_card }, solutions: :assignees).to_a
    {
      today: today.iso8601,
      total: stats(cards),
      projects: projects.map { |p| { id: p.id, name: p.name, flow: p.flow, lock_mode: p.lock_mode, prioritization: p.prioritization }.merge(stats(cards.select { |c| c.project_id == p.id })) }
    }
  end

  # Ações

  # Nasce em Ideia ou, se o projeto deixa pular etapas, na etapa pedida.
  # Com parent_id, vira subtarefa (card filho) e herda o projeto do pai.
  def create_task(**args) = task(build_task(**args).id)

  # Várias tarefas numa transação só: ou entram todas, ou nenhuma. Cada item pode ter
  # ref (nome local) e parent_ref (ref de um item anterior do lote) para montar a árvore.
  def create_many(tasks:)
    list = Array(tasks)
    raise Error, "tasks is empty" if list.empty?
    raise Error, "at most #{MANY_LIMIT} tasks per call" if list.size > MANY_LIMIT
    refs = {}
    created = Card.transaction do
      list.each_with_index.map do |item, i|
        item = item.to_h.symbolize_keys
        ref = item[:ref].presence&.to_s
        attrs = item.slice(*MANY_FIELDS)
        if (pref = item[:parent_ref].presence)
          attrs[:parent_id] = refs[pref.to_s] || raise(Error, "task #{i + 1}: parent_ref #{pref} must name an earlier task of this batch")
        end
        raise Error, "task #{i + 1}: ref #{ref} repeated" if ref && refs.key?(ref)
        card = with_position(i, ref) { build_task(**attrs) }
        refs[ref] = card.id if ref
        { ref:, id: card.id, title: card.title, parent_id: card.parent_id, project_id: card.project_id }
      end
    end
    { created: created.size, tasks: created }
  end

  # Início e prazo de vários cards de uma vez, numa transação. Só muda o que vier;
  # vazio limpa a data. push_dependents: as sucessoras que ficariam antes do que as
  # dependências permitem vão para as datas mais cedo (todas precisam ser editáveis).
  # Usado também pelo Gantt (CardsController#dates).
  def set_dates(items:, push_dependents: false)
    list = Array(items)
    raise Error, "items is empty" if list.empty?
    raise Error, "at most #{MANY_LIMIT} items per call" if list.size > MANY_LIMIT
    pushed = []
    cards = Card.transaction do
      changed = list.each_with_index.map do |item, i|
        item = item.to_h.stringify_keys
        attrs = item.slice("starts_on", "due_date")
        raise Error, "item #{i + 1}: send starts_on and/or due_date" if attrs.empty?
        card = find_card(item["id"])
        deny! unless permission(card.project).can_edit?(card)
        with_position(i, item["id"]) { card.update!(attrs) }
        card
      end
      changed.each { pushed += push!(it) } if push_dependents
      changed
    end
    dated = ->(c) { brief(c).merge(id: c.id, starts_on: c.starts_on&.iso8601, due_date: c.due_date&.iso8601) }
    { updated: cards.size, tasks: cards.map(&dated), pushed: pushed.uniq(&:id).map(&dated) }
  end

  # Cronograma de um projeto: datas, dependências, caminho crítico e conflitos.
  def gantt(project_id:)
    project = user.projects.find_by(id: project_id) || raise(Error, "project #{project_id} not found")
    cards = project.cards.includes(incoming_links: { from_card: :project }).order(:stage, :position, :id)
    { project: { id: project.id, name: project.name } }.merge(Gantt.new(cards, today:).to_h)
  end

  def update_task(id:, **fields)
    card = find_card(id)
    deny! unless permission(card.project).can_edit?(card)
    attrs = fields.stringify_keys.slice(*CARD_FIELDS)
    raise Error, "nothing to update (fields: #{CARD_FIELDS.join(', ')})" if attrs.empty?
    attrs["impact"] = attrs.delete("description") if attrs.key?("description")
    # Novo pai: precisa existir nos projetos da pessoa e ela precisa poder editá-lo.
    if attrs["parent_id"].present?
      parent = find_card(attrs["parent_id"])
      deny! unless permission(parent.project).can_edit?(parent)
    end
    card.update!(attrs)
    task(card.id)
  end

  # Modo trava: avança uma etapa por vez enquanto as travas deixarem. Aviso: pula com
  # justificativa (reason). Livre: pula direto. Voltar é sempre direto.
  def move_task(id:, stage:, reason: nil)
    card = find_card(id)
    deny! unless permission(card.project).can_move?(card)
    target = stage_number!(stage)
    raise Error, "use cancel_task to cancel" if target == 5
    from = card.stage_number
    skipped = card.project.lock_strict? || target <= from ? [] : card.missing_until(target, today)
    reached = card.move_to!(target, reason:)
    { moved: reached != from, reached_target: reached == target, from: stage_info(card.project, from), now: stage_info(card.project, reached),
      missing: reached == target ? [] : card.missing.map { |r| req_text(r) }, skipped: skipped.map { |r| req_text(r) }, task: summary(card.reload) }
  rescue Card::ReasonRequired => e
    raise Error, "this project (lock_mode warn) asks for a reason to skip: #{e.missing.map { |r| req_text(r) }.join('; ')}. Call move_task again with reason."
  end

  # kind: blocks (from bloqueia to), relates ou duplicates. Precisa poder editar os dois.
  def link_tasks(from_id:, to_id:, kind: "blocks", type: nil, lag_days: 0)
    from = find_card(from_id)
    to = find_card(to_id)
    deny! unless permission(from.project).can_edit?(from) && permission(to.project).can_edit?(to)
    raise Error, "kind must be one of #{CardLink::KINDS.join(', ')}" unless CardLink::KINDS.include?(kind.to_s)
    raise Error, "type must be one of #{CardLink::DEPENDENCIES.join(', ')}" if type.present? && !CardLink::DEPENDENCIES.include?(type.to_s)
    link = from.link_to!(to, kind:, dependency: type, lag_days: lag_days.to_i)
    link_info(from, link).merge(from_id: from.id, to_id: to.id, to_blocked_by: to.reload.blocked_by.map { |l| l.from_card_id })
  end

  # Pela id da ligação ou pelo par de tarefas (em qualquer sentido).
  def unlink_tasks(id: nil, from_id: nil, to_id: nil)
    link = if id
      CardLink.find_by(id:)
    elsif from_id && to_id
      CardLink.where(from_card_id: from_id, to_card_id: to_id).or(CardLink.where(from_card_id: to_id, to_card_id: from_id)).first
    else
      raise Error, "send id or from_id and to_id"
    end
    raise Error, "link not found" unless link && visible?(link.from_card) && visible?(link.to_card)
    deny! unless permission(link.from_card.project).can_edit?(link.from_card) && permission(link.to_card.project).can_edit?(link.to_card)
    link.remove!
    { removed: true, id: link.id, from_id: link.from_card_id, to_id: link.to_card_id }
  end

  def cancel_task(id:, reason:, with_children: false)
    card = find_card(id)
    deny! unless permission(card.project).can_cancel?(card)
    raise Error, "already canceled" if card.canceled?
    card.cancel!(reason, with_children: with_children == true)
    summary(card.reload)
  end

  def reopen_task(id:)
    card = find_card(id)
    deny! unless permission(card.project).can_cancel?(card)
    raise Error, "only canceled tasks can be reopened" unless card.canceled?
    card.reopen!
    summary(card.reload)
  end

  def add_comment(id:, body:)
    card = find_card(id)
    perm = permission(card.project)
    deny! unless perm.member? && !perm.viewer?
    comment = card.comments.create!(body:, user:)
    { id: comment.id, task_id: card.id, at: comment.created_at.iso8601 }
  end

  # Subtarefa: card filho em qualquer nível (task_id ou parent_id: o card de cima).
  # subtasks: títulos de filhos dela, criados junto (steps: nome antigo, aceito igual).
  def add_subtask(title:, task_id: nil, parent_id: nil, subtasks: [], steps: [], owner_id: nil, starts_on: nil, due_date: nil, description: nil)
    parent_id ||= task_id
    raise Error, "send task_id (or parent_id): the card that gets the subtask" if parent_id.blank?
    child = Card.transaction do
      card = build_task(parent_id:, title:, owner_id:, starts_on:, due_date:, description:)
      (Array(subtasks) + Array(steps)).compact_blank.each { |t| build_task(parent_id: card.id, title: t) }
      card
    end
    task(child.id)
  end

  # Caixinha da subtarefa: done finaliza (sem passar pelas travas); false volta à etapa de antes.
  def set_subtask_done(id:, done:)
    card = find_card(id)
    deny! unless permission(card.project).can_check?(card)
    raise Error, "task #{id} is canceled" if card.canceled?
    card.check!(done == true)
    subtask_item(card.reload).merge(parent_progress: card.parent&.reload&.progress&.then { |d, t| { done: d, total: t } })
  end

  # Nova ideia (opção com ICE), com responsáveis e datas.
  def add_solution(task_id:, title:, **fields)
    card = find_card(task_id)
    deny! unless permission(card.project).can_edit?(card)
    attrs = solution_attrs(card, fields).merge(title:)
    solution_info(card.add_solution!(attrs))
  end

  # Edita a ideia com histórico. in_use: true usa a ideia (use_idea); false cancela a subtarefa
  # dela e a ideia volta para a lista. done: marca a subtarefa da ideia (aceito por compatibilidade).
  def update_solution(id:, in_use: nil, done: nil, blocked: nil, **fields)
    sol = find_solution(id)
    deny! unless permission(sol.card.project).can_edit?(sol.card)
    raise Error, "blocked is gone: ideas in use are subtasks; use link_tasks or post_status_update" unless blocked.nil?
    attrs = solution_attrs(sol.card, fields)
    Solution.transaction do
      sol.update_logged!(attrs) if attrs.any?
      if in_use == true then use!(sol)
      elsif in_use == false then sol.unuse!
      end
      sol.reload.subtask&.check!(done) unless done.nil? || sol.subtask.nil?
    end
    solution_info(sol.reload)
  end

  # Usar a ideia: vira subtarefa do card (com a nota ICE guardada) e sai da lista de ideias.
  def use_idea(id:)
    sol = find_solution(id)
    deny! unless permission(sol.card.project).can_edit?(sol.card)
    task(use!(sol).id)
  end

  # 5 Porquês: os mesmos métodos de modelo da interface (WhysController).
  def add_why(task_id:, body:)
    card = find_card(task_id)
    why_allowed!(card)
    card.add_why!(body).to_h.merge(task_id: card.id, root_cause: card.reload.root_cause)
  end

  def update_why(id:, body:)
    why = find_why(id)
    why_allowed!(why.card)
    why.change!(body).to_h.merge(task_id: why.card_id, root_cause: why.card.reload.root_cause)
  end

  def remove_why(id:)
    why = find_why(id)
    why_allowed!(why.card)
    why.remove!
    { removed: true, id: why.id, task_id: why.card_id, whys: why.card.reload.whys.map(&:to_h), root_cause: why.card.root_cause }
  end

  # root false desmarca: volta a valer o último porquê.
  def set_root_cause(id:, root: true)
    why = find_why(id)
    why_allowed!(why.card)
    why.mark_root!(root != false)
    { task_id: why.card_id, whys: why.card.reload.whys.map(&:to_h), root_cause: why.card.root_cause }
  end

  # Apelidos antigos de passo: desde a lista única, passo é subtarefa (card filho).
  # Os ids são de subtarefas (cards); o id de um passo antigo fica no histórico (step.converted).

  # card_id: o card de cima; solution_id: a ideia em uso (o passo entra na subtarefa dela).
  def add_step(title:, card_id: nil, solution_id: nil, **fields)
    raise Error, "send card_id or solution_id (exactly one)" unless card_id.present? ^ solution_id.present?
    parent_id = card_id.presence || begin
      sol = find_solution(solution_id)
      sol.subtask&.id || raise(Error, "idea #{sol.id} is not in use: call use_idea first")
    end
    f = fields.stringify_keys.slice(*STEP_FIELDS)
    card = Card.transaction { build_task(parent_id:, title:, owner_id: owner_from(parent_id, f["assignee_ids"]), starts_on: f["starts_on"], due_date: f["due_on"]) }
    subtask_item(card)
  end

  def update_step(id:, done: nil, **fields)
    f = fields.stringify_keys.slice(*STEP_FIELDS)
    raise Error, "nothing to update (fields: done, #{STEP_FIELDS.join(', ')})" if f.empty? && done.nil?
    card = find_card(id)
    changes = { title: f["title"], starts_on: f["starts_on"], due_date: f["due_on"] }.select { |k, _| f.key?(k == :due_date ? "due_on" : k.to_s) }
    changes[:owner_id] = owner_from(card.id, f["assignee_ids"]) if f.key?("assignee_ids")
    Card.transaction do
      update_task(id: card.id, **changes) if changes.any?
      set_subtask_done(id: card.id, done:) unless done.nil?
    end
    subtask_item(card.reload)
  end

  # subtask_id: aceito por compatibilidade e ignorado.
  def set_step_done(step_id:, done:, subtask_id: nil) = set_subtask_done(id: step_id, done:)

  private
    # Empurra as sucessoras de um card; recusa tudo se alguma não pode ser editada.
    def push!(card)
      plan = card.dependents_plan
      locked = plan.map { it[:card] }.reject { permission(it.project).can_edit?(it) }
      # Card de projeto em que a pessoa não está vai só pelo número.
      names = locked.map { permission(it.project).member? ? it.title : "##{it.id}" }
      raise Denied, I18n.t("flash.push_denied", titles: names.to_sentence) if locked.any?
      card.push_dependents!(plan)
    end

    def deny! = raise(Denied, I18n.t("flash.denied"))

    def build_task(title:, project_id: nil, parent_id: nil, description: nil, area_id: nil, owner_id: nil, starts_on: nil, due_date: nil, first_subtask: nil, stage: nil, ice_enabled: nil)
      parent = parent_id.present? ? find_card(parent_id) : nil
      deny! if parent && !permission(parent.project).can_edit?(parent)
      raise Error, "send project_id or parent_id" if !parent && project_id.blank?
      raise Error, "parent task #{parent.id} is in project #{parent.project_id}" if parent && project_id.present? && project_id.to_i != parent.project_id
      project = parent&.project || user.projects.find_by(id: project_id) || raise(Error, "project #{project_id} not found")
      deny! unless permission(project).can_create?
      stage = stage.nil? || stage == "" ? 0 : stage_number!(stage)
      raise Error, "stage must be 0-4 (use cancel_task to cancel)" if stage == 5
      raise Error, "this project (lock_mode strict) only creates tasks in the idea stage" if stage.positive? && !project.free_stages?
      idea = first_subtask.present? ? { title: first_subtask } : nil
      attrs = { title:, impact: description, area_id:, owner_id:, starts_on:, due_date:, stage:, ice_enabled:, parent_id: parent&.id }.compact
      project.create_card!(attrs, creator: user, idea:)
    end

    # Erro de um item do lote diz qual item foi.
    def with_position(i, label)
      yield
    rescue Denied
      raise
    rescue ActiveRecord::RecordInvalid, Error => e
      text = e.respond_to?(:record) ? e.record.errors.full_messages.to_sentence : e.message
      raise Error, "item #{i + 1}#{" (#{label})" if label}: #{text}"
    end

    def permission(project) = (@permissions ||= {})[project.id] ||= Permission.new(user, project)

    def scoped_projects(ids)
      ids = Array(ids).compact_blank.map(&:to_i)
      ids.any? ? user.projects.where(id: ids) : user.projects
    end

    def cards_in(ids) = Card.where(project: scoped_projects(ids)).includes(:project, :owner, :area, :children, { incoming_links: :from_card }, solutions: :assignees)

    def use!(sol)
      deny! unless permission(sol.card.project).can_create?
      sol.use!(creator: user)
    end

    # Primeiro responsável que é membro do projeto do card (passos tinham vários).
    def owner_from(card_id, ids)
      ids = Array(ids).compact_blank.map(&:to_i)
      return nil if ids.empty?
      (ids & find_card(card_id).project.memberships.pluck(:user_id)).first
    end

    def why_allowed!(card)
      deny! unless permission(card.project).can_edit?(card)
      raise Error, "whys (5 Whys) are only for the problems flow" if card.project.tasks?
    end

    def find_why(id)
      Why.joins(:card).where(cards: { project_id: user.projects.select(:id) }).find_by(id:) || raise(Error, "why #{id} not found")
    end

    def find_card(id) = Card.where(project: user.projects).find_by(id:) || raise(Error, "task #{id} not found")
    def visible?(card) = user.projects.exists?(id: card.project_id)

    def find_solution(id)
      Solution.kept.joins(:card).where(cards: { project_id: user.projects.select(:id) }).find_by(id:) || raise(Error, "solution #{id} not found")
    end

    def status_scope(scope, status)
      case status.presence || "open"
      when "open" then scope.open
      when "finished" then scope.finished
      when "canceled" then scope.canceled
      when "all" then scope
      else raise Error, "status must be one of #{STATUSES.join(', ')}"
      end
    end

    # Aceita número (0-5) ou chave (idea, planning, executing, measuring, finished, canceled).
    def stage_number!(stage)
      n = stage.to_s.match?(/\A\d+\z/) ? stage.to_i : Card::STAGE_KEYS.index(stage.to_s)
      raise Error, "stage must be 0-5 or one of #{Card::STAGE_KEYS.join(', ')}" unless n&.between?(0, 5)
      n
    end

    # Responsáveis só entre os membros do projeto.
    def solution_attrs(card, fields)
      attrs = fields.stringify_keys.slice(*SOLUTION_FIELDS).symbolize_keys
      attrs[:assignee_ids] = Array(attrs[:assignee_ids]).map(&:to_i) & card.project.memberships.map(&:user_id) if attrs.key?(:assignee_ids)
      attrs
    end

    # Responsável pelo card ou por uma subtarefa direta dele.
    def involves?(card, who) = card.owner_id == who || card.live_children.any? { it.owner_id == who }

    def late?(card)
      return false if card.finished? || card.canceled?
      (due = card.due_on).present? && due < today
    end

    def url(card) = @base_url && "#{@base_url}/projects/#{card.project_id}?card=#{card.id}"

    def stage_info(project, n) = { number: n, key: Card::STAGE_KEYS[n], name: project.stage_name(n) }

    def req_text(r) = I18n.t("req.#{r[:key]}", date: Fmt.date(r[:params][:date]))

    def field_value(card, field)
      value = card[field == "description" ? "impact" : field]
      value.respond_to?(:iso8601) ? value.iso8601 : value
    end

    def project_info(p)
      perm = permission(p)
      {
        id: p.id, name: p.name, flow: p.flow, lock_mode: p.lock_mode, prioritization: p.prioritization, ice_mode: p.ice_mode,
        require_root_cause: p.require_root_cause,
        my_role: perm.role, can_create: perm.can_create?, can_move: perm.can_move?,
        stages: 6.times.map { |n| stage_info(p, n) },
        areas: p.areas.map { |a| { id: a.id, name: a.name } },
        members: p.memberships.map { |m| { id: m.user_id, name: m.user.name, role: m.role } }.sort_by { it[:name].downcase },
        open_tasks: p.cards.open.count
      }
    end

    def summary(c)
      done, total = c.progress
      h = {
        id: c.id, url: url(c), project: { id: c.project_id, name: c.project.name }, title: c.title, description: c.impact,
        stage: stage_info(c.project, c.stage_number), area: c.area&.name, owner: c.owner && { id: c.owner_id, name: c.owner.name },
        parent_id: c.parent_id, starts_on: c.starts_on&.iso8601, due_date: c.due_date&.iso8601,
        children: c.children.map { |k| { id: k.id, title: k.title, stage: Card::STAGE_KEYS[k.stage_number] } },
        due: c.due_on&.iso8601, late: late?(c), progress: { done:, total: },
        missing_to_advance: c.missing(today).map { |r| req_text(r) },
        blocked_by_ids: c.blocked_by.map(&:from_card_id),
        ice_enabled: c.scored?, updated_at: c.updated_at.iso8601
      }
      # Nota e decisão da melhor ideia, no método do projeto.
      h.merge!(prioritization: c.project.scoring_method, score: c.score, decision: c.decision) if c.scored?
      # MoSCoW não tem nota: a categoria da melhor ideia diz mais que a posição.
      h[:moscow] = c.best_solution&.moscow if c.scored? && c.project.scoring_method == "moscow"
      h
    end

    # Ligação vista de um card: direção (blocks/blocked_by...), tipo, folga e o outro card.
    def link_info(card, l)
      other = l.other(card)
      { id: l.id, link: l.code_for(card).split(":").first, kind: l.kind, type: l.dependency, lag_days: l.lag_days, blocking: l.blocking?,
        task: { id: other.id, title: visible?(other) ? other.title : nil, project_id: other.project_id, stage: Card::STAGE_KEYS[other.stage_number] } }
    end

    # Item da lista de subtarefas (resposta dos apelidos de passo e de set_subtask_done).
    def subtask_item(k)
      { id: k.id, title: k.title, done: k.finished?, parent_id: k.parent_id, stage: Card::STAGE_KEYS[k.stage_number],
        owner: k.owner && { id: k.owner_id, name: k.owner.name }, starts_on: k.starts_on&.iso8601, due_date: k.due_date&.iso8601 }
    end

    # Subtarefa vista do pai: feita ou não, etapa, responsável, prazo, progresso e os filhos dela.
    def child_info(k, depth = 1)
      done, total = k.progress
      h = subtask_item(k).merge(progress: { done:, total: }, from_idea_id: k.solution_id)
      h[:idea_score] = k.idea_score if k.source_idea && k.parent&.scored?
      h.merge(subtasks: depth < TREE_DEPTH ? k.children.map { child_info(it, depth + 1) } : k.children.size)
    end

    def solution_info(s)
      h = {
        id: s.id, title: s.title, in_use: s.in_use, subtask_id: s.subtask&.id,
        starts_on: s.starts_on&.iso8601, due_on: s.due_on&.iso8601,
        assignees: s.assignees.map { |u| { id: u.id, name: u.name } }
      }
      if s.card.scored?
        h.merge!(impact: s.impact, confidence: s.confidence, ease: s.ease, reach: s.reach, effort: s.effort&.to_f,
                urgency: s.urgency, risk_reduction: s.risk_reduction, moscow: s.moscow, score: s.score, decision: s.decision)
        h[:quadrant] = s.quadrant if s.card.project.scoring_method == "matrix"
      end
      h
    end

    def stats(cards)
      open = cards.reject { |c| c.finished? || c.canceled? }
      finished = cards.select(&:finished?)
      recent = 30.days.ago
      # Em andamento: subtarefas abertas de cards em Planejamento/Executando (tarefas: qualquer etapa).
      doing = open.select { |c| c.project.tasks? || c.planning? || c.executing? }.flat_map { |c| c.open_children.map { |k| [ c, k ] } }
      late = open.select { |c| late?(c) }
      graded = finished.select { |c| c.hit.present? }
      load = Hash.new(0)
      open.each { |c| load[c.owner.name] += 1 if c.owner }
      doing.each { |_, k| load[k.owner.name] += 1 if k.owner }
      {
        open: open.size,
        by_stage: Card::STAGE_KEYS.index_with { |k| cards.count { |c| c.stage == k } },
        late: late.size,
        late_tasks: late.sort_by { |c| c.due_on || today }.first(15).map { |c| brief(c).merge(due: c.due_on&.iso8601) },
        blocked_subtasks: doing.count { |_, k| k.blocked? },
        unassigned_subtasks: doing.count { |_, k| k.owner_id.nil? || k.due_on.nil? },
        ready_to_advance: open.select { |c| c.stage_number < 4 && c.missing(today).empty? && !c.project.tasks? }.map { |c| brief(c) },
        stale: open.select { |c| c.updated_at < STALE_AFTER.ago }.sort_by(&:updated_at).first(15).map { |c| brief(c).merge(updated_at: c.updated_at.iso8601) },
        unscored_ideas: open.count { |c| c.idea? && c.scored? && c.score.zero? },
        created_last_30_days: cards.count { |c| c.created_at >= recent },
        finished_last_30_days: finished.count { |c| c.updated_at >= recent },
        hit_rate: graded.any? ? (graded.count { |c| c.hit == "hit" } * 100.0 / graded.size).round : nil,
        workload: load.sort_by { |_, n| -n }.to_h
      }
    end

    def brief(c) = { id: c.id, title: c.title, project: c.project.name, stage: c.project.stage_name(c.stage_number) }
end

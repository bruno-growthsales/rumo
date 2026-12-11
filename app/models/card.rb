class Card < ApplicationRecord
  STAGE_KEYS = %w[idea planning executing measuring finished canceled].freeze
  STAGE_COLORS = %w[cinza azul dourado preto verde cinza].freeze
  HITS = %w[hit missed].freeze

  # Campos que entram no histórico, com o tipo do registro.
  # O rótulo vem das traduções (log.field.<campo>).
  TRACKED = {
    "title" => "campo", "impact" => "campo", "area_id" => "campo",
    "owner_id" => "pessoa", "exec_area_id" => "pessoa",
    "measure_start" => "prazo", "measure_end" => "prazo", "due_date" => "prazo",
    "kpi" => "meta", "goal" => "meta", "pivot" => "meta",
    "result_real" => "meta", "hit" => "meta",
    "impediments" => "acao", "delivery" => "acao",
    "evidence_data" => "meta", "learned" => "meta", "cancel_reason" => "acao"
  }.freeze

  enum :stage, { idea: 0, planning: 1, executing: 2, measuring: 3, finished: 4, canceled: 5 }, validate: true

  belongs_to :project
  belongs_to :creator, class_name: "User", optional: true
  belongs_to :owner, class_name: "User", optional: true
  belongs_to :area, optional: true
  belongs_to :exec_area, class_name: "Area", optional: true
  belongs_to :origin_card, class_name: "Card", optional: true
  has_many :solutions, -> { kept.order(:position, :id) }, dependent: :destroy
  # Removidas (ainda dá pra desfazer); saem junto quando o card é apagado.
  has_many :discarded_solutions, -> { discarded }, class_name: "Solution", dependent: :destroy
  has_many :comments, -> { order(:created_at) }, dependent: :destroy
  has_many :activity_logs, dependent: :nullify

  inertia_broadcasts_to :project

  normalizes :title, :impact, :kpi, :goal, :pivot, :result_real, with: ->(v) { v.strip }

  validates :title, presence: true
  validates :hit, inclusion: { in: HITS }, allow_blank: true
  validate :references_belong_to_project

  after_create :log_created
  after_update :log_field_changes

  scope :open, -> { where.not(stage: %i[finished canceled]) }

  def stage_number = self.class.stages.fetch(stage)
  def stage_name = project.stage_name(stage_number)
  def ice_mode = project.ice_mode

  def used_solutions = solutions.select(&:in_use)
  def open_solutions = used_solutions.reject(&:done)

  # A nota do card é a da melhor ideia.
  def score = solutions.map { |s| s.score(ice_mode) }.max || 0

  # Prazo próprio do card (modo tarefas) ou o mais próximo das soluções em uso.
  def due_on
    return due_date if due_date
    list = open_solutions.presence || used_solutions
    list.map(&:effective_due).compact.min
  end

  def progress
    parts = used_solutions.flat_map { |s| s.steps.any? ? s.steps.to_a : [ s ] }
    [ parts.count(&:done), parts.size ]
  end

  # O que falta para avançar de etapa. Cada item: { key:, ok:, field:, params: }.
  # O texto vem das traduções (req.<key>), no servidor e no cliente.
  def requirements(today = Date.current)
    # Tarefas andam livres entre as etapas.
    return [] if project.tasks?
    req = ->(key, ok, field = nil, params = {}) { { key:, ok: !!ok, field:, params: } }
    idea = [ req.("problem", title.present?, "title"), req.("impact", impact.present?, "impact"), req.("area", area_id.present?, "area_id") ]
    used = used_solutions
    case stage
    when "idea"
      # Sem ICE no projeto, a nota não é exigida.
      project.ice_enabled? ? idea + [ req.("idea_scored", score.positive?) ] : idea
    when "planning"
      [
        req.("choose_solution", used.any?),
        req.("solutions_owner_due", used.any? && used.all? { |s| s.assignees.any? && s.effective_due }),
        req.("owner", owner_id.present?, "owner_id"),
        req.("exec_area", exec_area_id.present?, "exec_area_id"),
        req.("kpi", kpi.present?, "kpi"),
        req.("goal", goal.present?, "goal"),
        req.("measure_start", measure_start.present?, "measure_start"),
        req.("measure_end", measure_end.present? && (measure_start.blank? || measure_end >= measure_start), "measure_end")
      ]
    when "executing"
      [ req.("finish_solutions", used.any? && used.all?(&:done)), req.("delivery", delivery.present?, "delivery"), req.("measure_end", measure_end.present?, "measure_end") ]
    when "measuring"
      [ req.("measure_over", measure_end.present? && today >= measure_end, nil, { date: measure_end&.iso8601 }), req.("result", result_real.present?, "result_real"), req.("hit", hit.present?, "hit") ]
    else
      []
    end
  end

  def missing(today = Date.current) = requirements(today).reject { |r| r[:ok] }

  def missing_text(today = Date.current)
    missing(today).map { |r| I18n.t("req.#{r[:key]}", date: Fmt.date(r[:params][:date])) }.to_sentence
  end

  # Avança uma etapa por vez enquanto as travas permitirem; volta direto.
  # Retorna a etapa em que o card parou.
  def move_to!(target)
    target = target.to_i
    return stage_number if canceled? || target == stage_number || !target.between?(0, 4)

    transaction do
      if target < stage_number
        change_stage!(target)
      else
        change_stage!(stage_number + 1) while stage_number < target && missing.empty?
      end
    end
    stage_number
  end

  def cancel!(reason)
    transaction do
      update!(cancel_reason: reason.to_s.strip.presence || "—")
      change_stage!(5)
    end
  end

  # Reabre como Ideia ou, no "Desfazer", na etapa de antes do cancelamento.
  def reopen!(to: 0)
    return unless canceled?
    change_stage!(to.to_i.clamp(0, 4))
  end

  # A etapa de antes vem do histórico (o último registro de ida para Cancelado).
  def stage_before_cancel
    activity_logs.where(what: "stage", to_value: self.class.stages[:canceled].to_s).reorder(seq: :desc).pick(:from_value).to_i
  end

  def participant?(user)
    owner_id == user.id || solutions.any? { |s| s.involves?(user) }
  end

  # Nova ideia ou solução, com o registro no histórico.
  def add_solution!(attrs)
    transaction do
      sol = solutions.create!(attrs.to_h.merge(position: solutions.size))
      log!(kind: "acao", what: idea? ? "idea.created" : "solution.created", to: sol.title, solution: sol)
      sol.sync_done_from_steps!
      sol
    end
  end

  def log!(kind:, what:, from: nil, to: nil, solution: nil, stage: nil)
    ActivityLog.record!(card: self, kind:, what:, from:, to:, solution:, stage:)
  end

  private
    def change_stage!(target)
      from = stage_number
      update_columns(stage: target, updated_at: Time.current)
      log!(kind: "etapa", what: "stage", from: from, to: target, stage: target)
      project.touch
    end

    def log_created
      log!(kind: "etapa", what: "created", to: stage_number, stage: stage_number)
    end

    def log_field_changes
      (saved_changes.keys & TRACKED.keys).each do |field|
        before, after = saved_changes[field].map { |v| raw(field, v) }
        next if before == after
        log!(kind: TRACKED[field], what: "field.#{field}", from: before, to: after)
      end
    end

    # Valores neutros: nomes de pessoas e áreas, datas ISO, textos como digitados.
    def raw(field, value)
      case field
      when "area_id", "exec_area_id" then Area.find_by(id: value)&.name.to_s
      when "owner_id" then User.find_by(id: value)&.name.to_s
      when "measure_start", "measure_end", "due_date" then value&.to_date&.iso8601.to_s
      else value.to_s
      end
    end

    # Área, card de origem e responsável precisam ser do mesmo projeto.
    def references_belong_to_project
      # Id que não existe conta como de fora do projeto (senão a chave estrangeira estoura no banco).
      [ [ area_id, area ], [ exec_area_id, exec_area ] ].each do |id, a|
        errors.add(:base, :area_from_other_project) if id && (a.nil? || a.project_id != project_id)
      end
      errors.add(:origin_card, :other_project) if origin_card_id && (origin_card.nil? || origin_card.project_id != project_id)
      errors.add(:owner, :not_member) if owner_id_changed? && owner_id && !project.memberships.exists?(user_id: owner_id)
    end
end

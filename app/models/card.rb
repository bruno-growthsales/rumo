class Card < ApplicationRecord
  STAGE_NAMES = [ "Ideia", "Planejamento", "Executando", "Em medição", "Finalizado", "Cancelado" ].freeze
  STAGE_COLORS = %w[cinza azul dourado preto verde cinza].freeze
  HITS = [ "Atingiu", "Não atingiu" ].freeze

  # Campos que entram no histórico: rótulo e tipo do registro.
  TRACKED = {
    "title" => [ "Problema", "campo" ], "impact" => [ "Impacto desejado", "campo" ], "area_id" => [ "Área", "campo" ],
    "owner_id" => [ "Responsável pelo card", "pessoa" ], "exec_area_id" => [ "Área que executa", "pessoa" ],
    "measure_start" => [ "Início da medição", "prazo" ], "measure_end" => [ "Fim da medição", "prazo" ],
    "kpi" => [ "KPI", "meta" ], "goal" => [ "Meta", "meta" ], "pivot" => [ "Se não bater a meta", "meta" ],
    "result_real" => [ "Resultado real", "meta" ], "hit" => [ "Atingimento", "meta" ],
    "impediments" => [ "Impedimentos", "acao" ], "delivery" => [ "Entrega realizada", "acao" ],
    "evidence_data" => [ "Evidências", "meta" ], "learned" => [ "Aprendizado", "meta" ]
  }.freeze

  enum :stage, { idea: 0, planning: 1, executing: 2, measuring: 3, finished: 4, canceled: 5 }, validate: true

  belongs_to :project
  belongs_to :creator, class_name: "User", optional: true
  belongs_to :owner, class_name: "User", optional: true
  belongs_to :area, optional: true
  belongs_to :exec_area, class_name: "Area", optional: true
  belongs_to :origin_card, class_name: "Card", optional: true
  has_many :solutions, -> { order(:position, :id) }, dependent: :destroy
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
  def stage_name = STAGE_NAMES[stage_number]
  def ice_mode = project.ice_mode

  def used_solutions = solutions.select(&:in_use)
  def open_solutions = used_solutions.reject(&:done)

  # A nota do card é a da melhor ideia.
  def score = solutions.map { |s| s.score(ice_mode) }.max || 0

  def due_on
    list = open_solutions.presence || used_solutions
    list.map(&:effective_due).compact.min
  end

  def progress
    parts = used_solutions.flat_map { |s| s.steps.any? ? s.steps.to_a : [ s ] }
    [ parts.count(&:done), parts.size ]
  end

  # O que falta para avançar de etapa: [rótulo, cumprido?, campo].
  def requirements(today = Date.current)
    idea = [ [ "problema", title.present?, "title" ], [ "impacto desejado", impact.present?, "impact" ], [ "área", area_id.present?, "area_id" ] ]
    used = used_solutions
    case stage
    when "idea"
      idea + [ [ "uma ideia com nota ICE", score.positive?, nil ] ]
    when "planning"
      [
        [ "escolher a solução que vai usar", used.any?, nil ],
        [ "responsável e prazo em cada solução em uso", used.any? && used.all? { |s| s.assignees.any? && s.effective_due }, nil ],
        [ "responsável pelo card", owner_id.present?, "owner_id" ],
        [ "área que executa", exec_area_id.present?, "exec_area_id" ],
        [ "KPI", kpi.present?, "kpi" ],
        [ "meta", goal.present?, "goal" ],
        [ "início da medição", measure_start.present?, "measure_start" ],
        [ "fim da medição", measure_end.present? && (measure_start.blank? || measure_end >= measure_start), "measure_end" ]
      ]
    when "executing"
      [ [ "concluir as soluções em uso", used.any? && used.none? { |s| !s.done }, nil ], [ "registrar a entrega", delivery.present?, "delivery" ], [ "fim da medição", measure_end.present?, "measure_end" ] ]
    when "measuring"
      [ [ "chegar ao fim da medição, em #{Fmt.date(measure_end)}", measure_end.present? && today >= measure_end, nil ], [ "resultado real", result_real.present?, "result_real" ], [ "atingimento", hit.present?, "hit" ] ]
    else
      []
    end
  end

  def missing(today = Date.current) = requirements(today).reject { |r| r[1] }.map(&:first)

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
      update!(cancel_reason: reason.to_s.strip.presence || "Sem motivo")
      change_stage!(5, note: cancel_reason)
    end
  end

  def reopen!
    return unless canceled?
    change_stage!(0)
  end

  def participant?(user)
    owner_id == user.id || solutions.any? { |s| s.involves?(user) }
  end

  def log!(kind:, what:, from: nil, to: nil, solution: nil, stage: nil)
    ActivityLog.record!(card: self, kind:, what:, from:, to:, solution:, stage:)
  end

  private
    def change_stage!(target, note: nil)
      from = stage_name
      update_columns(stage: target, updated_at: Time.current)
      to = STAGE_NAMES[target]
      log!(kind: "etapa", what: "Etapa", from:, to: note ? "#{to} (#{note})" : to, stage: target)
      project.touch
    end

    def log_created
      log!(kind: "etapa", what: "Criado em", to: stage_name, stage: stage_number)
    end

    def log_field_changes
      (saved_changes.keys & TRACKED.keys).each do |field|
        label, kind = TRACKED[field]
        before, after = saved_changes[field].map { |v| display(field, v) }
        next if before == after
        log!(kind:, what: label, from: before, to: after.presence || "vazio")
      end
    end

    def display(field, value)
      case field
      when "area_id", "exec_area_id" then Area.find_by(id: value)&.name.to_s
      when "owner_id" then User.find_by(id: value)&.name.to_s
      when "measure_start", "measure_end" then Fmt.date(value)
      else value.to_s
      end
    end

    # Área, card de origem e responsável precisam ser do mesmo projeto.
    def references_belong_to_project
      [ area, exec_area ].compact.each do |a|
        errors.add(:base, "Área de outro projeto") if a.project_id != project_id
      end
      errors.add(:origin_card, "é de outro projeto") if origin_card && origin_card.project_id != project_id
      errors.add(:owner, "não faz parte do projeto") if owner_id_changed? && owner_id && !project.memberships.exists?(user_id: owner_id)
    end
end

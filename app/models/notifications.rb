# Avisos calculados a partir do estado dos cards e do histórico recente.
class Notifications
  Item = Struct.new(:kind, :key, :project_id, :card_id, :title, :text, :sub, :at, :hot, :rank, keyword_init: true)

  def initialize(user, projects, today: Date.current)
    @user = user
    @projects = projects
    @today = today
  end

  def all
    items = @projects.flat_map { |p| for_project(p) }
    items.select! { |n| @user.preference(n.kind).bell }
    read = @user.notification_reads.where(key: items.map(&:key)).pluck(:key).to_set
    items.sort_by { |n| [ n.at.to_s, -n.rank ] }.reverse.map { |n| n.to_h.merge(seen: read.include?(n.key)) }
  end

  def deadlines = @projects.flat_map { |p| for_project(p) }.select { |n| n.kind == "prazo" }

  private
    def for_project(project)
      cards = project.cards.includes(:owner, solutions: [ :assignees, { steps: :assignees } ])
      out = []
      cards.each do |card|
        own = card.owner_id == @user.id
        next unless own || card.solutions.any? { |s| s.involves?(@user) }

        if card.executing?
          card.solutions.select(&:doing?).each do |sol|
            mine = sol.assigned_to?(@user)
            step = sol.steps.reject(&:done).select { |s| s.due_on && s.assigned_to?(@user) }.min_by(&:due_on)
            due = mine ? sol.effective_due : step&.due_on
            if due && (left = (due - @today).to_i) <= 3
              text = left.negative? ? "Atrasado há #{Fmt.plural(-left, 'dia', 'dias')}" : left.zero? ? "Vence hoje" : "Vence em #{Fmt.plural(left, 'dia', 'dias')}"
              out << Item.new(kind: "prazo", key: "p#{sol.id}-#{due}", project_id: project.id, card_id: card.id, title: mine ? sol.title : step.title,
                              text:, sub: mine ? card.title : sol.title, hot: left <= 0, rank: -left)
            end
            out << Item.new(kind: "trava", key: "t#{sol.id}", project_id: project.id, card_id: card.id, title: sol.title, text: "Travada", sub: card.title, hot: true, rank: 1) if sol.blocked
          end
          bare = own ? card.solutions.count(&:unassigned?) : 0
          out << Item.new(kind: "falta", key: "f#{card.id}-#{bare}", project_id: project.id, card_id: card.id, title: card.title, text: "#{Fmt.plural(bare, 'solução', 'soluções')} em uso sem responsável ou prazo", sub: project.name, rank: -4) if bare.positive?
        end

        if card.measuring? && own && card.measure_end && card.measure_end <= @today
          out << Item.new(kind: "medicao", key: "m#{card.id}-#{card.measure_end}", project_id: project.id, card_id: card.id, title: card.title, text: "Medição encerrada, registre o resultado", sub: project.name, hot: true, rank: 0)
        end
      end

      project.activity_logs.where(created_at: 14.days.ago..).where.not(actor_id: @user.id).includes(:card).find_each do |log|
        next unless log.card && (log.card.owner_id == @user.id || log.card.solutions.any? { |s| s.involves?(@user) })
        sub = "#{log.actor_name} · #{Fmt.date(log.created_at)}, #{log.created_at.in_time_zone.strftime('%H:%M')}"
        if log.what.start_with?("Responsável") && log.to_value.to_s.split(", ").include?(@user.name) && !log.from_value.to_s.split(", ").include?(@user.name)
          out << Item.new(kind: "resp", key: "e#{project.id}-#{log.seq}", project_id: project.id, card_id: log.card_id, title: log.card.title, text: "Você entrou como responsável", sub:, at: log.created_at.iso8601, rank: 0)
        elsif log.kind == "etapa" && log.from_value.present?
          out << Item.new(kind: "etapa", key: "e#{project.id}-#{log.seq}", project_id: project.id, card_id: log.card_id, title: log.card.title, text: "#{log.from_value} → #{log.to_value}", sub:, at: log.created_at.iso8601, rank: 0)
        end
      end
      out
    end
end

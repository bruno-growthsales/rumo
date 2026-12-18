# Avisos calculados a partir do estado dos cards, do histórico e dos comentários.
# Cada aviso traz uma chave (kind) e parâmetros; o texto é montado na tradução.
class Notifications
  Item = Struct.new(:kind, :key, :project_id, :card_id, :title, :sub, :params, :at, :actor, :hot, :rank, keyword_init: true)
  # Pendências que pedem ação ficam em "Precisa de você"; o resto é novidade.
  NEEDS = %w[prazo trava falta medicao status].freeze

  def initialize(user, projects, today: Date.current)
    @user = user
    @projects = projects
    @today = today
  end

  def all
    items = @projects.flat_map { |p| for_project(p) }
    items.select! { |n| @user.preference(n.kind).bell }
    read = @user.notification_reads.where(key: items.map(&:key)).pluck(:key).to_set
    items.sort_by { |n| [ n.at.to_s, -n.rank.to_i ] }.reverse.map { |n| n.to_h.merge(seen: read.include?(n.key), group: NEEDS.include?(n.kind) ? "need" : "news") }
  end

  def deadlines = @projects.flat_map { |p| for_project(p) }.select { |n| n.kind == "prazo" }

  private
    def item(project, card, **attrs) = Item.new(project_id: project.id, card_id: card.id, params: {}, hot: false, rank: 0, **attrs)

    def for_project(project)
      cards = project.cards.includes(:owner, :parent, { incoming_links: :from_card }, children: :owner)
      out = []
      cards.each do |card|
        own = card.owner_id == @user.id
        next unless own || card.open_children.any? { it.owner_id == @user.id }

        # Prazo e trava: do card em Executando ou da subtarefa em andamento de quem responde por ela.
        if own && doing?(card, project)
          due = card.due_on
          if due && (left = (due - @today).to_i) <= 3
            out << item(project, card, kind: "prazo", key: "p#{card.id}-#{due}", title: card.title,
                        sub: card.parent&.title || project.name, params: { days: left }, hot: left <= 0, rank: -left)
          end
          out << item(project, card, kind: "trava", key: "t#{card.id}", title: card.title, sub: card.parent&.title || project.name, hot: true, rank: 1) if card.blocked?
        end
        # Subtarefas em andamento sem responsável ou sem prazo, para quem responde pelo card.
        if own && card.executing?
          bare = card.open_children.count { it.owner_id.nil? || it.due_on.nil? }
          out << item(project, card, kind: "falta", key: "f#{card.id}-#{bare}", title: card.title, sub: project.name, params: { count: bare }, rank: -4) if bare.positive?
        end

        if card.measuring? && own && card.measure_end && card.measure_end <= @today
          out << item(project, card, kind: "medicao", key: "m#{card.id}-#{card.measure_end}", title: card.title, sub: project.name, hot: true)
        end
      end

      # Pedido de atualização de status (StatusRequest) em card que segue em Executando.
      StatusRequest.open.where(user: @user).joins(:card).where(cards: { project_id: project.id, stage: Card.stages[:executing] }).includes(:card).find_each do |r|
        out << item(project, r.card, kind: "status", key: "s#{r.id}", title: r.card.title, sub: project.name, at: r.created_at.iso8601, rank: -1)
      end

      recent = 14.days.ago
      project.activity_logs.where(created_at: recent..).where.not(actor_id: @user.id).includes(:card).find_each do |log|
        next unless log.card && (log.card.owner_id == @user.id || log.card.children.any? { it.owner_id == @user.id })
        base = { project_id: project.id, card_id: log.card_id, title: log.card.title, sub: project.name, at: log.created_at.iso8601, actor: log.actor_name, hot: false, rank: 0 }
        if log.what.in?(%w[field.owner_id solution.assignees]) && names(log.to_value).include?(@user.name) && !names(log.from_value).include?(@user.name)
          out << Item.new(kind: "resp", key: "e#{project.id}-#{log.seq}", params: {}, **base)
        elsif log.what == "stage" && log.from_value.present?
          out << Item.new(kind: "etapa", key: "e#{project.id}-#{log.seq}", params: { from: log.from_value.to_i, to: log.to_value.to_i }, **base)
        end
      end

      Comment.joins(:card).where(cards: { project_id: project.id }).where(created_at: recent..).where.not(user_id: @user.id)
             .where("? = ANY(mentioned_user_ids)", @user.id).includes(:card, :user).find_each do |c|
        out << Item.new(kind: "mencao", key: "c#{c.id}", project_id: project.id, card_id: c.card_id, title: c.card.title, sub: c.body.truncate(80),
                        params: {}, at: c.created_at.iso8601, actor: c.user.name, hot: false, rank: 0)
      end
      out
    end

    def names(value) = value.to_s.split(", ")

    # Em andamento: card em Executando ou subtarefa aberta de um card em Executando
    # (no fluxo de tarefas, qualquer subtarefa aberta).
    def doing?(card, project)
      return false if card.finished? || card.canceled?
      card.executing? || (!!card.parent && (card.parent.executing? || project.tasks?))
    end
end

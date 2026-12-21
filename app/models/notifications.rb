# Avisos calculados a partir do estado dos cards, do histórico e dos comentários.
# Cada aviso traz uma chave (kind) e parâmetros; o texto é montado na tradução.
#
# As consultas valem para todos os projetos de uma vez: o número delas não cresce com
# a quantidade de projetos nem de cards. Notifications.cached guarda a lista da pessoa
# até algo que ela usa mudar (ver #stamp); preferências e leituras ficam fora do cache.
class Notifications
  Item = Struct.new(:kind, :key, :project_id, :card_id, :title, :sub, :params, :at, :actor, :hot, :rank, keyword_init: true)
  # Pendências que pedem ação ficam em "Precisa de você"; o resto é novidade.
  NEEDS = %w[prazo trava falta medicao status].freeze
  # Novidades (histórico e menções) dos últimos dias.
  RECENT_DAYS = 14

  def self.cached(user, projects, today: Date.current) = new(user, projects, today:, cache: true)

  def initialize(user, projects, today: Date.current, cache: false)
    @user = user
    @projects = projects.to_a
    @today = today
    @cache = cache
  end

  # Lista do sino, da mais recente para a mais antiga, com o que a pessoa já leu.
  def all
    list = listed.select { |n| @user.preference(n[:kind]).bell }
    read = @user.notification_reads.where(key: list.map { it[:key] }).pluck(:key).to_set
    list.map { |n| n.merge(seen: read.include?(n[:key])) }
  end

  def unread_count = all.count { !it[:seen] }

  def deadlines = items.select { |n| n.kind == "prazo" }

  private
    def listed
      return build unless @cache
      Rails.cache.fetch([ "notifications", @user.id, @user.updated_at.to_f, @today.iso8601, ids, stamp ], expires_in: 1.day) { build }
    end

    def build = items.sort_by { |n| [ n.at.to_s, -n.rank.to_i ] }.reverse.map { |n| n.to_h.merge(group: NEEDS.include?(n.kind) ? "need" : "news") }

    def ids = @ids ||= @projects.map(&:id).sort

    # Uma consulta só: muda quando muda algo que entra nos avisos. Cards (estado, prazos,
    # subtarefas; comentários e ideias tocam o card), ligações que travam (inclusive com
    # a predecessora em outro projeto), histórico (seq só cresce), pedidos de status e
    # nome dos projetos. A contagem pega o que foi apagado.
    def stamp
      return "none" if ids.empty?
      sql = <<~SQL.squish
        SELECT concat_ws('/',
          (SELECT concat(count(*), '-', max(updated_at)) FROM cards WHERE project_id IN (:ids)),
          (SELECT concat(count(*), '-', max(l.updated_at), '-', max(f.updated_at)) FROM card_links l
             JOIN cards t ON t.id = l.to_card_id JOIN cards f ON f.id = l.from_card_id WHERE t.project_id IN (:ids)),
          (SELECT sum((SELECT max(seq) FROM activity_logs a WHERE a.project_id = p.id)) FROM unnest(ARRAY[:ids]::bigint[]) AS p(id)),
          (SELECT concat(count(*), '-', max(updated_at)) FROM status_requests WHERE user_id = :user),
          (SELECT max(updated_at) FROM projects WHERE id IN (:ids)))
      SQL
      ActiveRecord::Base.connection.select_value(ActiveRecord::Base.sanitize_sql([ sql, { ids:, user: @user.id } ]))
    end

    def items
      @items ||= ids.empty? ? [] : cards_items + status_items + log_items + mention_items
    end

    def project(id) = (@by_id ||= @projects.index_by(&:id))[id]
    def since = @since ||= (@today - RECENT_DAYS).beginning_of_day

    def item(card, **attrs) = Item.new(project_id: card.project_id, card_id: card.id, params: {}, hot: false, rank: 0, **attrs)

    # Só os cards da pessoa ou com subtarefa dela (o resto nunca vira aviso).
    def cards_items
      mine = Card.where(owner_id: @user.id).where.not(parent_id: nil).select(:parent_id)
      cards = Card.where(project_id: ids).where(owner_id: @user.id).or(Card.where(project_id: ids, id: mine))
                  .includes(:parent, { incoming_links: :from_card }, children: :children)
      cards.flat_map { |card| card_items(card, project(card.project_id)) }
    end

    def card_items(card, project)
      own = card.owner_id == @user.id
      return [] unless own || card.open_children.any? { it.owner_id == @user.id }
      out = []
      # Prazo e trava: do card em Executando ou da subtarefa em andamento de quem responde por ela.
      if own && doing?(card, project)
        due = card.due_on
        if due && (left = (due - @today).to_i) <= 3
          out << item(card, kind: "prazo", key: "p#{card.id}-#{due}", title: card.title,
                            sub: card.parent&.title || project.name, params: { days: left }, hot: left <= 0, rank: -left)
        end
        out << item(card, kind: "trava", key: "t#{card.id}", title: card.title, sub: card.parent&.title || project.name, hot: true, rank: 1) if card.blocked?
      end
      # Subtarefas em andamento sem responsável ou sem prazo, para quem responde pelo card.
      if own && card.executing?
        bare = card.open_children.count { it.owner_id.nil? || it.due_on.nil? }
        out << item(card, kind: "falta", key: "f#{card.id}-#{bare}", title: card.title, sub: project.name, params: { count: bare }, rank: -4) if bare.positive?
      end
      if card.measuring? && own && card.measure_end && card.measure_end <= @today
        out << item(card, kind: "medicao", key: "m#{card.id}-#{card.measure_end}", title: card.title, sub: project.name, hot: true)
      end
      out
    end

    # Pedido de atualização de status (StatusRequest) em card que segue em Executando.
    def status_items
      StatusRequest.open.where(user: @user).joins(:card).where(cards: { project_id: ids, stage: Card.stages[:executing] }).includes(:card).map do |r|
        item(r.card, kind: "status", key: "s#{r.id}", title: r.card.title, sub: project(r.card.project_id).name, at: r.created_at.iso8601, rank: -1)
      end
    end

    # Novidades do histórico: virou responsável ou o card mudou de etapa.
    def log_items
      logs = ActivityLog.where(project_id: ids, created_at: since.., what: %w[field.owner_id solution.assignees stage])
                        .where.not(actor_id: @user.id).includes(card: :children).order(:id)
      logs.filter_map do |log|
        next unless log.card && (log.card.owner_id == @user.id || log.card.children.any? { it.owner_id == @user.id })
        base = { project_id: log.project_id, card_id: log.card_id, title: log.card.title, sub: project(log.project_id).name, at: log.created_at.iso8601, actor: log.actor_name, hot: false, rank: 0 }
        if log.what.in?(%w[field.owner_id solution.assignees]) && names(log.to_value).include?(@user.name) && !names(log.from_value).include?(@user.name)
          Item.new(kind: "resp", key: "e#{log.project_id}-#{log.seq}", params: {}, **base)
        elsif log.what == "stage" && log.from_value.present?
          Item.new(kind: "etapa", key: "e#{log.project_id}-#{log.seq}", params: { from: log.from_value.to_i, to: log.to_value.to_i }, **base)
        end
      end
    end

    def mention_items
      Comment.joins(:card).where(cards: { project_id: ids }).where(created_at: since..).where.not(user_id: @user.id)
             .where("? = ANY(mentioned_user_ids)", @user.id).includes(:card, :user).map do |c|
        Item.new(kind: "mencao", key: "c#{c.id}", project_id: c.card.project_id, card_id: c.card_id, title: c.card.title, sub: c.body.truncate(80),
                 params: {}, at: c.created_at.iso8601, actor: c.user.name, hot: false, rank: 0)
      end
    end

    def names(value) = value.to_s.split(", ")

    # Em andamento: card em Executando ou subtarefa aberta de um card em Executando
    # (no fluxo de tarefas, qualquer subtarefa aberta).
    def doing?(card, project)
      return false if card.finished? || card.canceled?
      card.executing? || (!!card.parent && (card.parent.executing? || project.tasks?))
    end
end

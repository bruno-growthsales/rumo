# Cronograma (Gantt) de um ou mais projetos: datas dos cards, dependências de bloqueio,
# conflitos com as datas mais cedo (Card#earliest_dates) e o caminho crítico.
# Só calcula; nada muda aqui. Usado pela aba Cronograma e pelo MCP (get_gantt).
class Gantt
  attr_reader :cards, :today

  def initialize(cards, today: Date.current)
    # Ligações e datas das predecessoras carregadas de uma vez (Card.with_dependencies).
    @cards = Card.with_dependencies(cards).reject(&:canceled?)
    @today = today
  end

  # Início e fim de um card com data; só uma das datas conta como um dia.
  def self.span(card) = [ card.starts_on || card.due_date, card.due_date || card.starts_on ]

  def dated = @dated ||= cards.select { it.starts_on || it.due_date }
  def ids = @ids ||= cards.map(&:id).to_set

  # Bloqueios entre cards da tela (os de fora não têm barra para ligar).
  def links
    @links ||= cards.flat_map(&:incoming_links).select { it.blocks? && ids.include?(it.from_card_id) }.sort_by(&:id)
  end

  # Cards cujo início vem antes do que as dependências permitem: {id => datas mais cedo}.
  def conflicts
    @conflicts ||= begin
      memo = {}
      dated.each_with_object({}) do |c, out|
        early = c.earliest_dates(memo)
        out[c.id] = early if early&.dig(:conflict)
      end
    end
  end

  # Caminho crítico (CPM) sobre os bloqueios fim → início com folga. A duração vem das datas
  # do card; o início mais cedo é o próprio início ou o fim da predecessora + 1 + folga.
  # Crítico é quem não tem folga até o fim do cronograma.
  def critical_ids = schedule[:critical]

  # Último dia do cronograma pelo cálculo (nil sem cards com data).
  def finish = schedule[:finish]

  def to_h
    {
      today: today.iso8601, finish: finish&.iso8601,
      critical_path: critical_ids,
      tasks: cards.map { task(it) },
      dependencies: links.map { { id: it.id, from: it.from_card_id, to: it.to_card_id, type: it.dependency, lag_days: it.lag_days } },
      conflicts: conflicts.map { |id, e| { id:, starts_on: e[:starts_on].iso8601, due_date: e[:due_date].iso8601 } }
    }
  end

  # O que a tela precisa além dos cards (que já vêm com datas e ligações).
  def to_client
    { critical: critical_ids, finish: finish&.iso8601, conflicts: conflicts.to_h { |id, e| [ id, { startsOn: e[:starts_on].iso8601, dueDate: e[:due_date].iso8601 } ] } }
  end

  private
    def task(c)
      starts, due = c.starts_on, c.due_date
      {
        id: c.id, title: c.title, project_id: c.project_id, parent_id: c.parent_id, stage: c.stage_number,
        starts_on: starts&.iso8601, due_date: due&.iso8601,
        late: !!due && due < today && !c.finished?, critical: critical_ids.include?(c.id),
        earliest: conflicts[c.id]&.then { |e| { starts_on: e[:starts_on].iso8601, due_date: e[:due_date].iso8601 } }
      }
    end

    def schedule
      @schedule ||= begin
        nodes = dated.index_by(&:id)
        edges = links.select { it.dependency == "fs" && nodes.key?(it.from_card_id) && nodes.key?(it.to_card_id) }
        preds = edges.group_by(&:to_card_id)
        succs = edges.group_by(&:from_card_id)
        order = topological(nodes.keys, edges)
        dur = order.to_h { |id| s, f = self.class.span(nodes[id]); [ id, (f - s).to_i ] }
        es, ef = {}, {}
        order.each do |id|
          es[id] = ([ self.class.span(nodes[id]).first ] + preds.fetch(id, []).map { ef[it.from_card_id] + 1 + it.lag_days }).max
          ef[id] = es[id] + dur[id]
        end
        finish = ef.values.max
        ls = {}
        order.reverse_each do |id|
          lf = (succs.fetch(id, []).map { ls[it.to_card_id] - 1 - it.lag_days } + [ finish ]).min
          ls[id] = lf - dur[id]
        end
        { finish:, critical: order.select { ls[it] == es[it] }.sort_by { [ es[it], it ] } }
      end
    end

    # Ordem de Kahn: predecessoras antes. Bloqueios não formam ciclo (CardLink confere).
    def topological(ids, edges)
      indegree = ids.index_with(0)
      edges.each { indegree[it.to_card_id] += 1 }
      queue = ids.select { indegree[it].zero? }.sort
      out = []
      while (id = queue.shift)
        out << id
        edges.each do |e|
          next unless e.from_card_id == id
          indegree[e.to_card_id] -= 1
          queue << e.to_card_id if indegree[e.to_card_id].zero?
        end
      end
      out
    end
end

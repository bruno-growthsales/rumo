# Tempo tirado do histórico, sem ninguém ligar cronômetro. Só lê: o ActivityLog continua intacto.
#
# Cada card vira uma linha do tempo de etapas: começa no registro "created" (etapa inicial) e
# cada registro "stage" fecha a etapa anterior e abre a nova. Voltar etapa abre outro trecho
# (o tempo soma); Finalizado e Cancelado encerram a contagem; reabrir começa um trecho novo.
# - Tempo por etapa: soma dos trechos de Ideia, Planejamento, Executando e Em medição,
#   recortados no período.
# - Lead time: da criação até a última entrada em Finalizado (cards finalizados no período).
# - Cycle time: da primeira entrada em Executando (ou Em medição, se pulou) até Finalizado.
# - Parado: card aberto sem registro no histórico, comentário nem tempo lançado há X dias.
# - Por pessoa: os trechos em Executando dos cards em que ela é responsável (pelo card ou por
#   uma subtarefa). Quem só responde por subtarefas para de contar quando todas as dela
#   ficam finalizadas (registro de etapa para Finalizado na subtarefa). Cards em paralelo somam.
# O cronômetro (TimeEntry) entra à parte, em horas lançadas, e serve para o estimado x real.
class TimeReport
  STAGES = [ 0, 1, 2, 3 ].freeze
  EXECUTING = 2
  STALE_DAYS = 14
  DEFAULT_DAYS = 90
  LOG_KINDS = %w[created stage].freeze
  DAY = 86_400.0

  attr_reader :from, :to, :now, :stale_days

  # from/to: datas do período (padrão: últimos 90 dias). person_id: só os cards da pessoa.
  def initialize(projects, from: nil, to: nil, person_id: nil, stale_days: STALE_DAYS, now: Time.current)
    @projects = Array(projects)
    @now = now
    @to = to ? [ to.to_date.end_of_day, now ].min : now
    @from = from ? from.to_date.beginning_of_day : (@to - DEFAULT_DAYS.days).beginning_of_day
    @person_id = person_id.presence&.to_i
    @stale_days = (stale_days.presence || STALE_DAYS).to_i.clamp(1, 365)
  end

  # Uma linha por card (segundos), já filtrada pela pessoa, se houver.
  def rows
    @rows ||= cards.map { |c| row(c) }.select { |r| @person_id.nil? || r[:people].key?(@person_id) }
  end

  # Para o BI: o cliente soma as linhas dos cards que passam pelos filtros da tela.
  def to_client
    {
      from: from.to_date.iso8601, to: to.to_date.iso8601, staleDays: stale_days,
      rows: rows.map do |r|
        {
          id: r[:card].id, stageDays: r[:stages].map { days(it) }, leadDays: days(r[:lead]), cycleDays: days(r[:cycle]),
          idleDays: r[:idle], trackedHours: hours(r[:tracked]), totalHours: hours(r[:tracked_total]),
          estimateHours: r[:card].estimate_hours&.to_f,
          people: r[:people].map { |id, p| { id:, execDays: days(p[:exec]), trackedHours: hours(p[:tracked]) } }
        }
      end
    }
  end

  # Resumo para o MCP: médias por etapa (o gargalo é a maior), lead/cycle, parados,
  # pessoas e estimado x real. Etapas, lead e cycle contam só os cards de cima: subtarefa
  # (item da lista, marcado direto) não passa pelas etapas e distorceria o gargalo.
  def summary
    tops = rows.reject { it[:card].parent_id }
    stages = STAGES.map do |n|
      vals = tops.map { it[:stages][n] }.select(&:positive?)
      { stage: n, key: Card::STAGE_KEYS[n], avg_days: days(avg(vals)), median_days: days(median(vals)), cards: vals.size }
    end
    slowest = stages.select { it[:avg_days] }.max_by { it[:avg_days] }
    {
      period: { from: from.to_date.iso8601, to: to.to_date.iso8601 },
      stages:,
      bottleneck: slowest&.slice(:stage, :key, :avg_days),
      lead_time: stat(tops.filter_map { it[:lead] }),
      cycle_time: stat(tops.filter_map { it[:cycle] }),
      stale_after_days: stale_days,
      stale: stale.first(30),
      people: people,
      estimates: estimates.first(30)
    }
  end

  def stale
    rows.select { it[:idle] && it[:idle] >= stale_days }.sort_by { -it[:idle] }.map do |r|
      c = r[:card]
      { id: c.id, title: c.title, project: c.project.name, stage: Card::STAGE_KEYS[c.stage_number], idle_days: r[:idle] }
    end
  end

  def people
    total = Hash.new { |h, k| h[k] = { exec: 0, tracked: 0, cards: 0 } }
    rows.each do |r|
      r[:people].each do |id, p|
        next if @person_id && id != @person_id
        total[id][:exec] += p[:exec]
        total[id][:tracked] += p[:tracked]
        total[id][:cards] += 1
      end
    end
    names = User.where(id: total.keys).pluck(:id, :name).to_h
    total.map { |id, t| { id:, name: names[id], executing_days: days(t[:exec]), tracked_hours: hours(t[:tracked]), cards: t[:cards] } }
         .sort_by { -(it[:executing_days] || 0) }
  end

  # Cards com estimativa: horas estimadas x lançadas (todas, não só as do período).
  def estimates
    rows.select { it[:card].estimate_hours }.map do |r|
      c = r[:card]
      real = hours(r[:tracked_total]) || 0
      { id: c.id, title: c.title, stage: Card::STAGE_KEYS[c.stage_number], estimate_hours: c.estimate_hours.to_f, tracked_hours: real,
        executing_days: days(r[:stages][EXECUTING]), deviation_pct: c.estimate_hours.positive? ? ((real - c.estimate_hours.to_f) * 100 / c.estimate_hours.to_f).round : nil }
    end.sort_by { -(it[:deviation_pct]&.abs || 0) }
  end

  private
    def ids = @ids ||= @projects.map { it.is_a?(Project) ? it.id : it.to_i }

    def cards
      @cards ||= Card.where(project_id: ids).includes(:project, :children).order(:id).to_a
    end

    # Uma consulta para os registros que contam tempo: [card, solução, what, de, para, quando].
    def logs
      @logs ||= ActivityLog.where(project_id: ids, what: LOG_KINDS).order(:project_id, :seq)
                           .pluck(:card_id, :solution_id, :what, :from_value, :to_value, :created_at)
                           .group_by(&:first)
    end

    def entries = @entries ||= TimeEntry.where(card_id: cards.map(&:id)).pluck(:card_id, :user_id, :started_at, :ended_at).group_by(&:first)

    # Última atividade de cada card: histórico, comentários e tempo lançado (cronômetro aberto = agora).
    def last_activity
      @last_activity ||= begin
        seen = ActivityLog.where(project_id: ids).where.not(card_id: nil).group(:card_id).maximum(:created_at)
        Comment.where(card_id: cards.map(&:id)).group(:card_id).maximum(:created_at).each { |id, at| seen[id] = [ seen[id], at ].compact.max }
        entries.each_value { |list| list.each { |id, _, a, b| seen[id] = [ seen[id], b || now, a ].compact.max } }
        seen
      end
    end

    def row(c)
      segs = segments(c)
      finished_at = c.finished? ? segs.last&.dig(1) : nil
      counts = finished_at && finished_at.between?(from, to)
      started = segs.find { |s, _, _| s == EXECUTING || s == 3 }&.dig(1)
      {
        card: c,
        stages: STAGES.map { |n| clipped(segs.select { it[0] == n }) },
        lead: counts ? finished_at - (created_at(c)) : nil,
        cycle: counts && started && started <= finished_at ? finished_at - started : nil,
        idle: c.stage_number < 4 ? ((now - (last_activity[c.id] || c.created_at)) / DAY).floor : nil,
        tracked: entry_seconds(entries[c.id], clip: true),
        tracked_total: entry_seconds(entries[c.id], clip: false),
        people: people_of(c, segs)
      }
    end

    def created_at(c) = Array(logs[c.id]).find { it[2] == "created" }&.last || c.created_at

    # Trechos [etapa, início, fim] do card, na ordem do histórico.
    def segments(c)
      list = Array(logs[c.id])
      created = list.find { it[2] == "created" }
      changes = list.select { it[2] == "stage" }
      # Sem o registro de criação (dados antigos): a etapa de antes da primeira mudança.
      stage = created ? created[4].to_i : (changes.first&.dig(3) || c.stage_number).to_i
      at = created_at(c)
      segs = []
      changes.each do |_, _, _, _, to_value, when_at|
        segs << [ stage, at, when_at ]
        stage = to_value.to_i
        at = when_at
      end
      segs << [ stage, at, now ]
      segs
    end

    # Soma dos trechos dentro do período.
    def clipped(segs) = segs.sum { |_, a, b| overlap(a, b) }

    def overlap(a, b) = [ [ b, to ].min - [ a, from ].max, 0 ].max

    def entry_seconds(list, clip:)
      Array(list).sum { |_, _, a, b| clip ? overlap(a, b || now) : (b || now) - a }
    end

    # Pessoa => { exec:, tracked: } (segundos no período).
    def people_of(c, segs)
      exec = segs.select { it[0] == EXECUTING }
      result = {}
      responsible(c).each do |id, until_at|
        windows = until_at ? exec.filter_map { |s, a, b| [ s, a, [ b, until_at ].min ] if a < until_at } : exec
        result[id] = { exec: clipped(windows), tracked: 0 }
      end
      Array(entries[c.id]).group_by { it[1] }.each do |id, list|
        (result[id] ||= { exec: 0, tracked: 0 })[:tracked] = entry_seconds(list, clip: true)
      end
      result
    end

    # Responsáveis => até quando contam (nil = enquanto o card estiver em Executando).
    def responsible(c)
      by_person = c.live_children.select(&:owner_id).group_by(&:owner_id)
      list = by_person.to_h { |id, kids| [ id, kids.all?(&:finished?) ? kids.map { finished_at(it) }.compact.max : nil ] }
      list[c.owner_id] = nil if c.owner_id
      list
    end

    # Quando a subtarefa foi finalizada pela última vez (registro de etapa para Finalizado).
    def finished_at(card) = Array(logs[card.id]).reverse.find { it[2] == "stage" && it[4] == Card.stages[:finished].to_s }&.last

    def avg(vals) = vals.any? ? vals.sum / vals.size : nil

    def median(vals)
      return nil if vals.empty?
      sorted = vals.sort
      mid = sorted.size / 2
      sorted.size.odd? ? sorted[mid] : (sorted[mid - 1] + sorted[mid]) / 2.0
    end

    def stat(vals) = { avg_days: days(avg(vals)), median_days: days(median(vals)), cards: vals.size }

    def days(seconds) = seconds && (seconds / DAY).round(1)

    def hours(seconds) = seconds && (seconds / 3600.0).round(2)
end

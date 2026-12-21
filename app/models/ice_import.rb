require "csv"

# Lê uma planilha de ideias (CSV). Colunas reconhecidas, em qualquer um dos três idiomas:
# problema | área | impacto desejado | ideia | impacto | confiança | facilidade | evidência,
# e os campos dos outros métodos de priorização: alcance | esforço | urgência |
# redução de risco | moscow. Linhas com o mesmo problema viram ideias do mesmo card.
#
# Planilha bagunçada: preview mostra o mapeamento coluna → campo. Quando algum cabeçalho não
# bate e a IA está liberada (Permission#can_use_ai?), a IA propõe o mapeamento; a pessoa confere
# e ajusta antes de importar (call com mapping:). Nada é gravado na prévia.
class IceImport
  Result = Struct.new(:cards, :ideas, :errors)

  HEADERS = {
    problem: %w[problema problem], area: %w[area área], desired: [ "impacto desejado", "desired impact", "impacto deseado" ],
    idea: %w[ideia idea], impact: %w[impacto impact], confidence: %w[confianca confiança confidence confianza],
    ease: %w[facilidade ease facilidad], evidence: %w[evidencia evidência evidence],
    reach: %w[alcance reach], effort: %w[esforco esforço effort esfuerzo], urgency: %w[urgencia urgência urgency],
    risk_reduction: [ "reducao de risco", "redução de risco", "risk reduction", "reduccion de riesgo", "reducción de riesgo" ],
    moscow: %w[moscow]
  }.freeze
  FIELDS = HEADERS.keys.freeze
  REQUIRED = %i[problem idea].freeze
  ICE = %i[impact confidence ease].freeze
  SAMPLE = 5

  # O que a IA recebe para entender cada campo (em inglês, a língua do prompt).
  AI_FIELDS = {
    problem: "problem or card title (required; rows with the same problem are grouped)", area: "area or team",
    desired: "desired impact or goal of the problem", idea: "idea or solution title (required)",
    impact: "impact score 1-10", confidence: "confidence score 1-10", ease: "ease score 1-10",
    evidence: "evidence or source of the idea", reach: "RICE reach (people or events per period)",
    effort: "effort (person-months or similar)", urgency: "WSJF time criticality / urgency 1-10",
    risk_reduction: "WSJF risk reduction / opportunity enablement 1-10", moscow: "MoSCoW category (must, should, could, wont)"
  }.freeze

  def self.template
    keys = %i[problem area desired idea impact confidence ease evidence]
    CSV.generate { |csv| csv << keys.map { |k| I18n.t("import.headers.#{k}") } }
  end

  def initialize(project, user)
    @project = project
    @user = user
  end

  # Prévia para conferir: cabeçalhos, primeiras linhas e o mapeamento proposto (field => cabeçalho).
  def preview(text)
    rows = parse(text)
    headers = rows.headers.compact
    map = column_map(headers).compact
    source = "auto"
    ai_error = nil
    if ai? && (headers - map.values).any?
      begin
        proposed = propose_with_ai(headers, rows.first(3))
        # O que bateu pelo nome continua; a IA completa o resto.
        map = proposed.merge(map)
        source = "ai"
      rescue Ai::OverBudget
        ai_error = "over_budget"
      rescue Ai::Error
        ai_error = "failed"
      end
    end
    { headers:, sample: rows.first(SAMPLE).map { |r| headers.map { |h| r[h].to_s } }, rows: rows.size,
      mapping: map.transform_keys(&:to_s), fields: FIELDS, required: REQUIRED, source:, aiError: ai_error, aiAvailable: ai? }
  end

  # mapping: { "problem" => "Cabeçalho", ... } conferido na prévia. Sem ele, só pelo nome.
  def call(text, mapping: nil)
    rows = parse(text)
    map = mapping ? sanitize(mapping, rows.headers.compact) : column_map(rows.headers)
    result = Result.new(0, 0, [])
    return result.tap { |r| r.errors << "#{I18n.t('import.headers.problem')}/#{I18n.t('import.headers.idea')}" } unless map[:problem] && map[:idea]

    Current.via = "import"
    Card.transaction do
      cards = {}
      rows.each.with_index(2) do |row, line|
        value = ->(k) { map[k] ? row[map[k]].to_s.strip : "" }
        title = value.(:problem)
        idea = value.(:idea)
        next if title.blank? && idea.blank?
        next result.errors << line if title.blank? || idea.blank?

        card = cards[title.downcase] ||= begin
          result.cards += 1
          @project.cards.create!(title:, impact: value.(:desired).presence, area: area_for(value.(:area)), creator: @user)
        end
        sol = card.solutions.create!(title: idea, evidence: value.(:evidence).presence, **scores(value))
        card.log!(kind: "acao", what: "idea.created", to: sol.title, solution: sol)
        result.ideas += 1
      end
      raise ActiveRecord::Rollback if result.errors.any?
    end
    result
  end

  private
    def ai? = Permission.new(@user, @project).can_use_ai?

    def parse(text)
      text = text.to_s.dup.force_encoding("UTF-8").delete_prefix("﻿")
      sep = text.lines.first.to_s.count(";") > text.lines.first.to_s.count(",") ? ";" : ","
      CSV.parse(text, headers: true, col_sep: sep)
    end

    def norm(h) = h.to_s.strip.downcase.unicode_normalize(:nfd).gsub(/\p{Mn}/, "")

    def column_map(headers)
      HEADERS.transform_values do |names|
        wanted = names.map { |n| norm(n) }
        headers.find { |h| wanted.include?(norm(h)) }
      end
    end

    # Só campos conhecidos e cabeçalhos que existem na planilha.
    def sanitize(mapping, headers)
      mapping.to_h.to_h { |k, v| [ k.to_s.to_sym, v.to_s ] }.select { |k, v| FIELDS.include?(k) && headers.include?(v) }
    end

    # Notas da ideia: ICE vazio vira 0 (como antes); os outros métodos ficam vazios.
    def scores(value)
      ice = ICE.index_with { |k| value.(k).to_i.clamp(0, 10) }
      wsjf = %i[urgency risk_reduction].index_with { |k| value.(k).presence&.to_i&.clamp(0, 10) }
      effort = value.(:effort).tr(",", ".").to_d.round(2) if value.(:effort).present?
      reach = value.(:reach).delete("^0-9").presence&.to_i
      moscow = value.(:moscow).downcase.delete("'’").split(/[\s-]/).first
      ice.merge(wsjf, reach:, effort: (effort if effort&.positive?), moscow: (moscow if Prioritization::MOSCOW.key?(moscow)))
    end

    def propose_with_ai(headers, sample)
      fields = AI_FIELDS.map { |k, d| "- #{k}: #{d}" }.join("\n")
      prompt = <<~PROMPT
        Map the columns of this spreadsheet to the fields below. Each column maps to at most one field.
        Leave a field out when no column fits. Reply only with a JSON object {"field": "exact column name"}.

        Fields:
        #{fields}

        Columns: #{headers.to_json}
        Sample rows: #{sample.map { |r| headers.to_h { |h| [ h, r[h].to_s.first(80) ] } }.to_json}
      PROMPT
      reply = Ai.chat(task: :import_mapping, project: @project, user: @user, prompt:,
                      system: "You help import spreadsheets into a prioritization tool. You answer with JSON only.")
      json = JSON.parse(reply.content[/\{.*\}/m].to_s) rescue {}
      sanitize(json, headers)
    end

    def area_for(name)
      return if name.blank?
      @project.areas.find_or_create_by!(name: name.strip) { |a| a.position = @project.areas.maximum(:position).to_i + 1 }
    end
end

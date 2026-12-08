require "csv"

# Lê uma planilha ICE (CSV). Colunas aceitas, em qualquer um dos três idiomas:
# problema | área | impacto desejado | ideia | impacto | confiança | facilidade | evidência
# Linhas com o mesmo problema viram ideias do mesmo card (etapa Ideia).
class IceImport
  Result = Struct.new(:cards, :ideas, :errors)

  HEADERS = {
    problem: %w[problema problem], area: %w[area área], desired: [ "impacto desejado", "desired impact", "impacto deseado" ],
    idea: %w[ideia idea], impact: %w[impacto impact], confidence: %w[confianca confiança confidence confianza],
    ease: %w[facilidade ease facilidad], evidence: %w[evidencia evidência evidence]
  }.freeze

  def self.template
    keys = %i[problem area desired idea impact confidence ease evidence]
    CSV.generate { |csv| csv << keys.map { |k| I18n.t("import.headers.#{k}") } }
  end

  def initialize(project, user)
    @project = project
    @user = user
  end

  def call(text)
    text = text.to_s.dup.force_encoding("UTF-8").delete_prefix("﻿")
    sep = text.lines.first.to_s.count(";") > text.lines.first.to_s.count(",") ? ";" : ","
    rows = CSV.parse(text, headers: true, col_sep: sep)
    map = column_map(rows.headers)
    result = Result.new(0, 0, [])
    return result.tap { |r| r.errors << "#{I18n.t('import.headers.problem')}/#{I18n.t('import.headers.idea')}" } unless map[:problem] && map[:idea]

    Current.via = "import"
    Card.transaction do
      cards = {}
      rows.each.with_index(2) do |row, line|
        title = row[map[:problem]].to_s.strip
        idea = row[map[:idea]].to_s.strip
        next if title.blank? && idea.blank?
        next result.errors << line if title.blank? || idea.blank?

        card = cards[title.downcase] ||= begin
          result.cards += 1
          area = area_for(row[map[:area]]) if map[:area]
          @project.cards.create!(title:, impact: (row[map[:desired]] if map[:desired]), area:, creator: @user)
        end
        ice = %i[impact confidence ease].map { |k| map[k] ? row[map[k]].to_i.clamp(0, 10) : 0 }
        sol = card.solutions.create!(title: idea, impact: ice[0], confidence: ice[1], ease: ice[2], evidence: (row[map[:evidence]] if map[:evidence]))
        card.log!(kind: "acao", what: "idea.created", to: sol.title, solution: sol)
        result.ideas += 1
      end
      raise ActiveRecord::Rollback if result.errors.any?
    end
    result
  end

  private
    def column_map(headers)
      norm = ->(h) { h.to_s.strip.downcase.unicode_normalize(:nfd).gsub(/\p{Mn}/, "") }
      HEADERS.transform_values do |names|
        wanted = names.map { |n| norm.(n) }
        headers.find { |h| wanted.include?(norm.(h)) }
      end
    end

    def area_for(name)
      return if name.blank?
      @project.areas.find_or_create_by!(name: name.strip) { |a| a.position = @project.areas.maximum(:position).to_i + 1 }
    end
end

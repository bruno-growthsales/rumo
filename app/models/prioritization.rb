# Métodos de priorização do projeto. Cada um dá a nota, a decisão e o valor neutro do
# histórico a partir dos campos da ideia (values: impact, confidence, ease, reach, effort).
# Decisões são chaves (start, wait, skip, none); o texto vem das traduções.
#
# - ice: Impacto, Confiança e Facilidade de 1 a 10 (modos media e produto). Ver Ice.
# - rice: Alcance × Impacto × Confiança (lida como %) ÷ Esforço. A decisão vem da posição
#   da nota no projeto (cuts): terço de cima começar, meio esperar, de baixo descartar.
# - matrix: Impacto × Facilidade com corte em 6 (quadrantes). Confiança não entra.
module Prioritization
  METHODS = %w[none ice rice matrix].freeze
  # Métodos que dão nota (none desliga).
  SCORED = (METHODS - %w[none]).freeze
  # Corte da matriz: de 6 para cima é alto.
  MATRIX_CUT = 6
  # Quadrante da matriz e a decisão de cada um.
  QUADRANTS = { "quick_win" => "start", "big_bet" => "wait", "filler" => "wait", "avoid" => "skip" }.freeze

  module_function

  # Sem algum campo do método, a nota é zero.
  def score(method, values, mode: "media")
    v = values.to_h.symbolize_keys
    case method
    when "rice" then rice_score(v)
    when "matrix" then matrix_score(v)
    else Ice.score(v.values_at(:impact, :confidence, :ease), mode)
    end
  end

  # cuts: [nota mínima para começar, nota mínima para esperar] (só no RICE; ver rice_cuts).
  def decision(method, values, mode: "media", cuts: nil)
    v = values.to_h.symbolize_keys
    n = score(method, v, mode:)
    case method
    when "rice"
      return "none" if n.zero?
      # Sem outras notas no projeto, a ideia está sozinha no terço de cima.
      return "start" if cuts.blank?
      n >= cuts[0] ? "start" : n >= cuts[1] ? "wait" : "skip"
    when "matrix" then QUADRANTS.fetch(quadrant(v), "none")
    else Ice.decision(n, mode)
    end
  end

  # Valor neutro para o histórico ("8·8·8", "500·8·7·2", "8·6"). Vazio sem nota.
  def raw(method, values)
    v = values.to_h.symbolize_keys
    return "" if score(method, v).zero?
    case method
    when "rice" then [ v[:reach], v[:impact], v[:confidence], number(v[:effort]) ].join("·")
    when "matrix" then [ v[:impact], v[:ease] ].join("·")
    else Ice.raw(v.values_at(:impact, :confidence, :ease))
    end
  end

  # Quadrante da matriz Impacto × Esforço (facilidade alta = esforço baixo). nil sem nota.
  def quadrant(values)
    v = values.to_h.symbolize_keys
    return nil if matrix_score(v).zero?
    high_impact = v[:impact].to_i >= MATRIX_CUT
    easy = v[:ease].to_i >= MATRIX_CUT
    if high_impact then easy ? "quick_win" : "big_bet"
    else easy ? "filler" : "avoid"
    end
  end

  # Cortes do RICE pela posição das notas (maiores primeiro): o terço de cima começa,
  # o do meio espera. Notas iguais ficam com a mesma decisão.
  def rice_cuts(scores)
    list = scores.select(&:positive?).sort.reverse
    return nil if list.empty?
    [ list[(list.size / 3.0).ceil - 1], list[(list.size * 2 / 3.0).ceil - 1] ]
  end

  def rice_score(v)
    reach, impact, confidence, effort = v[:reach].to_i, v[:impact].to_i, v[:confidence].to_i, v[:effort].to_d
    return 0 unless [ reach, impact, confidence ].all?(&:positive?) && effort.positive?
    (reach * impact * (confidence / 10r) / effort).round(1).to_f
  end

  def matrix_score(v)
    impact, ease = v[:impact].to_i, v[:ease].to_i
    impact.positive? && ease.positive? ? impact * ease : 0
  end

  # Decimal sem zeros à toa ("2", "1.5").
  def number(n) = n.to_d.then { it.frac.zero? ? it.to_i.to_s : it.to_s("F") }
end

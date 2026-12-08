# Priorização ICE: Impacto, Confiança e Facilidade, de 1 a 10 cada.
# Decisões são chaves (start, wait, skip, none); o texto vem das traduções.
module Ice
  DECISIONS = %w[start wait skip none].freeze

  module_function

  # Sem as três notas, não há nota.
  def score(values, mode = "media")
    values = Array(values).map(&:to_i)
    product = values.reduce(1, :*)
    return 0 if values.size < 3 || product.zero?
    mode == "produto" ? product : (values.sum / 3.0).round(2)
  end

  def decision(score, mode = "media")
    return "none" if score.to_f.zero?
    start, wait = mode == "produto" ? [ 500, 250 ] : [ 7, 5 ]
    return "start" if score >= start
    return "wait" if score >= wait
    "skip"
  end

  # Valor neutro para o histórico: "8·8·8". Vazio sem as três notas.
  def raw(values) = score(values).zero? ? "" : Array(values).join("·")
end

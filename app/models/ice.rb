# Priorização ICE: Impacto, Confiança e Facilidade, de 1 a 10 cada.
module Ice
  CRITERIA = [
    [ "Impacto", [ "Melhora pouco ou só um detalhe", "Melhora de forma perceptível", "Muda o resultado da área ou do projeto" ] ],
    [ "Confiança", [ "Palpite, sem dados", "Algum indício: feedback ou exemplo de mercado", "Dados próprios ou teste anterior comprovam" ] ],
    [ "Facilidade", [ "Exige muito tempo, custo ou várias áreas", "Esforço moderado", "Rápido, barato e o time faz sozinho" ] ]
  ].freeze
  DECISIONS = [ "Iniciar", "Aguardar", "Não fazer", "Sem nota" ].freeze

  module_function

  # Sem as três notas, não há nota.
  def score(values, mode = "media")
    values = Array(values).map(&:to_i)
    product = values.reduce(1, :*)
    return 0 if values.size < 3 || product.zero?
    mode == "produto" ? product : (values.sum / 3.0).round(2)
  end

  def priority(score, mode = "media")
    return "Sem nota" if score.to_f.zero?
    start, wait = mode == "produto" ? [ 500, 250 ] : [ 7, 5 ]
    return "Iniciar" if score >= start
    return "Aguardar" if score >= wait
    "Não fazer"
  end

  def format(score, mode = "media")
    return "–" if score.to_f.zero?
    mode == "produto" ? score.to_i.to_s : Kernel.format("%.1f", score).tr(".", ",")
  end

  def text(values, mode = "media")
    s = score(values, mode)
    return "" if s.zero?
    "#{values.join(mode == 'produto' ? ' × ' : ' · ')} = #{format(s, mode)}"
  end
end

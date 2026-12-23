# Preço por milhão de tokens, em centavos de dólar: [entrada, saída].
# AI_PRICES no ambiente vale mais que a tabela: "modelo=entrada:saida;outro=entrada:saida"
# (ex.: "claude-haiku-5-5=10:50"). Modelo fora das duas usa o custo que o provedor
# informar; sem nada disso, custo zero (o uso ainda conta tokens).
module Ai::Pricing
  PRICES = {
    "claude-haiku-5-5" => [ 10, 50 ],
    "claude-sonnet-5-5" => [ 200, 1000 ],
    "claude-opus-5-5" => [ 400, 2000 ],
    "anthropic/claude-haiku-5.5" => [ 10, 50 ],
    "anthropic/claude-sonnet-5.5" => [ 200, 1000 ],
    "anthropic/claude-opus-5.5" => [ 400, 2000 ],
    # Embedding: só entrada.
    "openai/text-embedding-3-large" => [ 13, 0 ]
  }.freeze

  module_function

  def cost_cents(model, tokens_in, tokens_out, reported: nil, env: ENV)
    price = from_env(env)[model] || (PRICES[model] unless reported)
    return reported.to_d.round(4) if price.nil? && reported
    return 0.to_d if price.nil?
    ((tokens_in.to_i * price[0] + tokens_out.to_i * price[1]) / 1_000_000.0).to_d.round(4)
  end

  def from_env(env)
    env["AI_PRICES"].to_s.split(";").filter_map do |pair|
      model, prices = pair.split("=", 2).map(&:strip)
      input, output = prices.to_s.split(":").map { Float(_1, exception: false) }
      [ model, [ input, output ] ] if model.present? && input && output
    end.to_h
  end
end

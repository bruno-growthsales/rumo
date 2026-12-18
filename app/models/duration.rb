# Tempo digitado como se fala: "45min", "45m", "1h30", "1h 30min", "90m", "1,5h", "1.5", "1:30".
# Número sem unidade vale horas. O mesmo formato que o cliente aceita (lib/duration.ts).
module Duration
  MAX_MINUTES = 100_000 * 60
  HOURS = /\A(\d+(?:\.\d+)?)\s*(?:h|hr|hrs|hora|horas|hour|hours)?\z/
  MINUTES = /\A(\d+)\s*(?:m|min|mins|minuto|minutos|minute|minutes)\z/
  BOTH = /\A(\d+)\s*(?:h|hr|hrs|hora|horas|hour|hours)\s*([0-5]?\d)\s*(?:m|min|mins|minuto|minutos|minute|minutes)?\z/
  CLOCK = /\A(\d+):([0-5]\d)\z/

  module_function

  # Minutos inteiros (arredondados) ou nil quando não dá pra ler.
  def minutes(text)
    s = text.to_s.strip.downcase.tr(",", ".")
    total = case s
    when MINUTES then $1.to_i
    when BOTH, CLOCK then ($1.to_i * 60) + $2.to_i
    when HOURS then (BigDecimal($1) * 60).round
    end
    total if total && total <= MAX_MINUTES
  end

  # Horas com duas casas (o que cabe em cards.estimate_hours): os minutos voltam exatos.
  def hours(text) = minutes(text)&.then { (BigDecimal(it) / 60).round(2) }
end

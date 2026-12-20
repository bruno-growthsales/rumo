# Textos do resumo semanal (e-mail em HTML e texto puro): tudo vem de chaves traduzidas
# e datas curtas do Fmt.
module WeeklyDigestHelper
  # Tokens do application.css (e-mail não lê variáveis CSS): acento anil e vermelho só para atraso.
  BRAND = "#3346C8".freeze
  DANGER = "#C4321F".freeze

  # "Em medição", "Finalizado" ou "subtarefa concluída".
  def digest_done_label(row) = row[:stage] ? t("mailer.weekly.moved_to", stage: t("stages.#{Card.stages.key(row[:stage])}")) : t("mailer.weekly.subtask_done")

  def digest_due(row) = row[:due] ? t("mailer.weekly.due", date: Fmt.date(row[:due])) : nil

  # Por que está em risco: atrasado desde, parado há dias, saúde marcada.
  def digest_reasons(row)
    row[:reasons].map do |r|
      case r
      when "late" then t("mailer.weekly.reasons.late", date: Fmt.date(row[:due]))
      when "stale" then t("mailer.weekly.reasons.stale", count: row[:idle_days])
      else t("mailer.weekly.reasons.#{r}")
      end
    end.to_sentence
  end

  def digest_number(value, unit = nil)
    text = number_with_precision(value, precision: 2, strip_insignificant_zeros: true, delimiter: t("number.format.delimiter"))
    [ text, unit.presence ].compact.join(" ")
  end

  def digest_percent(value) = "#{(value * 100).round}%"

  # "120 de 1.000 clientes"
  def digest_metric_value(m) = t("mailer.weekly.value", current: digest_number(m[:current_value]), target: digest_number(m[:target_value], m[:unit]))

  # Ritmo por semana: o necessário até o prazo e o atual das últimas leituras.
  def digest_pace(m)
    return t("mailer.weekly.reached") if m[:reached]
    need = m[:required_pace] ? t("mailer.weekly.pace_needed", pace: digest_number(m[:required_pace], m[:unit])) : t("mailer.weekly.no_due")
    now = m[:current_pace] ? t("mailer.weekly.pace_now", pace: digest_number(m[:current_pace], m[:unit])) : t("mailer.weekly.few_readings")
    "#{need} · #{now}"
  end

  # Quando chega ao alvo no ritmo atual.
  def digest_projection(m)
    return if m[:reached] || m[:current_pace].nil?
    return t("mailer.weekly.never") unless m[:projection]
    t(m[:on_pace] ? "mailer.weekly.arrives_on_time" : "mailer.weekly.arrives_late", date: Fmt.date(m[:projection]))
  end

  def digest_goal_line(g) = [ digest_percent(g[:progress]), t("mailer.weekly.status.#{g[:status]}"), (t("mailer.weekly.due", date: Fmt.date(g[:due_on])) if g[:due_on]) ].compact.join(" · ")
end

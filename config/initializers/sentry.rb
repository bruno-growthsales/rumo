# Erros do servidor e dos jobs vão para o Sentry ou um compatível (GlitchTip,
# Bugsink). Sem SENTRY_DSN nada é enviado.
return if ENV["SENTRY_DSN"].blank?

Sentry.init do |config|
  config.dsn = ENV["SENTRY_DSN"]
  config.environment = ENV.fetch("SENTRY_ENVIRONMENT", Rails.env)
  config.enabled_environments = %w[production]
  # Sem e-mail, IP, cookies nem corpo das requisições: só o id de quem usava.
  config.send_default_pii = false
  config.breadcrumbs_logger = [ :active_support_logger ]
  # Desempenho fica desligado; ligue com SENTRY_TRACES_SAMPLE_RATE=0.1, por exemplo.
  config.traces_sample_rate = ENV.fetch("SENTRY_TRACES_SAMPLE_RATE", 0).to_f
  # Cada tarefa do config/recurring.yml vira um monitor: avisa se o backup ou o
  # resumo de prazos não rodar na hora.
  config.enabled_patches += [ :solid_queue_recurring ]
end

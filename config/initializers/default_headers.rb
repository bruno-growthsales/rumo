# Cabeçalhos extras em toda resposta. Referrer-Policy já vem do Rails
# (strict-origin-when-cross-origin). O DSL permissions_policy do Rails ainda gera
# o antigo Feature-Policy, por isso o Permissions-Policy vai direto aqui.
Rails.application.config.action_dispatch.default_headers["Permissions-Policy"] =
  "accelerometer=(), camera=(), geolocation=(), gyroscope=(), magnetometer=(), microphone=(), payment=(), usb=()"

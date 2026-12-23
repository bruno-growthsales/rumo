source "https://rubygems.org"

# Bundle edge Rails instead: gem "rails", github: "rails/rails", branch: "main"
gem "rails", "~> 8.1.4", ">= 8.1.4.1"
# Postgres como banco: escrita concorrente e lock de linha para o histórico encadeado
gem "pg", "~> 1.6"
# Use the Puma web server [https://github.com/puma/puma]
gem "puma", ">= 5.0"

# Use Active Model has_secure_password [https://guides.rubyonrails.org/active_model_basics.html#securepassword]
gem "bcrypt", "~> 3.1.7"

# Windows does not include zoneinfo files, so bundle the tzinfo-data gem
gem "tzinfo-data", platforms: %i[ windows jruby ]

# Use the database-backed adapters for Rails.cache, Active Job, and Action Cable
gem "solid_cache"
gem "solid_queue"
gem "solid_cable"

# Reduces boot times through caching; required in config/boot.rb
gem "bootsnap", require: false

# Add HTTP asset caching/compression and X-Sendfile acceleration to Puma [https://github.com/basecamp/thruster/]
gem "thruster", require: false

group :development, :test do
  # See https://guides.rubyonrails.org/debugging_rails_applications.html#debugging-with-the-debug-gem
  gem "debug", platforms: %i[ mri windows ], require: "debug/prelude"

  # Audits gems for known security defects (use config/bundler-audit.yml to ignore issues)
  gem "bundler-audit", require: false

  # Static analysis for security vulnerabilities [https://brakemanscanner.org/]
  gem "brakeman", require: false

  # Omakase Ruby styling [https://github.com/rails/rubocop-rails-omakase/]
  gem "rubocop-rails-omakase", require: false
end

group :development do
  # Use console on exceptions pages [https://github.com/rails/web-console]
  gem "web-console"

  # Deploy roda na máquina de quem publica; a imagem de produção não precisa dele
  # (e o kamal 2.13 traria o gem openssl nativo, que a imagem não compila).
  gem "kamal", require: false
end

group :test do
  # Use system testing [https://guides.rubyonrails.org/testing.html#system-testing]
  gem "capybara"
  gem "cuprite"
end

gem "inertia_rails", ">= 3.24"

gem "vite_rails", ">= 3.11"

gem "rails-i18n", ">= 8.1"

gem "csv", ">= 3.3"

# Backup do Postgres em storage compatível com S3 (R2, B2, S3, MinIO...)
gem "aws-sdk-s3"

# Erros e jobs agendados: Sentry ou compatível (GlitchTip, Bugsink). Desligado sem SENTRY_DSN.
gem "sentry-ruby"
gem "sentry-rails"

gem "mcp", ">= 1.13"

gem "ruby_llm", ">= 2.2"
# Coluna vector (pgvector) no Active Record e busca pelos vizinhos mais próximos.
gem "neighbor"

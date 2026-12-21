# Chaves do Active Record Encryption derivadas do SECRET_KEY_BASE, sem credentials
# e sem variável nova. Trocar o SECRET_KEY_BASE invalida o que já foi criptografado:
# depois da troca, digite de novo a senha do SMTP e as chaves de IA em Configurações > Sistema.
Rails.application.configure do
  key = ->(purpose) { Rails.application.key_generator.generate_key("active_record_encryption/#{purpose}", 32).unpack1("H*") }
  config.active_record.encryption.primary_key = key.("primary_key")
  config.active_record.encryption.deterministic_key = key.("deterministic_key")
  config.active_record.encryption.key_derivation_salt = key.("key_derivation_salt")
end

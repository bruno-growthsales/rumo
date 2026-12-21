# Lê a configuração de IA do ambiente uma vez (ver Ai e .env.example). Sem chave, fica desligada.
Rails.application.config.after_initialize { Ai.config = Ai::Config.from_env }

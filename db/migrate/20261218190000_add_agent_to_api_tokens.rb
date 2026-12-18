# Token de agente (rotina agendada, sem pessoa olhando): o que ele faz entra no histórico com origem "ai".
class AddAgentToApiTokens < ActiveRecord::Migration[8.1]
  def change
    add_column :api_tokens, :agent, :boolean, default: false, null: false
  end
end

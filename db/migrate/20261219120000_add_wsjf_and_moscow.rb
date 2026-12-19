# WSJF e MoSCoW: urgência e redução de risco (1 a 10) para o custo do atraso do WSJF, que
# reaproveita impact (valor para o negócio) e effort (tamanho); moscow guarda a categoria
# (must, should, could, wont). Nulos por padrão: ideias antigas ficam sem nota nesses métodos.
class AddWsjfAndMoscow < ActiveRecord::Migration[8.1]
  def change
    add_column :solutions, :urgency, :integer
    add_column :solutions, :risk_reduction, :integer
    add_column :solutions, :moscow, :string
  end
end

# Segunda da última semana em que o resumo semanal saiu para a pessoa: o job não manda duas vezes.
class AddWeeklyDigestOnToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :weekly_digest_on, :date
  end
end

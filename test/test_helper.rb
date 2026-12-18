ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"
require_relative "test_helpers/session_test_helper"

# Compila o frontend uma vez antes de dividir os testes em processos. Sem
# isso, cada processo tenta compilar ao mesmo tempo e o Vite recusa (só na
# primeira rodada de uma pasta nova; depois o build está em dia e é pulado).
ViteRuby.commands.build || abort("Falha ao compilar o frontend para os testes")

module ActiveSupport
  class TestCase
    parallelize(workers: :number_of_processors)
    fixtures :all

    # Monta um projeto com pessoas de cada tipo de cadastro. Por padrão no modo trava
    # (o dos projetos que já existiam); lock_mode: escolhe outro.
    def build_project(roles = { admin: users(:one) })
      roles = roles.dup
      lock_mode = roles.delete(:lock_mode) || "strict"
      project = Project.create_from_template!(name: "Teste", template: "company", admin: roles.delete(:admin) || users(:one))
      project.update!(lock_mode:)
      roles.each { |role, user| project.memberships.create!(user:, role: role.to_s, accepted_at: Time.current) }
      project
    end

    def as(user)
      Current.session = user.sessions.create!
    end

    # Card pronto para sair do Planejamento.
    def planned_card(project, owner: users(:one))
      area = project.areas.first
      card = project.cards.create!(title: "Pedidos se perdem", impact: "Nenhum perdido", area:)
      sol = card.solutions.create!(title: "Canal único", impact: 9, confidence: 8, ease: 7)
      card.move_to!(1)
      # Usar a ideia cria a subtarefa, que leva responsável e prazo da ideia.
      sol.update!(assignee_ids: [ owner.id ], due_on: Date.current + 5)
      sol.use!
      card.update!(owner:, exec_area: area, kpi: "Pedidos perdidos", goal: "2 ou menos", measure_start: Date.current + 6, measure_end: Date.current + 30)
      card.reload
    end
  end
end

# Props da página Inertia na primeira carga (vêm num <script type="application/json">).
module InertiaPageHelper
  def inertia_page = JSON.parse(response.body[%r{<script[^>]*data-page[^>]*>(.*?)</script>}m, 1])
  def inertia_props = inertia_page["props"]
end

ActiveSupport.on_load(:action_dispatch_integration_test) { include InertiaPageHelper }

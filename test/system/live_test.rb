require "application_system_test_case"

# Tempo real: duas pessoas com o mesmo quadro aberto. O que uma muda aparece
# no quadro da outra sem recarregar (live props via Action Cable).
class LiveTest < ApplicationSystemTestCase
  setup do
    # O aviso de mudança sai por um job; aqui ele roda na hora, dentro do
    # servidor do teste, que também é quem entrega a mensagem pelo cabo.
    @queue_adapter = ActiveJob::Base.queue_adapter
    ActiveJob::Base.queue_adapter = :inline
    @project = build_project(admin: users(:one), gestor: users(:two))
    Current.session = users(:one).sessions.create!
    @card = planned_card(@project)
    Current.reset
  end

  teardown { ActiveJob::Base.queue_adapter = @queue_adapter }

  test "card movido por uma pessoa muda de coluna no quadro da outra" do
    Capybara.using_session(:caio) do
      sign_in users(:two)
      within("section[aria-label='Planejamento']") { assert_text "Pedidos se perdem" }
      wait_for_cable
    end

    sign_in users(:one)
    find_button("Mover Pedidos se perdem", visible: :all).send_keys(:enter)
    find("[role=menuitem]", text: "Mover para Executando").send_keys(:enter)
    assert_selector "[role=status]", text: "Pedidos se perdem está em Executando", visible: :all

    Capybara.using_session(:caio) do
      within("section[aria-label='Executando']") { assert_text "Pedidos se perdem" }
      within("section[aria-label='Planejamento']") { assert_no_text "Pedidos se perdem" }
    end
  end

  test "problema criado por uma pessoa aparece no quadro da outra" do
    Capybara.using_session(:caio) do
      sign_in users(:two)
      wait_for_cable
    end

    sign_in users(:one)
    click_on "Novo problema"
    fill_in "Qual é o problema?", with: "Boletos vencem sem aviso"
    click_on "Criar problema"
    assert_text "Problema criado"

    Capybara.using_session(:caio) do
      within("section[aria-label='Ideia']") { assert_text "Boletos vencem sem aviso" }
    end
  end

  private
    # Espera a assinatura do canal confirmar; antes disso uma mudança se perde.
    def wait_for_cable
      Timeout.timeout(Capybara.default_max_wait_time) do
        sleep 0.05 until ActionCable.server.connections.any? { |c| c.subscriptions.identifiers.any? { |i| i.include?("InertiaChannel") } }
      end
    end
end

require "application_system_test_case"

# Jornada do objetivo: leituras, histórico e marcos dos cards ligados; card de projeto
# alheio só como contagem.
class JourneyTest < ApplicationSystemTestCase
  setup do
    @project = build_project(admin: users(:one), lock_mode: "free")
    alien = build_project(admin: users(:two), lock_mode: "free")
    as users(:one)
    @objective = Objective.create!(title: "1.000 clientes pagantes")
    metric = @objective.metrics.create!(name: "Clientes pagantes", start_value: 320, target_value: 1000, unit: "clientes")
    card = @project.cards.create!(title: "Lembrete de reunião", area: @project.areas.first)
    card.move_to!(2)
    StatusUpdate.post!(card:, user: users(:one), health: "at_risk", note: "Esperando acesso")
    CardMetric.create!(card:, metric:)
    metric.record!(value: 410)
    as users(:two)
    secret = alien.cards.create!(title: "Projeto secreto", area: alien.areas.first)
    CardMetric.create!(card: secret, metric:)
    Current.reset
  end

  test "mostra a linha do tempo sem expor card de projeto alheio" do
    sign_in users(:one)
    visit "/metas/#{@objective.id}"
    within("section[aria-labelledby=jornada]") do
      assert_text "Jornada"
      assert_text "Leitura: 410 clientes"
      assert_selector "li", text: /Começou a execução\s+Lembrete de reunião/
      assert_text "Esperando acesso"
      assert_text "1 marco em card de projeto que você não acessa"
      assert_text "1 card de outro projeto: card criado"
      assert_no_text "Projeto secreto"
      click_on "Lembrete de reunião", match: :first
    end
    assert_current_path "/projects/#{@project.id}?card=#{CardMetric.first.card_id}"
  end

  test "atualiza sozinha com leitura nova e marco de card ligado" do
    # O aviso sai por um job; aqui ele roda na hora, dentro do servidor do teste.
    adapter = ActiveJob::Base.queue_adapter
    ActiveJob::Base.queue_adapter = :inline
    sign_in users(:one)
    visit "/metas/#{@objective.id}"
    within("section[aria-labelledby=jornada]") { assert_text "Leitura: 410 clientes" }
    wait_for_cable

    as users(:one)
    @objective.metrics.first.record!(value: 450)
    within("section[aria-labelledby=jornada]") { assert_text "Leitura: 450 clientes" }

    @project.cards.find_by!(title: "Lembrete de reunião").move_to!(4)
    within("section[aria-labelledby=jornada]") { assert_selector "li", text: /Card finalizado\s+Lembrete de reunião/ }
  ensure
    Current.reset
    ActiveJob::Base.queue_adapter = adapter
  end

  private
    # Espera a assinatura do canal confirmar; antes disso uma mudança se perde.
    def wait_for_cable
      Timeout.timeout(Capybara.default_max_wait_time) do
        sleep 0.05 until ActionCable.server.connections.any? { |c| c.subscriptions.identifiers.any? { |i| i.include?("InertiaChannel") } }
      end
    end
end

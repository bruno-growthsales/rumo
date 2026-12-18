require "application_system_test_case"

# "Todos os projetos" no seletor do cabeçalho: cards de todos os projetos da pessoa,
# com o nome do projeto e as permissões de cada um.
class AllProjectsScreenTest < ApplicationSystemTestCase
  setup do
    @queue_adapter = ActiveJob::Base.queue_adapter
    ActiveJob::Base.queue_adapter = :inline
    @mine = build_project(admin: users(:one))
    @mine.update!(name: "Financeiro")
    @other = build_project(admin: users(:two), leitor: users(:one))
    @other.update!(name: "Produto", ice_mode: "produto")
    Current.session = users(:one).sessions.create!
    @card = planned_card(@mine)
    Current.reset
    @reading = @other.cards.create!(title: "Cadastro confuso", area: @other.areas.first)
    @reading.solutions.create!(title: "Formulário curto", impact: 8, confidence: 8, ease: 8)
  end

  teardown { ActiveJob::Base.queue_adapter = @queue_adapter }

  test "junta os projetos nas telas e respeita a permissão de cada card" do
    sign_in users(:one)
    find("[aria-label='Projeto: Financeiro']").click
    find("[role=option]", text: "Todos os projetos").click
    assert_current_path "/projects/todos"

    within("section[aria-label='Planejamento']") { assert_text "Pedidos se perdem"; assert_text "Financeiro" }
    within("section[aria-label='Ideia']") { assert_text "Cadastro confuso"; assert_text "Produto" }
    # Leitor no Produto: não move o card de lá; admin no Financeiro move o seu.
    assert_selector "button[aria-label='Mover Pedidos se perdem']", visible: :all
    assert_no_selector "button[aria-label='Mover Cadastro confuso']", visible: :all
    # Ordem manual é por projeto: não aparece juntando projetos.
    assert_no_selector "[role=radio]", text: "Manual"

    # Decidir mostra a ideia do Produto na nota do modo produto (8 × 8 × 8 = 512).
    click_on "Meu trabalho"
    click_on "Decidir"
    assert_current_path "/projects/todos/decidir"
    assert_text "Formulário curto"
    assert_text "8 × 8 × 8 = 512"
    assert_text "Cadastro confuso · Produto"

    # Configurações pedem um projeto de verdade.
    assert_selector "header a[aria-label='Configurações'][href='/projects/#{@mine.id}/configuracoes']"

    # Novo problema pede o projeto; só entram aqueles em que a pessoa pode criar.
    click_on "Novo problema"
    # Só pode criar em um projeto: ele já vem escolhido e o seletor fica travado.
    within("[role=dialog]") do
      assert_selector "[aria-label='Projeto'][disabled]", text: "Financeiro"
      assert_no_text "Produto"
    end
    fill_in "Qual é o problema?", with: "Notas atrasam"
    click_on "Criar problema"
    assert_text "Problema criado"
    assert_equal @mine, Card.find_by!(title: "Notas atrasam").project
    # Continua em "Todos os projetos".
    assert_selector "[aria-label='Projeto: Todos os projetos']"
  end

  test "mudança em qualquer projeto exibido aparece em tempo real" do
    sign_in users(:one)
    visit "/projects/todos"
    within("section[aria-label='Ideia']") { assert_text "Cadastro confuso" }
    wait_for_cable

    Capybara.using_session(:caio) do
      sign_in users(:two)
      visit "/projects/#{@other.id}"
      click_on "Novo problema"
      fill_in "Qual é o problema?", with: "Onboarding longo"
      click_on "Criar problema"
      assert_text "Problema criado"
    end

    within("section[aria-label='Ideia']") { assert_text "Onboarding longo" }
  end

  private
    # Espera a assinatura do canal confirmar; antes disso uma mudança se perde.
    def wait_for_cable
      Timeout.timeout(Capybara.default_max_wait_time) do
        sleep 0.05 until ActionCable.server.connections.any? { |c| c.subscriptions.identifiers.any? { |i| i.include?("InertiaChannel") } }
      end
    end
end

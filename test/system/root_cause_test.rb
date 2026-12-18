require "application_system_test_case"

# 5 Porquês no painel do card: Enter adiciona o próximo, estrela marca a causa raiz,
# a trava aparece no rodapé e a causa vira referência no editor de ideia.
class RootCauseTest < ApplicationSystemTestCase
  # Fotos para conferir o visual (RUMO_SHOTS=pasta); espera a animação do painel.
  SHOTS = ENV["RUMO_SHOTS"]

  setup do
    @project = build_project(admin: users(:one))
    @project.update!(require_root_cause: true)
    @card = @project.cards.create!(title: "Pedidos do WhatsApp se perdem", impact: "Nenhum pedido perdido", area: @project.areas.first)
    @card.solutions.create!(title: "Canal único de pedidos", impact: 9, confidence: 8, ease: 7)
  end

  def shot(name) = SHOTS && sleep(0.6) && page.save_screenshot(File.join(SHOTS, "#{name}.png"))

  WHYS = [
    "Pedidos chegam por três números diferentes",
    "Cada vendedor usa o próprio celular",
    "Não existe número oficial da loja",
    "Ninguém é dono do atendimento",
    "O processo de vendas nunca foi desenhado"
  ].freeze

  test "monta os cinco porquês, marca a causa e só então sai da Ideia" do
    sign_in users(:one)
    visit project_path(@project, card: @card.id)
    within("[role=dialog]") do
      # Trava: sem causa raiz, o rodapé mostra o que falta.
      click_on "Ir pra Planejamento"
      assert_text "chegar à causa raiz (5 Porquês)"
      shot("root-cause-lock")

      within("[data-testid=root-cause]") do
        WHYS.each_with_index do |text, i|
          find("input[aria-label='Adicionar um por quê']").fill_in(with: "#{text}\n")
          assert_selector "[data-testid=why]", count: i + 1
        end
        assert_no_selector "input[aria-label='Adicionar um por quê']"
        assert_text "Chegou aos 5 porquês."
        # Sem marca, vale o último.
        assert_selector "[data-testid=why][data-root]", text: "Causa raiz"
        assert_field "Por quê? 5", with: WHYS.last
        click_on "Marcar como causa raiz: #{WHYS[3]}"
        assert_selector "[data-testid=why][data-root] input[value='#{WHYS[3]}']"
      end
      assert_no_text "chegar à causa raiz (5 Porquês)"
      shot("root-cause-five-whys")
    end
    assert_equal WHYS[3], @card.reload.root_cause

    # A causa raiz aparece como referência ao editar a ideia.
    find("[data-testid=ideas] button", text: "Canal único de pedidos").click
    within("[role=dialog]", text: "Editar ideia") { assert_selector "[data-testid=root-cause-note]", text: WHYS[3] }
    find("body").send_keys(:escape)

    within("[role=dialog]") do
      click_on "Ir pra Planejamento"
      # Depois da Ideia, a seção fica recolhida com a causa em destaque.
      within("[data-testid=root-cause]") do
        assert_button "Causa raiz", exact: false
        assert_text WHYS[3]
        assert_no_selector "input[data-why]"
      end
    end
    assert @card.reload.planning?
    assert @project.activity_intact?
  end
end

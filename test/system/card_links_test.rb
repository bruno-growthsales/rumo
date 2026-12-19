require "application_system_test_case"

# Dependências pelo chip do topo do card: liga por busca (padrão "bloqueado por", fim → início),
# o selo "Bloqueado por" aparece no quadro e some ao remover.
class CardLinksSystemTest < ApplicationSystemTestCase
  setup do
    @project = build_project(admin: users(:one), lock_mode: "free")
    @a = @project.cards.create!(title: "Implantar sistema", area: @project.areas.first)
    @b = @project.cards.create!(title: "Contratar fornecedor", area: @project.areas.first)
  end

  test "liga pelo chip, mostra o bloqueio e remove" do
    sign_in users(:one)
    visit project_path(@project, card: @a.id)
    within("[role=dialog]") { click_on "Dependências e ligações: Dependências" }
    within("[data-slot=popover-content]") do
      assert_text "Nada ligado"
      assert_button "Mais opções", text: "Bloqueado por · Fim → início"
      fill_in "Card a ligar", with: "Contratar"
      click_on "Contratar fornecedor"
      assert_selector "li", text: "Bloqueado por · Fim → início"
      assert_field "Card a ligar", with: ""
    end
    link = CardLink.sole
    assert_equal [ @b, @a, "fs", 0 ], [ link.from_card, link.to_card, link.dependency, link.lag_days ]
    assert_equal "board", @a.activity_logs.find_by!(what: "link.created").via
    find("body").send_keys(:escape)
    assert_selector "[role=dialog] [data-testid=deps-blocked]", text: "Bloqueado por 1"

    find("[role=dialog] button[aria-label='Fechar']").click
    within("section[aria-label='Ideia']") { assert_selector "[data-testid=blocked-badge]", text: "Bloqueado por 1", count: 1 }

    visit project_path(@project, card: @a.id)
    find("[role=dialog] [data-testid=deps-blocked]").click
    within("[data-slot=popover-content]") do
      click_on "Remover ligação com Contratar fornecedor"
      assert_text "Nada ligado"
    end
    assert_empty CardLink.all
  end

  test "mais opções escolhe o tipo e a folga" do
    sign_in users(:one)
    visit project_path(@project, card: @a.id)
    within("[role=dialog]") { click_on "Dependências e ligações: Dependências" }
    within("[data-slot=popover-content]") do
      click_on "Mais opções"
      find("[aria-label='Tipo de ligação']").click
    end
    find("[role=option]", text: "Bloqueia").click
    within("[data-slot=popover-content]") do
      fill_in "Folga (dias)", with: "2"
      fill_in "Card a ligar", with: "Contratar"
      click_on "Contratar fornecedor"
      assert_selector "li", text: "Bloqueia · Fim → início · +2 d"
    end
    link = CardLink.sole
    assert_equal [ @a, @b, 2 ], [ link.from_card, link.to_card, link.lag_days ]
  end

  test "título longo quebra a linha e o × fica dentro do popover" do
    longo = @project.cards.create!(title: "Orçamentos demoram dias pra sair porque cada vendedor monta a planilha do zero", area: @project.areas.first)
    longo.link_to!(@a, kind: "blocks")
    sign_in users(:one)
    visit project_path(@project, card: @a.id)
    within("[role=dialog]") { click_on "Dependências e ligações: Bloqueado por 1" }
    pop = find("[data-slot=popover-content]")
    remove = pop.find("button[aria-label^='Remover ligação']")
    inside = page.evaluate_script(<<~JS)
      (() => {
        const p = document.querySelector("[data-slot=popover-content]").getBoundingClientRect()
        const b = document.querySelector("[data-slot=popover-content] button[aria-label^='Remover ligação']").getBoundingClientRect()
        return b.right <= p.right && b.left >= p.left
      })()
    JS
    assert inside, "o botão de remover precisa ficar dentro do popover"
    assert remove.visible?
    shot = ENV["RUMO_SHOTS"] and page.save_screenshot(File.join(shot, "popover-dependencias.png"))
  end
end

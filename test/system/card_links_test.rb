require "application_system_test_case"

# Ligações no card: liga por busca, o selo "Bloqueado por" aparece no quadro e some ao remover.
class CardLinksSystemTest < ApplicationSystemTestCase
  setup do
    @project = build_project(admin: users(:one), lock_mode: "free")
    @a = @project.cards.create!(title: "Contratar fornecedor", area: @project.areas.first)
    @b = @project.cards.create!(title: "Implantar sistema", area: @project.areas.first)
  end

  test "liga por busca, mostra o bloqueio e remove" do
    sign_in users(:one)
    visit project_path(@project, card: @a.id)
    # Ligações fica recolhida no painel; abre pelo título.
    within("[role=dialog]") { click_on "Ligações" }
    within("section[aria-label='Ligações'] section[aria-label='Ligações']") do
      fill_in "Card a ligar", with: "Implantar"
      click_on "Implantar sistema"
      assert_selector "li", text: "Bloqueia"
      assert_field "Card a ligar", with: ""
    end
    link = CardLink.sole
    assert_equal [ @a, @b, "fs" ], [ link.from_card, link.to_card, link.dependency ]
    assert_equal "board", @b.activity_logs.find_by!(what: "link.created").via

    find("[role=dialog] button[aria-label='Fechar']").click
    within("section[aria-label='Ideia']") { assert_selector "[data-testid=blocked-badge]", text: "Bloqueado por 1", count: 1 }

    visit project_path(@project, card: @b.id)
    # Card bloqueado já abre com as ligações à vista.
    within("section[aria-label='Ligações'] section[aria-label='Ligações']") do
      assert_text "Bloqueado por"
      click_on "Remover ligação com Contratar fornecedor"
      assert_text "Nenhuma ligação"
    end
    assert_empty CardLink.all
    find("[role=dialog] button[aria-label='Fechar']").click
    assert_no_selector "[data-testid=blocked-badge]"
  end
end

require "application_system_test_case"

# "Já existe algo parecido?" enquanto se digita o título: avisa, mas não impede criar.
class SimilarCardsTest < ApplicationSystemTestCase
  setup do
    @project = build_project(admin: users(:one), lock_mode: "free")
    @card = @project.cards.create!(title: "Boletos vencem sem nenhum aviso", area: @project.areas.first)
  end

  test "novo problema mostra o card parecido e cria mesmo assim" do
    sign_in users(:one)
    click_on "Novo problema"
    within("[role=dialog]") do
      fill_in "Qual é o problema?", with: "Boletos"
      assert_no_text "Já existe algo parecido?"
      fill_in "Qual é o problema?", with: "Boletos vencem sem aviso"
      within("[data-testid=similar-cards]") do
        assert_text "Já existe algo parecido?"
        link = find("a", text: "Boletos vencem sem nenhum aviso")
        assert_equal "_blank", link[:target]
        assert_match "/projects/#{@project.id}?card=#{@card.id}", link[:href]
        assert_text "Ideia"
      end
      page.save_screenshot(Rails.root.join("tmp/screenshots/similar-new-problem.png").to_s)
      fill_in "Qual é o problema?", with: "Contratar fornecedor"
      assert_no_selector "[data-testid=similar-cards]"
      fill_in "Qual é o problema?", with: "Boletos vencem sem aviso"
      assert_selector "[data-testid=similar-cards]"
      click_on "Criar problema"
    end
    assert_text "Problema criado"
    assert @project.cards.exists?(title: "Boletos vencem sem aviso")
  end

  test "nova subtarefa avisa do card parecido, sem contar o pai" do
    other = @project.cards.create!(title: "Lançar o aplicativo novo", area: @project.areas.first)
    sign_in users(:one)
    visit project_path(@project, card: other.id)
    within("[role=dialog]") do
      field = find("input[aria-label='Nova subtarefa']")
      field.fill_in(with: "Lançar o aplicativo")
      assert_no_selector "[data-testid=similar-cards]"
      field.fill_in(with: "Boletos vencem sem aviso")
      within("[data-testid=similar-cards]") { assert_text "Boletos vencem sem nenhum aviso" }
      page.save_screenshot(Rails.root.join("tmp/screenshots/similar-subtask.png").to_s)
      field.send_keys(:enter)
      within("section[aria-label='Subtarefas']") { assert_text "Boletos vencem sem aviso" }
    end
  end
end

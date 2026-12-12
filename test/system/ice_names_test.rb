require "application_system_test_case"

# Cada projeto dá aos critérios do ICE o nome do que prioriza.
class IceNamesTest < ApplicationSystemTestCase
  setup do
    @project = build_project(admin: users(:one))
    idea = @project.cards.create!(title: "Orçamentos demoram", area: @project.areas.first)
    idea.solutions.create!(title: "Modelo pronto", impact: 5, confidence: 5, ease: 5)
    Current.reset
  end

  test "administrador renomeia os critérios e os sliders mostram o nome novo" do
    sign_in users(:one)
    visit settings_path(@project, tab: "quadro")
    fill_in "Impacto", with: "Receita"
    click_on "Salvar quadro"
    assert_text "Salvo"
    assert_equal({ "impact" => "Receita" }, @project.reload.ice_names)

    visit project_path(@project)
    click_on "Modelo pronto"
    within("[role=dialog]") do
      assert_text "Receita"
      assert_text "Confiança"
    end
  end
end

require "application_system_test_case"

class ListColumnsTest < ApplicationSystemTestCase
  setup do
    @project = build_project(admin: users(:one), gestor: users(:two))
    Current.session = users(:one).sessions.create!
    planned_card(@project)
    Current.reset
  end

  test "administrador renomeia, oculta e reordena colunas direto na lista" do
    sign_in users(:one)
    click_on "Lista"
    click_on "Colunas e cores"

    within("[role=dialog]") do
      fill_in "Nome da coluna Prazo", with: "Entrega"
      click_on "Subir Entrega"
      find("[role=checkbox][aria-label='Mostrar Decisão']").click
      click_on "Salvar quadro"
    end

    assert_no_selector "[role=dialog]"
    assert_text "Entrega"
    @project.reload
    assert_equal({ "due" => "Entrega" }, @project.column_names)
    assert_equal %w[etapa ice due who progresso area], @project.list_columns

    # Nome em branco volta para a tradução padrão
    click_on "Colunas e cores"
    within("[role=dialog]") do
      fill_in "Nome da coluna Prazo", with: ""
      click_on "Salvar quadro"
    end
    assert_no_selector "[role=dialog]"
    assert_equal({}, @project.reload.column_names)
  end

  test "gestor não vê o ajuste de colunas" do
    sign_in users(:two)
    click_on "Lista"
    assert_text "Problema, ideias e soluções"
    assert_no_button "Colunas e cores"
  end
end

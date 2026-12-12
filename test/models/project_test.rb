require "test_helper"

class ProjectTest < ActiveSupport::TestCase
  test "áreas do modelo vêm no idioma de quem cria" do
    project = I18n.with_locale(:en) { Project.create_from_template!(name: "X", template: "company", admin: users(:one)) }
    assert_includes project.areas.pluck(:name), "Sales"
    project = I18n.with_locale(:es) { Project.create_from_template!(name: "Y", template: "event", admin: users(:one)) }
    assert_includes project.areas.pluck(:name), "Producción"
  end

  test "nomes de etapa personalizados e cores válidas" do
    project = Project.create_from_template!(name: "X", template: "blank", admin: users(:one))
    project.update!(board: { "stages" => [ { "name" => "Backlog", "color" => "azul" } ] })
    assert_equal "Backlog", project.stage_name(0)
    I18n.with_locale(:en) { assert_equal "Planning", project.stage_name(1) }
    assert_not project.update(board: { "stages" => [ { "color" => "roxo" } ] })
    assert_not project.update(board: { "list_columns" => [ "inexistente" ] })
  end

  test "nomes das colunas da lista: vazio volta ao padrão" do
    project = Project.create_from_template!(name: "X", template: "blank", admin: users(:one))
    project.update!(board: { "list_columns" => %w[ice etapa], "column_names" => { "ice" => " Nota ", "etapa" => "" } })
    assert_equal({ "ice" => "Nota" }, project.column_names)
    assert_equal %w[ice etapa], project.list_columns
    assert_equal({ "ice" => "Nota" }, project.board_payload[:columnNames])
    assert_not project.update(board: { "column_names" => { "inexistente" => "X" } })
    assert_not project.update(board: { "column_names" => { "ice" => "x" * 41 } })
  end

  test "nomes dos critérios do ICE: vazio volta ao padrão e só valem os três critérios" do
    project = Project.create!(name: "ICE")
    project.update!(board: { "ice_names" => { "impact" => " Receita ", "ease" => "" } })
    assert_equal({ "impact" => "Receita" }, project.ice_names)
    assert_equal({ "impact" => "Receita" }, project.board_payload[:iceNames])
    assert_not project.update(board: { "ice_names" => { "outro" => "X" } })
    assert_not project.update(board: { "ice_names" => { "ease" => "x" * 41 } })
  end
end

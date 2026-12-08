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
end

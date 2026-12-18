require "test_helper"

class NotificationsTest < ActiveSupport::TestCase
  setup do
    @project = build_project(admin: users(:one), colaborador: users(:two))
    as users(:one)
    @card = planned_card(@project)
    @card.move_to!(2)
  end

  test "pendências vão para precisa de você e o resto para novidades" do
    # Predecessora aberta (fim-fim) trava o card em Executando.
    @project.cards.create!(title: "Contrato", area: @project.areas.first).link_to!(@card, kind: "blocks", dependency: "ff")
    @card.comments.create!(user: users(:two), body: "@Ana Souza dá uma olhada")
    groups = Notifications.new(users(:one), [ @project ]).all.to_h { [ _1[:kind], _1[:group] ] }
    assert_equal "need", groups["trava"]
    assert_equal "news", groups["mencao"]
  end
end

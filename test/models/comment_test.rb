require "test_helper"

class CommentTest < ActiveSupport::TestCase
  setup do
    @project = build_project(admin: users(:one), colaborador: users(:two))
    as users(:one)
    @card = planned_card(@project)
  end

  test "menção por @Nome de quem é do projeto" do
    c = @card.comments.create!(user: users(:one), body: "Fala @caio lima, dá uma olhada. @Ninguém aqui")
    assert_equal [ users(:two).id ], c.mentioned_user_ids
  end

  test "quem foi mencionado recebe notificação" do
    @card.comments.create!(user: users(:one), body: "@Caio Lima pode revisar?")
    kinds = Notifications.new(users(:two), [ @project ]).all.map { _1[:kind] }
    assert_includes kinds, "mencao"
  end

  test "autor não menciona a si mesmo" do
    c = @card.comments.create!(user: users(:one), body: "@Ana Souza lembrete")
    assert_empty c.mentioned_user_ids
  end
end

require "test_helper"

class PermissionTest < ActiveSupport::TestCase
  setup do
    @viewer = User.create!(name: "Leo Leitor", email_address: "leo@example.com", password: "password123")
    @project = build_project(admin: users(:one), colaborador: users(:two), leitor: @viewer)
    as users(:one)
    @card = planned_card(@project)
  end

  test "administrador e gestor fazem tudo" do
    p = Permission.new(users(:one), @project)
    assert p.can_admin?
    assert p.can_move?
    assert p.can_edit?(@card)
  end

  test "colaborador edita ideias e os cards em que participa, mas não muda de etapa" do
    p = Permission.new(users(:two), @project)
    assert_not p.can_move?
    assert_not p.can_edit?(@card)
    @card.solutions.first.update!(assignee_ids: [ users(:two).id ])
    assert p.can_edit?(@card.reload)
    idea = @project.cards.create!(title: "Nova", area: @project.areas.first)
    assert p.can_edit?(idea)
  end

  test "leitor só acompanha" do
    p = Permission.new(@viewer, @project)
    assert_not p.can_create?
    assert_not p.can_edit?(@project.cards.create!(title: "Nova", area: @project.areas.first))
  end

  test "quem não é do projeto não tem acesso" do
    stranger = User.create!(name: "Fora", email_address: "fora@example.com", password: "password123")
    assert_not Permission.new(stranger, @project).member?
  end
end

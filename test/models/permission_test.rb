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

  test "colaborador edita ideias e os cards em que participa; fora deles não muda de etapa" do
    p = Permission.new(users(:two), @project)
    assert_not p.can_move?
    assert_not p.can_edit?(@card)
    @card.solutions.first.update!(assignee_ids: [ users(:two).id ])
    assert p.can_edit?(@card.reload)
    idea = @project.cards.create!(title: "Nova", area: @project.areas.first)
    assert p.can_edit?(idea)
  end

  test "quem participa do card muda de etapa, mas só gestor cancela" do
    p = Permission.new(users(:two), @project)
    @card.update!(owner: users(:two))
    assert p.can_move?(@card)
    assert_not p.can_cancel?(@card)
    assert_not p.can_move?
  end

  test "quem criou o card edita em qualquer etapa" do
    p = Permission.new(users(:two), @project)
    @card.update_columns(creator_id: users(:two).id)
    assert p.can_edit?(@card.reload)
    assert p.can_move?(@card)
  end

  test "leitor não muda de etapa nem sendo responsável" do
    @card.update!(owner: @viewer)
    assert_not Permission.new(@viewer, @project).can_move?(@card)
  end

  test "gestor cria área; colaborador não" do
    gestor = User.create!(name: "Gil Gestor", email_address: "gil@example.com", password: "password123")
    @project.memberships.create!(user: gestor, role: "gestor", accepted_at: Time.current)
    assert Permission.new(gestor, @project).can_add_area?
    assert_not Permission.new(users(:two), @project).can_add_area?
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

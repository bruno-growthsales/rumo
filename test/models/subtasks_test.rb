require "test_helper"

# Subtarefas em níveis (card filho) e período (início e prazo) em todo card.
class SubtasksTest < ActiveSupport::TestCase
  setup do
    @project = build_project(admin: users(:one))
    as users(:one)
    @root = @project.cards.create!(title: "Lançar app", area: @project.areas.first)
  end

  test "filho só com o pai herda projeto e área" do
    child = Card.create!(title: "Tela de login", parent: @root)
    assert_equal @project.id, child.project_id
    assert_equal @root.area_id, child.area_id
    assert_equal [ child ], @root.children.to_a
    assert_includes @root.activity_logs.pluck(:what), "child.created"
  end

  test "não aceita pai de outro projeto" do
    other = build_project(admin: users(:one)).cards.create!(title: "Fora")
    card = @project.cards.new(title: "X", parent: other)
    assert_not card.valid?
    assert card.errors.of_kind?(:parent, :other_project)
  end

  test "barra ciclos em qualquer nível" do
    a = @project.cards.create!(title: "A", parent: @root)
    b = @project.cards.create!(title: "B", parent: a)
    assert_equal [ a.id, b.id ].sort, @root.descendant_ids.sort
    assert_equal [ a, @root ], b.ancestors

    @root.parent = b
    assert_not @root.valid?
    assert @root.errors.of_kind?(:parent, :cycle)
    a.parent = a
    assert_not a.valid?
  end

  test "mudar o pai entra no histórico com o título" do
    a = @project.cards.create!(title: "A")
    a.update!(parent: @root)
    log = a.activity_logs.reorder(:seq).last
    assert_equal [ "field.parent_id", nil, "Lançar app" ], [ log.what, log.from_value, log.to_value ]
  end

  test "progresso do pai conta filhos finalizados e ignora cancelados" do
    @project.update!(flow: "tasks")
    a = @project.cards.create!(title: "A", parent: @root)
    @project.cards.create!(title: "B", parent: @root)
    c = @project.cards.create!(title: "C", parent: @root)
    sol = @root.solutions.create!(title: "Passo solto")
    sol.update!(done: true)
    a.move_to!(4)
    c.cancel!("não precisa")
    assert_equal [ 2, 3 ], @root.reload.progress
  end

  test "cancelar o pai com os filhos cancela os abertos em todos os níveis" do
    a = @project.cards.create!(title: "A", parent: @root)
    b = @project.cards.create!(title: "B", parent: a)
    @root.cancel!("mudou o plano", with_children: true)
    assert [ @root, a, b ].map(&:reload).all?(&:canceled?)
  end

  test "cancelar só o pai deixa os filhos" do
    a = @project.cards.create!(title: "A", parent: @root)
    @root.cancel!("mudou o plano")
    assert a.reload.idea?
  end

  test "prazo não pode ser antes do início e as datas entram no histórico" do
    card = @project.cards.new(title: "X", starts_on: Date.new(2027, 1, 10), due_date: Date.new(2027, 1, 5))
    assert_not card.valid?
    assert card.errors.of_kind?(:due_date, :before_start)

    @root.update!(starts_on: Date.new(2027, 1, 10), due_date: Date.new(2027, 1, 20))
    whats = @root.activity_logs.pluck(:what, :to_value)
    assert_includes whats, [ "field.starts_on", "2027-01-10" ]
    assert_includes whats, [ "field.due_date", "2027-01-20" ]
    assert @project.activity_intact?
  end

  test "filho nunca fica em projeto diferente do pai" do
    child = @project.cards.create!(title: "Filho", parent: @root)
    child.project = build_project(admin: users(:one))
    assert_not child.valid?
    assert child.errors.of_kind?(:parent, :other_project)
    other = build_project(admin: users(:one))
    assert_not Card.new(title: "X", project: other, parent: @root).valid?
  end
end

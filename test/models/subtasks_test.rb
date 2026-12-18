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
    a.move_to!(4)
    c.cancel!("não precisa")
    assert_equal [ 1, 2 ], @root.reload.progress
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

  test "árvore em três níveis: cada nível cria no fim da lista e conta o progresso" do
    a = @root.add_subtask!(title: "Site")
    b = @root.add_subtask!(title: "App")
    a1 = a.add_subtask!(title: "Textos")
    a1x = a1.add_subtask!(title: "Revisar textos")
    assert_equal [ a, b ], @root.reload.children.to_a
    assert_equal [ [ a1 ], [ a1x ] ], [ a.children.to_a, a1.children.to_a ]
    assert_equal [ @root.area_id ] * 3, [ a1.area_id, a1x.area_id, b.area_id ]
    a1x.check!(true)
    assert_equal [ [ 1, 1 ], [ 0, 1 ], [ 0, 2 ] ], [ a1.reload.progress, a.reload.progress, @root.reload.progress ]
    assert @project.activity_intact?
  end

  test "caixinha finaliza em qualquer fluxo e desmarcar volta para a etapa registrada" do
    sub = @root.add_subtask!(title: "Tela de login")
    sub.update_columns(stage: Card.stages[:executing])
    assert_equal "strict", @project.lock_mode
    sub.check!(true)
    assert sub.reload.finished?, "no modo trava também: a caixinha não passa pelas travas"
    sub.check!(false)
    assert sub.reload.executing?
    sub.cancel!("não precisa")
    assert_equal sub, sub.check!(true)
    assert sub.reload.canceled?, "cancelada não se marca"
  end

  test "reordena só as irmãs" do
    a, b, c = %w[A B C].map { @root.add_subtask!(title: it) }
    other = b.add_subtask!(title: "Neta")
    @root.reorder_children!([ c.id, a.id, b.id, other.id ])
    assert_equal %w[C A B], @root.reload.children.map(&:title)
    assert_equal b.id, other.reload.parent_id
  end
end

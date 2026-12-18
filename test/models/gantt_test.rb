require "test_helper"

# Cronograma: caminho crítico (CPM sobre fim → início com folga), conflitos de datas
# e empurrar as sucessoras pelas datas mais cedo.
class GanttTest < ActiveSupport::TestCase
  setup do
    as users(:one)
    @project = build_project(lock_mode: "free")
    @d = Date.new(2027, 1, 4)
    card = ->(title, from, to) { @project.cards.create!(title:, area: @project.areas.first, starts_on: from && @d + from, due_date: to && @d + to) }
    @a = card.("Contratar fornecedor", 0, 4)
    @b = card.("Implantar sistema", 5, 9)
    @c = card.("Treinar equipe", 12, 14)
    @solo = card.("Comprar cadeiras", 0, 2)
    @a.link_to!(@b, kind: "blocks")
    @b.link_to!(@c, kind: "blocks", lag_days: 2)
  end

  def gantt = Gantt.new(@project.cards.reload)

  test "caminho crítico segue a cadeia sem folga até o fim" do
    assert_equal [ @a.id, @b.id, @c.id ], gantt.critical_ids
    assert_equal @d + 14, gantt.finish
    assert_not_includes gantt.critical_ids, @solo.id
  end

  test "folga tira do caminho crítico; ss não entra no cálculo" do
    # c começa dois dias depois do que b permite: a e b ganham folga, c continua crítico.
    @c.update!(starts_on: @d + 14, due_date: @d + 16)
    assert_equal [ @c.id ], gantt.critical_ids
    ss = @project.cards.create!(title: "Divulgar", area: @project.areas.first, starts_on: @d, due_date: @d + 20)
    @a.link_to!(ss, kind: "blocks", dependency: "ss")
    assert_equal [ ss.id ], gantt.critical_ids
  end

  test "card sem data fica fora do cálculo e cancelado some" do
    undated = @project.cards.create!(title: "Sem data", area: @project.areas.first)
    @c.link_to!(undated, kind: "blocks")
    data = gantt.to_h
    assert_nil data[:tasks].find { it[:id] == undated.id }[:starts_on]
    assert_equal [ @a.id, @b.id, @c.id ], data[:critical_path]
    @solo.cancel!("não precisa")
    assert_nil gantt.to_h[:tasks].find { it[:id] == @solo.id }
  end

  test "conflito quando o início vem antes do que as dependências permitem" do
    assert_empty gantt.conflicts
    @b.update!(starts_on: @d + 3, due_date: @d + 7)
    conflict = gantt.conflicts[@b.id]
    assert_equal @d + 5, conflict[:starts_on]
    assert_equal({ startsOn: (@d + 5).iso8601, dueDate: (@d + 9).iso8601 }, gantt.to_client[:conflicts][@b.id])
  end

  test "empurrar dependentes leva as sucessoras às datas mais cedo, com histórico em cada card" do
    Current.via = "gantt"
    @a.update!(due_date: @d + 7)
    plan = @a.dependents_plan
    assert_equal [ @b.id, @c.id ], plan.map { it[:card].id }
    assert_equal [ @d + 8, @d + 12 ], plan.first.values_at(:starts_on, :due_date)
    # c começa 1 + 2 dias depois do novo fim de b, mantendo os 2 dias de duração.
    assert_equal [ @d + 15, @d + 17 ], plan.last.values_at(:starts_on, :due_date)

    @a.push_dependents!(plan)
    assert_equal [ @d + 8, @d + 12 ], [ @b.reload.starts_on, @b.due_date ]
    assert_equal [ @d + 15, @d + 17 ], [ @c.reload.starts_on, @c.due_date ]
    assert_equal [ @d, @d + 2 ], [ @solo.reload.starts_on, @solo.due_date ]
    log = @c.activity_logs.find_by!(what: "field.starts_on")
    assert_equal [ (@d + 12).iso8601, (@d + 15).iso8601, "gantt" ], [ log.from_value, log.to_value, log.via ]
    assert @project.activity_intact?
    assert_empty @a.dependents_plan, "nada mais a empurrar"
  ensure
    Current.via = nil
  end

  test "não empurra sucessora finalizada nem quem já está depois do permitido" do
    @c.update!(starts_on: @d + 30, due_date: @d + 31)
    @a.update!(due_date: @d + 6)
    assert_equal [ @b.id ], @a.dependents_plan.map { it[:card].id }
    @b.update_columns(stage: Card.stages[:finished])
    assert_empty @a.dependents_plan
  end

  test "card só com prazo muda só o prazo" do
    only_due = @project.cards.create!(title: "Entrega", area: @project.areas.first, due_date: @d + 2)
    @a.link_to!(only_due, kind: "blocks")
    step = @a.dependents_plan.find { it[:card].id == only_due.id }
    assert_equal({ due_date: @d + 5 }, step.except(:card))
  end
end

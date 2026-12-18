require "test_helper"

# 5 Porquês: cadeia de até cinco por quês no card, causa raiz e a trava da Ideia.
class WhyTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  setup do
    as users(:one)
    @project = build_project
    @card = @project.cards.create!(title: "Pedidos se perdem", impact: "Nenhum perdido", area: @project.areas.first)
    @card.solutions.create!(title: "Canal único", impact: 9, confidence: 8, ease: 7)
  end

  test "até cinco por quês, em ordem, validado no modelo" do
    5.times { |i| @card.add_why!("Motivo #{i + 1}") }
    assert_equal (0..4).to_a, @card.whys.reload.map(&:position)
    error = assert_raises(ActiveRecord::RecordInvalid) { @card.add_why!("Sexto") }
    assert_match "5", error.record.errors.full_messages.to_sentence
    assert_equal 5, @card.whys.reload.size
    assert_raises(ActiveRecord::RecordInvalid) { @card.add_why!("  ") }
  end

  test "sem marca vale o último; marcado vale o marcado; só um por card" do
    a = @card.add_why!("Ninguém confere a caixa")
    b = @card.add_why!("Não há dono do canal")
    assert_equal b.body, @card.reload.root_cause
    a.mark_root!
    assert_equal a.body, @card.reload.root_cause
    b.reload.mark_root!
    assert_equal [ b.id ], @card.whys.reload.select(&:root).map(&:id)
    b.mark_root!(false)
    assert_equal b.body, @card.reload.root_cause
  end

  test "remover sobe os de baixo e muda a causa se era ela" do
    a = @card.add_why!("A")
    b = @card.add_why!("B")
    c = @card.add_why!("C")
    b.mark_root!
    b.reload.remove!
    assert_equal [ [ a.id, 0 ], [ c.id, 1 ] ], @card.whys.reload.map { [ it.id, it.position ] }
    assert_equal "C", @card.reload.root_cause
  end

  test "histórico com chaves e valores neutros, cadeia intacta" do
    a = @card.add_why!("Ninguém confere")
    @card.add_why!("Sem dono")
    a.change!("Ninguém confere a caixa")
    a.mark_root!
    @card.whys.last.remove!
    logs = @card.activity_logs.where("what LIKE 'why.%' OR what = 'field.root_cause'").order(:seq).map { [ it.what, it.from_value, it.to_value ] }
    assert_equal [
      [ "why.added", "1", "Ninguém confere" ],
      [ "why.added", "2", "Sem dono" ],
      [ "why.changed", "Ninguém confere", "Ninguém confere a caixa" ],
      [ "field.root_cause", "Sem dono", "Ninguém confere a caixa" ],
      [ "why.removed", "2", "Sem dono" ]
    ], logs
    assert @project.activity_intact?
  end

  test "trava root_cause só no fluxo de problemas com a opção ligada" do
    assert_not_includes @card.requirements.map { it[:key] }, "root_cause"
    @project.update!(require_root_cause: true)
    @card.reload
    req = @card.requirements.find { it[:key] == "root_cause" }
    assert_not req[:ok]
    assert_equal "root_cause", req[:field]
    # Modo trava: não sai da Ideia sem causa raiz.
    assert_equal 0, @card.move_to!(1)
    @card.add_why!("Ninguém confere a caixa")
    assert_equal 1, @card.reload.move_to!(1)
  end

  test "trava não vale em subtarefa nem no fluxo de tarefas" do
    @project.update!(require_root_cause: true)
    child = @card.add_subtask!(title: "Levantar pedidos")
    assert_not_includes child.requirements.map { it[:key] }, "root_cause"
    @project.update!(flow: "tasks")
    assert_empty @card.reload.requirements.select { it[:key] == "root_cause" }
  end

  test "mudança nos por quês avisa o quadro em tempo real" do
    assert_enqueued_with(job: InertiaRails::LiveBroadcastJob) { @card.add_why!("Ninguém confere") }
  end
end

require "test_helper"

# Ligações entre cards: tipos, ciclos, bloqueio por modo de trava, histórico e datas.
class CardLinkTest < ActiveSupport::TestCase
  setup do
    as users(:one)
    @project = build_project(lock_mode: "strict")
    @area = @project.areas.first
    @a = @project.cards.create!(title: "Contratar fornecedor", area: @area)
    @b = @project.cards.create!(title: "Implantar sistema", area: @area)
    @c = @project.cards.create!(title: "Treinar equipe", area: @area)
  end

  test "bloqueio nasce fs e entra no histórico dos dois cards com valores neutros" do
    link = @a.link_to!(@b, kind: "blocks", lag_days: 2)
    assert_equal "fs", link.dependency
    assert_equal "blocks:fs:2", @a.activity_logs.find_by!(what: "link.created").from_value
    log = @b.activity_logs.find_by!(what: "link.created")
    assert_equal "blocked_by:fs:2", log.from_value
    assert_equal @a.title, log.to_value
    assert @project.activity_intact?
  end

  test "blocked_by inverte o sentido; relates e duplicates não guardam tipo nem folga" do
    link = @a.link_to!(@b, kind: "blocked_by", dependency: "ss")
    assert_equal [ @b, @a ], [ link.from_card, link.to_card ]
    rel = @a.link_to!(@c, kind: "duplicates", dependency: "ff", lag_days: 3)
    assert_nil rel.dependency
    assert_equal 0, rel.lag_days
    assert_equal "duplicated_by", rel.code_for(@c)
  end

  test "não liga o card a ele mesmo, nem repete o par em qualquer sentido" do
    assert_raises(ActiveRecord::RecordInvalid) { @a.link_to!(@a, kind: "relates") }
    @a.link_to!(@b, kind: "relates")
    error = assert_raises(ActiveRecord::RecordInvalid) { @b.link_to!(@a, kind: "blocks") }
    assert error.record.errors.of_kind?(:to_card, :taken)
  end

  test "ciclo de bloqueios é recusado, inclusive indireto" do
    @a.link_to!(@b, kind: "blocks")
    @b.link_to!(@c, kind: "blocks", dependency: "ss")
    error = assert_raises(ActiveRecord::RecordInvalid) { @c.link_to!(@a, kind: "blocks") }
    assert error.record.errors.of_kind?(:to_card, :cycle)
    # Relacionado não forma ciclo.
    assert @c.link_to!(@a, kind: "relates").persisted?
  end

  test "tipos: fs espera o fim, ss o início; ff e sf travam só o fim" do
    @a.link_to!(@b, kind: "blocks", dependency: "fs")
    assert_equal [ @a.id ], @b.reload.blocked_by.map(&:from_card_id)
    @a.update_columns(stage: Card.stages[:executing])
    assert @b.reload.blocked?, "fs ainda espera o fim"

    ss = @project.cards.create!(title: "Ss", area: @area)
    @a.link_to!(ss, kind: "blocks", dependency: "ss")
    assert_not ss.reload.blocked?, "ss libera quando a predecessora começa"

    ff = @project.cards.create!(title: "Ff", area: @area)
    @c.link_to!(ff, kind: "blocks", dependency: "ff")
    assert_not ff.reload.blocked?, "ff não trava o começo"
    ff.update_columns(stage: Card.stages[:executing])
    assert ff.reload.blocked?, "ff trava o fim"

    @a.update_columns(stage: Card.stages[:finished])
    assert_not @b.reload.blocked?
  end

  test "predecessora cancelada não bloqueia" do
    @a.link_to!(@b, kind: "blocks")
    @a.cancel!("Desistimos")
    assert_not @b.reload.blocked?
  end

  test "trava: card bloqueado não entra em Executando" do
    card = planned_card(@project)
    @a.link_to!(card, kind: "blocks")
    assert_equal 1, card.reload.move_to!(2)
    assert_equal [ "blocked_by" ], card.missing.map { it[:key] }
    @a.update_columns(stage: Card.stages[:finished])
    assert_equal 2, card.reload.move_to!(2)
  end

  test "aviso: pede justificativa e registra o bloqueio no pulo" do
    @project.update!(lock_mode: "warn")
    card = planned_card(@project)
    @a.link_to!(card, kind: "blocks")
    error = assert_raises(Card::ReasonRequired) { card.reload.move_to!(2) }
    assert_equal [ "blocked_by" ], error.missing.map { it[:key] }
    assert_equal 2, card.move_to!(2, reason: "Fornecedor já confirmou")
    assert_equal "blocked_by", card.activity_logs.find_by!(what: "stage.skip").from_value
  end

  test "livre: move e só registra o que ficou para trás" do
    @project.update!(lock_mode: "free")
    card = planned_card(@project)
    @a.link_to!(card, kind: "blocks")
    assert_equal 2, card.reload.move_to!(2)
  end

  test "modo tarefas também respeita a trava de bloqueio" do
    @project.update!(flow: "tasks")
    @a.link_to!(@b, kind: "blocks")
    assert_equal 1, @b.reload.move_to!(2)
    assert_equal [ "blocked_by" ], @b.missing_until(2).map { it[:key] }
  end

  test "remover registra nos dois cards e libera" do
    link = @a.link_to!(@b, kind: "blocks")
    link.remove!
    assert_not @b.reload.blocked?
    assert_equal "blocked_by:fs:0", @b.activity_logs.find_by!(what: "link.removed").from_value
    assert @a.activity_logs.exists?(what: "link.removed")
    assert @project.activity_intact?
  end

  test "ligação entre projetos vai ao histórico de cada projeto" do
    other = build_project(admin: users(:one))
    x = other.cards.create!(title: "Do outro projeto", area: other.areas.first)
    x.link_to!(@a, kind: "blocks")
    assert @a.reload.blocked?
    assert other.activity_logs.exists?(what: "link.created", card: x)
    # O título do card de outro projeto não vai para o histórico.
    assert_equal "##{x.id}", @a.activity_logs.find_by!(what: "link.created").to_value
    assert_equal "##{@a.id}", x.activity_logs.find_by!(what: "link.created").to_value
    assert @project.activity_intact? && other.activity_intact?
  end

  test "datas mais cedo pelas dependências, sem mover nada" do
    d = Date.new(2027, 1, 10)
    @a.update!(starts_on: d, due_date: d + 4)
    @b.update!(starts_on: d, due_date: d + 2)
    @a.link_to!(@b, kind: "blocks", lag_days: 1)
    early = @b.reload.earliest_dates
    assert_equal d + 6, early[:starts_on]
    assert_equal d + 8, early[:due_date]
    assert early[:conflict]
    assert_equal d, @b.reload.starts_on, "não muda a data do card"

    # Em cadeia: c começa junto com b (ss), que já foi empurrado por a.
    @b.link_to!(@c, kind: "blocks", dependency: "ss")
    assert_equal d + 6, @c.reload.earliest_dates[:starts_on]

    # ff: termina depois do fim da predecessora, mantendo a duração.
    e = @project.cards.create!(title: "Fecha junto", area: @area, starts_on: d, due_date: d + 1)
    @a.link_to!(e, kind: "blocks", dependency: "ff")
    assert_equal({ starts_on: d + 3, due_date: d + 4, conflict: true }, e.reload.earliest_dates)

    # sf com antecipação.
    f = @project.cards.create!(title: "Antes", area: @area)
    @a.link_to!(f, kind: "blocks", dependency: "sf", lag_days: -2)
    assert_equal d - 2, f.reload.earliest_dates[:starts_on]

    assert_nil @a.reload.earliest_dates
  end
end

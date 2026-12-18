require "test_helper"

# Tempo tirado do histórico: os registros nascem das ações de verdade, em dias marcados.
class TimeReportTest < ActiveSupport::TestCase
  T0 = Time.zone.local(2026, 3, 2, 9)

  setup do
    @project = build_project(admin: users(:one), colaborador: users(:two), lock_mode: "free")
    @area = @project.areas.first
    as users(:one)
  end

  def at(days, &) = travel_to(T0 + days.days, &)

  def report(now: T0 + 20.days, **opts) = TimeReport.new(@project, from: T0.to_date - 1, now:, **opts)

  def row(report, card) = report.to_client[:rows].find { it[:id] == card.id }

  # Ideia 2d; Planejamento 3d + 1d (voltou); Executando 1d + 3d; Em medição 2d; finaliza no dia 12.
  def full_cycle
    card = at(0) { @project.cards.create!(title: "Pedidos se perdem", area: @area, owner: users(:one)) }
    sol = at(0) { card.add_solution!(title: "Canal único") }
    # Usar a ideia cria a subtarefa, com a pessoa da ideia como responsável.
    at(1) { sol.update!(assignee_ids: [ users(:two).id ]) }
    sub = at(1) { sol.use! }
    at(2) { card.move_to!(1) }
    at(5) { card.move_to!(2) }
    at(6) { card.move_to!(1) }
    at(7) { card.move_to!(2) }
    at(9) { sub.check!(true) }
    at(10) { card.move_to!(3) }
    at(12) { card.move_to!(4) }
    card
  end

  test "tempo por etapa soma as voltas; lead e cycle até Finalizado" do
    card = full_cycle
    r = row(report, card)
    assert_equal [ 2.0, 4.0, 4.0, 2.0 ], r[:stageDays]
    assert_equal 12.0, r[:leadDays]
    assert_equal 7.0, r[:cycleDays], "do primeiro Executando (dia 5) ao Finalizado (dia 12)"
    assert_nil r[:idleDays], "card finalizado não fica parado"

    summary = report.summary
    # Só o card de cima: a subtarefa que veio da ideia não entra nas médias.
    assert_equal 12.0, summary[:lead_time][:avg_days]
    assert_includes [ 1, 2 ], summary[:bottleneck][:stage]
  end

  test "cancelar encerra a contagem e reabrir começa de novo; cancelado não tem lead time" do
    card = at(0) { @project.cards.create!(title: "Boletos", area: @area) }
    at(1) { card.move_to!(2) }
    at(3) { card.cancel!("Sem verba") }
    at(4) { card.reopen! }
    r = row(report(now: T0 + 6.days), card.reload)
    assert_equal [ 3.0, 0.0, 2.0, 0.0 ], r[:stageDays], "Ideia: 1d antes + 2d depois de reabrir; nada no tempo cancelado"
    assert_nil r[:leadDays]
    assert_nil r[:cycleDays]
  end

  test "período recorta os trechos e só conta lead de quem finalizou dentro dele" do
    card = full_cycle
    r = TimeReport.new(@project, from: (T0 + 6.days).to_date, to: (T0 + 9.days).to_date, now: T0 + 20.days).to_client[:rows].find { it[:id] == card.id }
    # Dia 6 (00h) ao fim do dia 9: o recorte pega parte de Planejamento e de Executando.
    assert_operator r[:stageDays][0], :==, 0.0
    assert_operator r[:stageDays][2], :>, 0
    assert_nil r[:leadDays], "finalizou no dia 12, fora do período"
  end

  test "por pessoa: responsável pelo card conta todo o Executando; o da solução para quando conclui" do
    card = full_cycle
    people = row(report, card)[:people].to_h { [ it[:id], it[:execDays] ] }
    assert_equal 4.0, people[users(:one).id]
    # Executando de 5 a 6 e de 7 até concluir a solução no dia 9.
    assert_equal 3.0, people[users(:two).id]
    assert_equal [ card.id, card.children.sole.id ], report(person_id: users(:two).id).rows.map { it[:card].id }
  end

  test "parado: card aberto sem atividade há X dias" do
    old = at(0) { @project.cards.create!(title: "Esquecido", area: @area) }
    fresh = at(0) { @project.cards.create!(title: "Andando", area: @area) }
    at(18) { fresh.comments.create!(body: "Seguindo", user: users(:one)) }
    stale = report.stale
    assert_equal [ old.id ], stale.map { it[:id] }
    assert_equal 20, stale.first[:idle_days]
    assert_empty report(stale_days: 30).stale
  end

  test "estimado x real usa as horas lançadas" do
    card = at(0) { @project.cards.create!(title: "Relatório", area: @area, estimate_hours: 4) }
    at(1) { card.time_entries.create!(user: users(:one), started_at: Time.current, ended_at: 6.hours.from_now, source: "manual") }
    est = report.summary[:estimates].first
    assert_equal [ 4.0, 6.0, 50 ], est.values_at(:estimate_hours, :tracked_hours, :deviation_pct)
    assert_equal 6.0, report.summary[:people].find { it[:id] == users(:one).id }[:tracked_hours]
  end

  test "só lê: o histórico continua inteiro e do mesmo tamanho" do
    full_cycle
    before = @project.activity_logs.count
    report.summary
    report.to_client
    assert_equal before, @project.activity_logs.count
    assert @project.activity_intact?
  end

  test "estimativa entra no histórico com valor neutro" do
    card = @project.cards.create!(title: "Relatório", area: @area)
    card.update!(estimate_hours: 1.5)
    card.update!(estimate_hours: 8)
    log = card.activity_logs.where(what: "field.estimate_hours").order(:seq).last
    assert_equal [ "1.5", "8" ], [ log.from_value, log.to_value ]
  end
end

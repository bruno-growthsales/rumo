require "test_helper"

# Metas da empresa: cálculos das métricas, leituras que só acrescentam, histórico encadeado
# e propostas da IA (aceitar, descartar, desfazer lote).
class StrategyTest < ActiveSupport::TestCase
  setup do
    build_project(admin: users(:one))
    as(users(:one))
    @objective = Objective.create!(title: "1.000 clientes pagantes até dez/2027", due_on: Date.new(2027, 12, 31))
    @clients = @objective.metrics.create!(name: "Clientes pagantes", start_value: 320, target_value: 1000, due_on: Date.new(2027, 12, 31))
  end

  test "progresso, quanto falta e ritmo necessário" do
    today = Date.new(2026, 12, 18)
    @clients.record!(value: 410, on: today)
    assert_in_delta 90 / 680.0, @clients.progress, 0.0001
    assert_equal 590, @clients.remaining
    weeks = (Date.new(2027, 12, 31) - today) / 7.0
    assert_in_delta 590 / weeks, @clients.required_pace(today), 0.001
  end

  test "ritmo atual pela tendência das leituras e projeção de chegada" do
    start = Date.new(2026, 10, 1)
    [ 0, 7, 14, 21 ].each_with_index { |d, i| @clients.record!(value: 400 + i * 10, on: start + d) }
    assert_in_delta 10, @clients.current_pace, 0.001
    # Faltam 570 a 10 por semana: 57 semanas depois da última leitura.
    assert_equal start + 21 + 57 * 7, @clients.projection
    # 57 semanas depois de 22/10/2026 cai antes de dez/2027.
    assert @clients.on_pace?
  end

  test "métrica que precisa cair" do
    down = @objective.metrics.create!(name: "Cancelamentos", start_value: 10, target_value: 4, direction: "down", due_on: Date.current + 70)
    down.record!(value: 9, on: Date.current - 14)
    down.record!(value: 7, on: Date.current)
    assert_equal 3, down.remaining
    assert_in_delta 0.5, down.progress, 0.001
    assert_in_delta(-1, down.current_pace, 0.001)
    assert_equal Date.current + 21, down.projection
    assert down.on_pace?
  end

  test "sem leituras suficientes não há ritmo nem projeção" do
    @clients.record!(value: 400)
    assert_nil @clients.current_pace
    assert_nil @clients.projection
  end

  test "leitura mais recente da mesma data corrige a anterior" do
    @clients.record!(value: 400, on: Date.current)
    @clients.record!(value: 405, on: Date.current)
    assert_equal 405, @clients.reload.current_value
  end

  test "leituras só acrescentam" do
    reading = @clients.record!(value: 400)
    assert_raises(ActiveRecord::ReadOnlyRecord) { reading.update!(value: 1) }
    assert_raises(ActiveRecord::ReadOnlyRecord) { reading.destroy }
    assert_not MetricReading.new(metric: @clients, value: 1, read_on: Date.current + 1, author_name: "x").valid?
  end

  test "métrica com leituras não some; o objetivo também não" do
    @clients.record!(value: 400)
    assert_not @clients.destroy
    assert_not @objective.reload.destroy
    assert Metric.exists?(@clients.id)
  end

  test "alavancas sem iniciativa" do
    lever = @objective.metrics.create!(name: "Presença nas reuniões", target_value: 90, parent: @clients)
    assert_equal @objective.id, lever.objective_id
    assert_equal [ lever ], @objective.reload.idle_levers
    card = Project.first.cards.create!(title: "Lembrete de reunião", area: Project.first.areas.first)
    CardMetric.create!(card:, metric: lever)
    assert_empty @objective.reload.idle_levers
  end

  test "alavanca não pode ser mãe de si mesma nem de quem está acima" do
    lever = @objective.metrics.create!(name: "Leads", target_value: 10, parent: @clients)
    assert_not @clients.update(parent: lever)
    assert_not lever.update(parent_id: lever.id)
  end

  test "histórico próprio, encadeado e com valores neutros" do
    @objective.update!(status: "at_risk", due_on: Date.new(2028, 1, 31))
    @clients.update!(target_value: 1200)
    @clients.record!(value: 410, on: Date.new(2026, 12, 18))
    whats = StrategyLog.reorder(:seq).pluck(:what)
    assert_includes whats, "objective.field.status"
    assert_includes whats, "metric.field.target_value"
    status = StrategyLog.find_by(what: "objective.field.status")
    assert_equal [ "on_track", "at_risk" ], [ status.from_value, status.to_value ]
    assert_equal "2028-01-31", StrategyLog.find_by(what: "objective.field.due_on").to_value
    assert_equal [ "1000", "1200" ], StrategyLog.find_by(what: "metric.field.target_value").then { [ it.from_value, it.to_value ] }
    assert_equal "410@2026-12-18", StrategyLog.find_by(what: "reading.recorded").to_value
    assert StrategyLog.where(objective_id: @objective.id).count >= 5
    assert StrategyLog.intact?
    assert_raises(ActiveRecord::ReadOnlyRecord) { StrategyLog.last.update!(what: "x") }
  end

  test "cadeia adulterada é detectada, sem mexer no histórico dos projetos" do
    StrategyLog.where(seq: 1).update_all(to_value: "adulterado")
    assert_not StrategyLog.intact?
    assert Project.first.activity_intact?
  end

  test "proposta: aceitar, descartar e desfazer o lote só com o que ainda é proposta" do
    o = Objective.create!(title: "Margem de 30%", proposed: true, batch_id: "lote-1")
    kept = o.metrics.create!(name: "Margem", target_value: 30, proposed: true, batch_id: "lote-1")
    gone = o.metrics.create!(name: "Custo fixo", target_value: 10, proposed: true, batch_id: "lote-1")
    gone.record!(value: 12)
    other = @objective.metrics.create!(name: "Indicações", target_value: 50, proposed: true, batch_id: "lote-1")
    kept.accept!
    assert_not o.reload.proposed?, "aceitar a métrica aceita o objetivo dela"
    assert_raises(ActiveRecord::RecordNotDestroyed) { @clients.discard! }
    other.discard!
    assert_not Metric.exists?(other.id)

    # Sai só a métrica ainda proposta, com as leituras; o que foi aceito fica.
    assert_equal [ { batch_id: "lote-1", count: 1 } ], Strategy.pending_batches.map { it.slice(:batch_id, :count) }
    assert_equal 1, Strategy.undo_batch!("lote-1")
    assert_not Metric.exists?(gone.id)
    assert Objective.exists?(o.id)
    assert Metric.exists?(kept.id)
    assert StrategyLog.intact?
  end

  test "permissões: ler é ser membro; editar é strategist; dono do objetivo lança leitura" do
    outsider = User.create!(name: "Fora", email_address: "fora@example.com", password: "password123")
    assert_not StrategyPermission.new(outsider).can_read?
    perm = StrategyPermission.new(users(:one))
    assert perm.can_read?
    assert_not perm.can_edit?
    users(:one).update!(strategist: true)
    assert StrategyPermission.new(users(:one)).can_edit?
    build_project(admin: users(:two))
    @objective.update!(owner: users(:two))
    assert StrategyPermission.new(users(:two)).can_record?(@clients)
  end

  test "histórico do painel esconde propostas de quem não edita e ligações de projetos alheios" do
    alien = build_project(admin: users(:two))
    secret = alien.cards.create!(title: "Card secreto", area: alien.areas.first)
    CardMetric.create!(card: secret, metric: @clients)
    @objective.metrics.create!(name: "Métrica proposta", target_value: 1, proposed: true, batch_id: "b1")
    @objective.update!(status: "at_risk")

    labels = ->(user) { StrategyApi.new(user).objective(@objective.id)[:history].map { it[:label] } }
    reader = labels.(users(:one))
    assert_includes reader, @objective.title
    assert_not_includes reader, "Card secreto"
    assert_not_includes reader, "Métrica proposta"

    users(:one).update!(strategist: true)
    editor = labels.(users(:one))
    assert_includes editor, "Métrica proposta"
    assert_not_includes editor, "Card secreto"
    assert_includes labels.(users(:two)), "Card secreto"
    assert StrategyLog.intact?
  end
end

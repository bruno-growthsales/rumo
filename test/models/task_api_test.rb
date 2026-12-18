require "test_helper"

class TaskApiTest < ActiveSupport::TestCase
  setup do
    @project = build_project(admin: users(:one), colaborador: users(:two))
    @card = @project.cards.create!(title: "Pedidos se perdem", area: @project.areas.first)
    as users(:one)
    @api = TaskApi.new(users(:one))
  end

  test "filtra por pessoa e por atraso" do
    sol = @card.solutions.create!(title: "Canal único", impact: 9, confidence: 8, ease: 7)
    sol.update!(assignee_ids: [ users(:two).id ])
    other = @project.cards.create!(title: "Outro", area: @project.areas.first, due_date: Date.current - 2)
    assert_equal [ @card.id ], @api.tasks(person_id: users(:two).id)[:tasks].map { it[:id] }
    @project.update!(flow: "tasks")
    assert_equal [ other.id ], @api.tasks(late: true)[:tasks].map { it[:id] }
  end

  test "subtarefa: cria com passos, conclui passo e marca pronta" do
    @project.update!(flow: "tasks")
    sub = @api.add_subtask(task_id: @card.id, title: "Mapear canais", steps: [ "Listar", "Medir" ])
    assert sub[:in_use], "no modo tarefas a subtarefa nasce em uso"
    sub[:steps].each { |st| @api.set_step_done(subtask_id: sub[:id], step_id: st[:id], done: true) }
    assert Solution.find(sub[:id]).done
  end

  test "campo desconhecido não muda nada" do
    assert_raises(TaskApi::Error) { @api.update_task(id: @card.id, stage: 4) }
  end

  test "responsável fora do projeto é ignorado na subtarefa" do
    outsider = User.create!(name: "Fora", email_address: "fora@example.com", password: "senha-segura")
    sub = @api.add_subtask(task_id: @card.id, title: "Ideia", assignee_ids: [ outsider.id, users(:two).id ])
    assert_equal [ users(:two).id ], sub[:assignees].map { it[:id] }
  end

  test "create_task com pai herda o projeto e devolve datas e filhos" do
    child = @api.create_task(parent_id: @card.id, title: "Mapear", starts_on: "2027-02-01", due_date: "2027-02-10")
    assert_equal [ @project.id, @card.id, "2027-02-01", "2027-02-10" ], [ child[:project][:id], child[:parent_id], child[:starts_on], child[:due_date] ]
    assert_equal [ child[:id] ], @api.task(@card.id)[:children].map { it[:id] }
    assert_equal [ @card.id ], @api.tasks(query: "Pedidos")[:tasks].map { it[:id] }
  end

  test "create_many monta a árvore com ref numa transação" do
    result = @api.create_many(tasks: [
      { ref: "lanc", project_id: @project.id, title: "Lançamento" },
      { ref: "site", parent_ref: "lanc", title: "Site", due_date: "2027-03-01" },
      { parent_ref: "site", title: "Textos" },
      { parent_id: @card.id, title: "Filho de card antigo" }
    ])
    assert_equal 4, result[:created]
    ids = result[:tasks].to_h { [ it[:title], it[:id] ] }
    assert_equal ids["Lançamento"], Card.find(ids["Site"]).parent_id
    assert_equal ids["Site"], Card.find(ids["Textos"]).parent_id
    assert_equal @card.id, Card.find(ids["Filho de card antigo"]).parent_id
    assert Card.where(id: ids.values).all? { it.project_id == @project.id }
  end

  test "create_many desfaz tudo quando um item falha" do
    before = Card.count
    error = assert_raises(TaskApi::Error) do
      @api.create_many(tasks: [ { ref: "a", project_id: @project.id, title: "A" }, { parent_ref: "nada", title: "B" } ])
    end
    assert_match "parent_ref", error.message
    assert_equal before, Card.count

    assert_raises(TaskApi::Error) do
      @api.create_many(tasks: [ { ref: "a", project_id: @project.id, title: "A" }, { parent_ref: "a", title: "B", starts_on: "2027-01-10", due_date: "2027-01-01" } ])
    end
    assert_equal before, Card.count
  end

  test "create_many não cria em projeto de quem só lê" do
    reader = build_project(admin: users(:two), leitor: users(:one))
    assert_raises(TaskApi::Denied) { @api.create_many(tasks: [ { project_id: reader.id, title: "X" } ]) }
  end

  test "set_dates muda vários cards e desfaz se algum for inválido" do
    other = @project.cards.create!(title: "Outro")
    result = @api.set_dates(items: [ { id: @card.id, starts_on: "2027-01-01", due_date: "2027-01-31" }, { id: other.id, due_date: "2027-02-15" } ])
    assert_equal 2, result[:updated]
    assert_equal [ Date.new(2027, 1, 1), Date.new(2027, 1, 31) ], [ @card.reload.starts_on, @card.due_date ]
    assert_equal Date.new(2027, 2, 15), other.reload.due_date

    assert_raises(TaskApi::Error) { @api.set_dates(items: [ { id: other.id, due_date: "" }, { id: @card.id, due_date: "2026-12-01" } ]) }
    assert_equal Date.new(2027, 2, 15), other.reload.due_date
    assert_equal Date.new(2027, 1, 31), @card.reload.due_date
  end

  test "MCP só pendura card em pai que a pessoa pode editar e acessa" do
    @card.update_columns(stage: 1)
    api = TaskApi.new(users(:two))
    own = @project.cards.create!(title: "Do colaborador", creator: users(:two))
    assert_raises(TaskApi::Denied) { api.create_task(parent_id: @card.id, title: "Filho") }
    assert_raises(TaskApi::Denied) { api.create_many(tasks: [ { parent_id: @card.id, title: "Filho" } ]) }
    assert_raises(TaskApi::Denied) { api.update_task(id: own.id, parent_id: @card.id) }
    alien = build_project(admin: users(:one)).cards.create!(title: "Alheio")
    error = assert_raises(TaskApi::Error) { api.update_task(id: own.id, parent_id: alien.id) }
    assert_match "not found", error.message
    assert_nil own.reload.parent_id
  end
end

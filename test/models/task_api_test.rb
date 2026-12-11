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
end

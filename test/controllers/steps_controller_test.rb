require "test_helper"

# Checklist de passos no painel do card.
class StepsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @project = build_project(admin: users(:one), colaborador: users(:two))
    @card = @project.cards.create!(title: "Lançar app", area: @project.areas.first)
  end

  test "cria, renomeia, marca, reordena e remove com a origem no histórico" do
    sign_in_as users(:one)
    via = { "X-Rumo-Via" => "card" }
    post card_steps_path(@card), params: { step: { title: "Briefing", due_on: "2027-01-10", assignee_ids: [ users(:two).id ] } }, headers: via
    post card_steps_path(@card), params: { step: { title: "Revisão" } }, headers: via
    a, b = @card.reload.steps
    assert_equal [ "Briefing", [ users(:two) ] ], [ a.title, a.assignees.to_a ]
    patch step_path(a), params: { step: { title: "Briefing final" } }, headers: via
    post toggle_step_path(a), headers: via
    post reorder_card_steps_path(@card), params: { ids: [ b.id, a.id ] }, headers: via
    assert_equal [ [ "Revisão", false ], [ "Briefing final", true ] ], @card.reload.steps.map { [ it.title, it.done ] }
    delete step_path(b), headers: via
    assert_equal [ "Briefing final" ], @card.reload.steps.map(&:title)
    assert_equal [ "card" ], @card.activity_logs.where("what LIKE 'step.%'").pluck(:via).uniq
  end

  test "transforma o passo em subtarefa e volta com o card aberto" do
    step = @card.steps.create!(title: "Tela de login")
    sign_in_as users(:one)
    assert_difference -> { @card.children.count } => 1 do
      post to_subtask_step_path(step), headers: { "X-Rumo-Via" => "card" }
    end
    assert_redirected_to project_path(@project, card: @card.id)
    assert_not Step.exists?(step.id)
  end

  test "passo de card de outro projeto não aparece" do
    alien = build_project(admin: users(:two)).cards.create!(title: "Segredo")
    step = alien.steps.create!(title: "Oculto")
    sign_in_as users(:one)
    post toggle_step_path(step)
    assert_response :not_found
    post card_steps_path(alien), params: { step: { title: "Intruso" } }
    assert_response :not_found
    assert_not step.reload.done
  end

  test "leitor não cria nem marca passo" do
    reader = User.create!(name: "Leitora", email_address: "leitora@example.com", password: "senha-segura")
    @project.memberships.create!(user: reader, role: "leitor", accepted_at: Time.current)
    step = @card.steps.create!(title: "Ler")
    sign_in_as reader
    assert_no_difference -> { Step.count } do
      post card_steps_path(@card), params: { step: { title: "Não" } }
    end
    post toggle_step_path(step)
    assert_not step.reload.done
  end
end

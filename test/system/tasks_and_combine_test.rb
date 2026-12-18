require "application_system_test_case"

# Modo tarefas (sem ICE, sem travas) e escolha de projetos no mesmo quadro.
class TasksAndCombineTest < ApplicationSystemTestCase
  setup do
    @tasks = Project.create_from_template!(name: "Agenda", template: "tasks", admin: users(:one))
    @finance = build_project(admin: users(:one))
    @finance.update!(name: "Financeiro")
    @third = build_project(admin: users(:one))
    @third.update!(name: "Zeladoria")
    @finance.cards.create!(title: "Boletos vencem", area: @finance.areas.first)
    @third.cards.create!(title: "Lâmpada queimada", area: @third.areas.first)
  end

  test "tarefa nasce com prazo, anda livre e o ICE não aparece" do
    sign_in users(:one)
    visit project_path(@tasks)
    assert_no_selector "header nav a", text: "Decidir"
    click_on "Nova tarefa"
    within("[role=dialog]") do
      fill_in "Qual é a tarefa?", with: "Enviar proposta"
      fill_in "Prazo", with: "2026-12-20"
      click_on "Criar tarefa"
    end
    assert_selector "[role=dialog] h2", text: "Enviar proposta"
    assert_text "Subtarefas"
    assert_no_text "Nota ICE"
    click_on "Ir pra Planejamento"
    assert_text "Movido pra Planejamento"
    card = @tasks.cards.find_by!(title: "Enviar proposta")
    assert_equal Date.new(2026, 12, 20), card.due_date
    assert card.reload.planning?
  end

  test "escolhe dois projetos para ver juntos" do
    sign_in users(:one)
    visit project_path(@finance)
    find("[aria-label='Projeto: Financeiro']").click
    find("[role=option]", text: "Escolher projetos…").click
    within("[role=dialog]") do
      find("label", text: "Zeladoria").click
      click_on "Ver juntos"
    end
    assert_current_path "/projects/todos"
    assert_text "Boletos vencem"
    assert_no_text "Lâmpada queimada"
    assert_selector "[aria-label='Projeto: 2 projetos']"
    # A escolha fica guardada entre as telas.
    click_on "Meu trabalho"
    assert_current_path "/projects/todos/fazer"
    assert_selector "[aria-label='Projeto: 2 projetos']"
  end

  test "Fazer mostra tarefa sem subtarefas e concluir leva para Finalizado" do
    task = @tasks.cards.create!(title: "Pagar o aluguel", owner: users(:one), due_date: Date.current - 1)
    other = @tasks.cards.create!(title: "Revisar contrato", stage: :planning)
    other.add_subtask!({ title: "Ler cláusulas", owner_id: users(:one).id, due_date: Date.current + 3 }, creator: users(:one))
    sign_in users(:one)
    visit "/projects/#{@tasks.id}/fazer"
    assert_text "Pagar o aluguel"
    assert_text "Ler cláusulas"
    assert_text "atrasada desde"
    find("[role=checkbox][aria-label='Concluir Pagar o aluguel']").click
    assert_text "Movido pra Finalizado"
    assert_no_text "Pagar o aluguel"
    assert task.reload.finished?
  end
end

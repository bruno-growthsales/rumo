require "application_system_test_case"

# Cronograma: arrastar a barra muda as datas (com origem gantt), teclado faz o mesmo,
# empurrar dependentes move a sucessora e card sem data ganha datas pela faixa "Sem data".
class GanttTest < ApplicationSystemTestCase
  setup do
    @project = build_project(admin: users(:one), lock_mode: "free")
    as users(:one)
    area = @project.areas.first
    @d = Date.current
    @a = @project.cards.create!(title: "Contratar fornecedor", area:, starts_on: @d, due_date: @d + 4)
    @b = @project.cards.create!(title: "Implantar sistema", area:, starts_on: @d + 5, due_date: @d + 9)
    @kid = @project.cards.create!(title: "Cotar preços", area:, parent: @a, starts_on: @d + 1, due_date: @d + 2)
    @undated = @project.cards.create!(title: "Escolher local", area:)
    @a.link_to!(@b, kind: "blocks")
    Current.reset
  end

  def bar(card) = find("[data-card-id='#{card.id}']")

  # Espera o servidor gravar o que o navegador mandou.
  def eventually(&check) = Timeout.timeout(5) { sleep 0.2 until check.call }

  test "arrastar a barra move as datas e o histórico guarda a origem" do
    sign_in users(:one)
    click_on "Cronograma"
    assert_current_path "/projects/#{@project.id}/cronograma"
    assert_text "O que segura o prazo?"
    assert_selector "[data-card-id='#{@a.id}'][data-critical]"
    assert_selector "[data-card-id='#{@b.id}'][data-critical]"

    # Escala Dia: 32 px por dia. Dois dias para a direita.
    bar(@a).base.drag_by(64, 0, steps: 4, scroll: false)
    assert_selector "[aria-label^='Contratar fornecedor: #{@d.day + 2}']", wait: 5
    eventually { @a.reload.starts_on != @d }
    assert_equal [ @d + 2, @d + 6 ], [ @a.starts_on, @a.due_date ]
    assert_equal "gantt", @a.activity_logs.find_by!(what: "field.starts_on").via
    # Sem empurrar, a sucessora fica e aparece em conflito.
    assert_equal @d + 5, @b.reload.starts_on
    assert_selector "[data-card-id='#{@b.id}'][data-conflict]"
  end

  test "teclado muda o prazo e empurrar dependentes leva a sucessora junto" do
    sign_in users(:one)
    visit "/projects/#{@project.id}/cronograma"
    find("#gantt-push").click
    bar(@a).send_keys([ :shift, :right ])
    eventually { @a.reload.due_date != @d + 4 }
    assert_equal @d + 5, @a.due_date
    eventually { @b.reload.starts_on != @d + 5 }
    assert_equal [ @d + 6, @d + 10 ], [ @b.starts_on, @b.due_date ]
    assert_no_selector "[data-conflict]"

    # Hierarquia recolhível.
    assert_selector "[data-card-id='#{@kid.id}']"
    click_on "Recolher Contratar fornecedor"
    assert_no_selector "[data-card-id='#{@kid.id}']"
    click_on "Mostrar subtarefas de Contratar fornecedor"
    assert_selector "[data-card-id='#{@kid.id}']"

    # Card sem data: a faixa "Sem data" dá as datas de hoje.
    within("section", text: "Sem data") { click_on "Definir datas de Escolher local (hoje)" }
    assert_selector "[data-card-id='#{@undated.id}']"
    assert_equal [ Date.current, Date.current ], [ @undated.reload.starts_on, @undated.due_date ]
  end
end

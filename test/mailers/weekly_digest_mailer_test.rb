require "test_helper"

# Resumo semanal: o que a pessoa fez, o que está em andamento e em risco, e as metas, no idioma dela.
class WeeklyDigestMailerTest < ActionMailer::TestCase
  setup do
    @project = build_project(admin: users(:one), colaborador: users(:two))
    as users(:one)
    @card = planned_card(@project)
    @card.move_to!(2)
    @late = @project.cards.create!(title: "Contrato atrasado", area: @project.areas.first, owner: users(:one), due_date: Date.current - 3)
    @late.update_columns(stage: Card.stages[:executing])
    objective = Objective.create!(title: "1.000 clientes pagantes", due_on: Date.current + 365)
    metric = objective.metrics.create!(name: "Clientes pagantes", unit: "clientes", start_value: 0, target_value: 1000, due_on: Date.current + 365)
    metric.record!(value: 100, on: Date.current - 14)
    metric.record!(value: 200, on: Date.current)
    Current.reset
  end

  test "em pt-BR: feito, em andamento, em risco, metas e link" do
    users(:one).update!(locale: nil)
    mail = WeeklyDigestMailer.weekly(users(:one))
    text = mail.text_part.body.to_s
    html = mail.html_part.body.to_s

    assert_equal [ "one@example.com" ], mail.to
    assert_match "Rumo: seu resumo da semana", mail.subject
    assert_match "Em andamento", text
    assert_match "Pedidos se perdem (Teste)", text
    assert_match "Atrasado, parado ou em risco", text
    assert_match "Contrato atrasado (Teste): atrasado desde #{Fmt.date(Date.current - 3)}", text
    assert_match "Metas da empresa", text
    assert_match "Clientes pagantes: 200 de 1.000 clientes", text
    assert_match "ritmo atual 50 clientes/semana", text
    assert_match "http://example.com/", text
    assert_match "#3346C8", html
    assert_no_match(/<img/, html)
  end

  test "em inglês e em espanhol" do
    users(:one).update!(locale: "en")
    text = WeeklyDigestMailer.weekly(users(:one)).text_part.body.to_s
    assert_match "In progress", text
    assert_match "overdue since", text
    assert_match "Company goals", text
    assert_match "200 of 1,000 clientes", text

    users(:one).update!(locale: "es")
    mail = WeeklyDigestMailer.weekly(users(:one))
    assert_match "Rumo: tu resumen de la semana", mail.subject
    text = mail.text_part.body.to_s
    assert_match "En curso", text
    assert_match "Metas de la empresa", text
    assert_match "Abrir Rumo", text
  end

  test "feito na semana e status postado entram com o projeto" do
    as users(:one)
    @card.children.first.check!(true)
    StatusUpdate.post!(card: @card, user: users(:one), health: "off_track", note: "Sem verba")
    Current.reset
    text = WeeklyDigestMailer.weekly(users(:one)).text_part.body.to_s
    assert_match "Feito na semana", text
    assert_match "Canal único (Teste): foi para Finalizado", text
    assert_match "Você postou 1 atualização de status.", text
    assert_match "Pedidos se perdem (Teste): marcado fora do prazo", text
  end

  test "quem não tem nada na semana fica com o resumo vazio" do
    nobody = User.create!(name: "Sem Projeto", email_address: "nobody@example.com", password: "password123")
    assert WeeklyDigest.new(nobody).empty?
    # Membro sem trabalho e sem meta que andou na semana também.
    lonely = User.create!(name: "Leitor", email_address: "leitor@example.com", password: "password123")
    @project.memberships.create!(user: lonely, role: "leitor", accepted_at: Time.current)
    travel 15.days do
      assert WeeklyDigest.new(lonely).empty?
    end
    assert_not WeeklyDigest.new(lonely).empty?, "meta com leitura na semana conta"
  end
end

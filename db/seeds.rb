# Dados de exemplo para conhecer o Rumo. Rode com: bin/rails db:seed
# Login: ana@exemplo.com / senha-de-teste
# Nunca em produção: o db:prepare do primeiro deploy roda os seeds, e estas
# contas têm senha pública. Para uma demonstração, SEED_DEMO=1.
return if Rails.env.production? && ENV["SEED_DEMO"] != "1"
return if User.exists?(email_address: "ana@exemplo.com")

I18n.locale = :"pt-BR"

today = Date.current
d = ->(n) { today + n }

people = {
  ana: User.create!(name: "Ana Souza", email_address: "ana@exemplo.com", password: "senha-de-teste", color: "terracota", job: "Diretora de operações"),
  caio: User.create!(name: "Caio Lima", email_address: "caio@exemplo.com", password: "senha-de-teste", color: "azul", job: "Líder comercial"),
  bia: User.create!(name: "Bia Rocha", email_address: "bia@exemplo.com", password: "senha-de-teste", color: "verde", job: "Líder de atendimento"),
  davi: User.create!(name: "Davi Costa", email_address: "davi@exemplo.com", password: "senha-de-teste", color: "dourado", job: "Analista de operações")
}
Current.via = "new_problem"

project = Project.create_from_template!(name: "Exemplo · Empresa", template: "company", admin: people[:ana])
{ caio: "gestor", bia: "colaborador", davi: "colaborador" }.each { |k, role| project.memberships.create!(user: people[k], role:, accepted_at: Time.current) }
area = ->(name) { project.areas.find_by!(name:) }

as = ->(user) { Current.session = user.sessions.create!(user_agent: "seed", ip_address: "127.0.0.1") }
as.(people[:ana])

idea = lambda do |area_name, title, impact, ideas|
  card = project.cards.create!(title:, impact:, area: area.(area_name), creator: people[:ana])
  ideas.each { |t, ice| card.solutions.create!(title: t, impact: ice[0], confidence: ice[1], ease: ice[2]) }
  card
end

idea.("Financeiro", "Boletos vencem sem nenhum aviso", "Receber mais pagamentos em dia",
      [ [ "Avisar o vencimento do boleto por mensagem", [ 8, 8, 8 ] ], [ "Ligar para quem atrasa mais de 5 dias", [ 6, 5, 3 ] ] ])
idea.("Comercial", "Orçamentos demoram dias pra sair", "Fechar mais propostas",
      [ [ "Responder orçamentos em até 2 horas", [ 9, 4, 5 ] ], [ "Modelo pronto de orçamento", [ 7, 7, 9 ] ] ])

# Planejamento
plan = idea.("Atendimento", "Cada pessoa atende de um jeito", "Atendimento com o mesmo padrão", [ [ "Criar roteiro de primeiro contato", [ 7, 9, 9 ] ] ])
plan.move_to!(1)
plan.update!(owner: people[:bia], exec_area: area.("Atendimento"), kpi: "Nota do atendimento, via pesquisa")
# Usar a ideia cria a subtarefa; dentro dela, subtarefas menores (o antigo "passo").
sol = plan.solutions.first
sol.update!(assignee_ids: [ people[:bia].id ])
sub = sol.use!
sub.add_subtask!(title: "Ouvir dez atendimentos", owner_id: people[:bia].id, starts_on: d.(6), due_date: d.(10))
sub.add_subtask!(title: "Escrever o roteiro", owner_id: people[:bia].id, starts_on: d.(11), due_date: d.(20))

# Executando, com um passo atrasado
run = idea.("Operações", "Pedidos chegam por quatro canais e se perdem", "Nenhum pedido esquecido", [ [ "Centralizar pedidos em um só canal", [ 9, 9, 7 ] ], [ "Planilha compartilhada", [ 5, 6, 9 ] ] ])
run.move_to!(1)
run.update!(owner: people[:ana], exec_area: area.("Operações"), kpi: "Pedidos perdidos por mês, via planilha", goal: "2 ou menos", measure_start: d.(13), measure_end: d.(44))
main = run.solutions.first
main.update!(assignee_ids: [ people[:davi].id ], ready_criteria: "Todos os pedidos entram pelo formulário", fallback_plan: "Voltar ao e-mail único", due_on: d.(3))
sub = main.use!
sub.add_subtask!(title: "Mapear os canais atuais", owner_id: people[:davi].id, starts_on: d.(-7), due_date: d.(-4)).check!(true)
sub.add_subtask!(title: "Configurar o formulário único", owner_id: people[:davi].id, starts_on: d.(-3), due_date: d.(-1))
sub.add_subtask!(title: "Avisar os clientes", owner_id: people[:ana].id, starts_on: d.(0), due_date: d.(3))
run.reload.move_to!(2)

# Em medição
meas = idea.("Administrativo", "Cada contrato é escrito do zero", "Contrato pronto mais rápido", [ [ "Adotar um modelo único de contrato", [ 7, 10, 9 ] ] ])
meas.move_to!(1)
meas.update!(owner: people[:caio], exec_area: area.("Administrativo"), kpi: "Dias até a assinatura, via contratos", goal: "3 dias ou menos", measure_start: d.(-31), measure_end: d.(-1))
meas.solutions.first.update!(assignee_ids: [ people[:caio].id ], due_on: d.(-33))
meas_sub = meas.solutions.first.use!
meas.reload.move_to!(2)
meas_sub.check!(true)
meas.update!(delivery: "Modelo publicado na pasta do time")
meas.reload.move_to!(3)

# Finalizado
fin = idea.("Comercial", "30% dos clientes faltam às reuniões comerciais", "Aumentar a presença e as vendas", [ [ "Enviar lembrete por WhatsApp 24h antes", [ 8, 7, 9 ] ] ])
fin.move_to!(1)
fin.update!(owner: people[:caio], exec_area: area.("Comercial"), kpi: "% de presença nas reuniões, via agenda", goal: "85% ou mais", measure_start: d.(-90), measure_end: d.(-60))
fin.solutions.first.update!(assignee_ids: [ people[:caio].id ], due_on: d.(-92))
fin_sub = fin.solutions.first.use!
fin.reload.move_to!(2)
fin_sub.check!(true)
fin.update!(delivery: "Lembrete automático ativo")
fin.reload.move_to!(3)
fin.update!(result_real: "91%", hit: "hit", learned: "Manter o lembrete e testar um segundo envio 2h antes.")
fin.reload.move_to!(4)

# Cancelado
idea.("Atendimento", "Mensagens chegam de madrugada", "Responder a qualquer hora", [ [ "Abrir atendimento 24 horas", [ 6, 3, 2 ] ] ]).cancel!("Exige uma equipe que não temos hoje")

Project.create_from_template!(name: "Exemplo · Produto digital", template: "digital_product", admin: people[:ana])

# Metas da empresa: Ana edita (strategist); os outros só leem.
people[:ana].update!(strategist: true)
Current.via = "strategy"
growth = Pillar.create!(name: "Crescimento")
goal = Objective.create!(title: "1.000 clientes pagantes até dez/2027", pillar: growth, owner: people[:ana], due_on: Date.new(2027, 12, 31))
clients = goal.metrics.create!(name: "Clientes pagantes", unit: "clientes", start_value: 320, target_value: 1000, start_on: d.(-84), due_on: goal.due_on)
[ [ -84, 320 ], [ -56, 351 ], [ -28, 384 ], [ 0, 410 ] ].each { |n, v| clients.record!(value: v, on: d.(n), author: people[:ana]) }
meetings = goal.metrics.create!(name: "Presença nas reuniões comerciais", unit: "%", start_value: 70, target_value: 90, parent: clients, due_on: d.(180))
meetings.record!(value: 91, on: d.(-60), author: people[:caio])
CardMetric.create!(card: fin, metric: meetings)
goal.metrics.create!(name: "Pedidos perdidos por mês", start_value: 12, target_value: 2, direction: "down", parent: clients, due_on: d.(120))
puts "Pronto. Entre com ana@exemplo.com / senha-de-teste"

# Dados de exemplo para conhecer o Rumo. Rode com: bin/rails db:seed
# Em inglês ou espanhol: SEED_LOCALE=en bin/rails db:seed (ou es; o padrão é pt-BR).
# Os textos ficam em db/seeds/<idioma>.yml; o login sai no fim (pt-BR: ana@exemplo.com / senha-de-teste).
# Nunca em produção: o db:prepare do primeiro deploy roda os seeds, e estas
# contas têm senha pública. Para uma demonstração, SEED_DEMO=1.
return if Rails.env.production? && ENV["SEED_DEMO"] != "1"

locale = ENV["SEED_LOCALE"].presence || "pt-BR"
abort "SEED_LOCALE deve ser um de: #{User::LOCALES.join(", ")}" unless User::LOCALES.include?(locale)
text = YAML.load_file(Rails.root.join("db/seeds/#{locale}.yml"))
return if User.exists?(email_address: text.dig("people", "ana", "email"))

# Áreas do modelo "Empresa", na ordem de templates.company.areas (o nome vem traduzido).
area_keys = %i[sales marketing finance operations service people admin]

# Tudo no idioma escolhido: nomes das áreas do modelo e o que os modelos traduzem.
I18n.with_locale(locale) do
  today = Date.current
  d = ->(n) { today + n }
  c = text["cards"]

  colors = { ana: "terracota", caio: "azul", bia: "verde", davi: "dourado" }
  people = colors.to_h do |key, color|
    person = text.dig("people", key.to_s)
    [ key, User.create!(name: person["name"], email_address: person["email"], password: text["password"], color:, job: person["job"], locale:) ]
  end
  Current.via = "new_problem"

  project = Project.create_from_template!(name: text.dig("projects", "company"), template: "company", admin: people[:ana])
  { caio: "gestor", bia: "colaborador", davi: "colaborador" }.each { |k, role| project.memberships.create!(user: people[k], role:, accepted_at: Time.current) }
  area = ->(key) { project.areas.find_by!(position: area_keys.index(key)) }

  as = ->(user) { Current.session = user.sessions.create!(user_agent: "seed", ip_address: "127.0.0.1") }
  as.(people[:ana])

  # Card na etapa Ideia, com as ideias e as notas ICE (impacto, confiança, facilidade).
  idea = lambda do |key, area_key, ices|
    card = project.cards.create!(title: c[key]["title"], impact: c[key]["impact"], area: area.(area_key), creator: people[:ana])
    c[key]["ideas"].zip(ices).each { |t, ice| card.solutions.create!(title: t, impact: ice[0], confidence: ice[1], ease: ice[2]) }
    card
  end

  idea.("billing", :finance, [ [ 8, 8, 8 ], [ 6, 5, 3 ] ])
  idea.("quotes", :sales, [ [ 9, 4, 5 ], [ 7, 7, 9 ] ])

  # Planejamento, com os porquês até a causa raiz
  plan = idea.("service", :service, [ [ 7, 9, 9 ] ])
  plan.move_to!(1)
  plan.update!(owner: people[:bia], exec_area: area.(:service), kpi: c["service"]["kpi"])
  c["service"]["whys"].each { plan.add_why!(it) }
  # Usar a ideia cria a subtarefa; dentro dela, subtarefas menores (o antigo "passo").
  sol = plan.solutions.first
  sol.update!(assignee_ids: [ people[:bia].id ])
  sub = sol.use!
  listen, write = c["service"]["subtasks"]
  sub.add_subtask!(title: listen, owner_id: people[:bia].id, starts_on: d.(6), due_date: d.(10))
  sub.add_subtask!(title: write, owner_id: people[:bia].id, starts_on: d.(11), due_date: d.(20))

  # Executando, com um passo atrasado
  run = idea.("orders", :operations, [ [ 9, 9, 7 ], [ 5, 6, 9 ] ])
  run.move_to!(1)
  o = c["orders"]
  run.update!(owner: people[:ana], exec_area: area.(:operations), kpi: o["kpi"], goal: o["goal"], measure_start: d.(13), measure_end: d.(44))
  o["whys"].each { run.add_why!(it) }
  run.whys.last.mark_root!
  main = run.solutions.first
  main.update!(assignee_ids: [ people[:davi].id ], ready_criteria: o["ready_criteria"], fallback_plan: o["fallback_plan"], due_on: d.(3))
  sub = main.use!
  map, form, tell = o["subtasks"]
  sub.add_subtask!(title: map, owner_id: people[:davi].id, starts_on: d.(-7), due_date: d.(-4)).check!(true)
  sub.add_subtask!(title: form, owner_id: people[:davi].id, starts_on: d.(-3), due_date: d.(-1))
  sub.add_subtask!(title: tell, owner_id: people[:ana].id, starts_on: d.(0), due_date: d.(3))
  run.reload.move_to!(2)

  # Em medição
  meas = idea.("contracts", :admin, [ [ 7, 10, 9 ] ])
  meas.move_to!(1)
  meas.update!(owner: people[:caio], exec_area: area.(:admin), kpi: c["contracts"]["kpi"], goal: c["contracts"]["goal"], measure_start: d.(-31), measure_end: d.(-1))
  meas.solutions.first.update!(assignee_ids: [ people[:caio].id ], due_on: d.(-33))
  meas_sub = meas.solutions.first.use!
  meas.reload.move_to!(2)
  meas_sub.check!(true)
  meas.update!(delivery: c["contracts"]["delivery"])
  meas.reload.move_to!(3)

  # Finalizado
  m = c["meetings"]
  fin = idea.("meetings", :sales, [ [ 8, 7, 9 ] ])
  fin.move_to!(1)
  fin.update!(owner: people[:caio], exec_area: area.(:sales), kpi: m["kpi"], goal: m["goal"], measure_start: d.(-90), measure_end: d.(-60))
  fin.solutions.first.update!(assignee_ids: [ people[:caio].id ], due_on: d.(-92))
  fin_sub = fin.solutions.first.use!
  fin.reload.move_to!(2)
  fin_sub.check!(true)
  fin.update!(delivery: m["delivery"])
  fin.reload.move_to!(3)
  fin.update!(result_real: m["result_real"], hit: "hit", learned: m["learned"])
  fin.reload.move_to!(4)

  # Cancelado
  idea.("night", :service, [ [ 6, 3, 2 ] ]).cancel!(c["night"]["cancel_reason"])

  Project.create_from_template!(name: text.dig("projects", "digital_product"), template: "digital_product", admin: people[:ana])

  # Metas da empresa: Ana edita (strategist); os outros só leem.
  people[:ana].update!(strategist: true)
  Current.via = "strategy"
  s = text["strategy"]
  growth = Pillar.create!(name: s["pillar"])
  goal = Objective.create!(title: s["objective"], pillar: growth, owner: people[:ana], due_on: Date.new(2027, 12, 31))
  clients = goal.metrics.create!(name: s.dig("clients", "name"), unit: s.dig("clients", "unit"), start_value: 320, target_value: 1000, start_on: d.(-84), due_on: goal.due_on)
  [ [ -84, 320 ], [ -56, 351 ], [ -28, 384 ], [ 0, 410 ] ].each { |n, v| clients.record!(value: v, on: d.(n), author: people[:ana]) }
  meetings = goal.metrics.create!(name: s["meetings"], unit: "%", start_value: 70, target_value: 90, parent: clients, due_on: d.(180))
  meetings.record!(value: 91, on: d.(-60), author: people[:caio])
  CardMetric.create!(card: fin, metric: meetings)
  goal.metrics.create!(name: s["lost_orders"], start_value: 12, target_value: 2, direction: "down", parent: clients, due_on: d.(120))
  Current.reset
  puts format(text["done"], email: people[:ana].email_address, password: text["password"])
end

require "test_helper"

# Sino: a lista é prop opcional (só quando abre) e o contador vai em toda página.
# O número de consultas não cresce com projetos e cards, e o cache por pessoa
# acompanha avisos novos e leituras.
class NotificationsBellTest < ActionDispatch::IntegrationTest
  setup do
    @project = build_project(admin: users(:one), colaborador: users(:two))
    as users(:one)
    @card = planned_card(@project)
    @card.move_to!(2)
    Current.reset
  end

  test "a página leva só o contador; a lista vem quando o sino pede" do
    mention!
    sign_in_as users(:one)
    get project_path(@project)
    assert_not inertia_props.key?("notifications")
    assert_equal 1, inertia_props["unreadNotifications"]

    list = bell
    assert_equal [ "mencao" ], list.map { it["kind"] }
    assert_equal [ false ], list.map { it["seen"] }
  end

  test "consultas da página não crescem com o número de projetos e cards" do
    sign_in_as users(:one)
    busy_project!
    small = queries { get project_path(@project) }
    3.times { busy_project! }
    big = queries { get project_path(@project) }
    assert_equal small, big
    assert_operator Notifications.new(users(:one), users(:one).projects).all.size, :>=, 12
  end

  test "com cache, o contador acompanha aviso novo, leitura e preferência" do
    with_memory_cache do
      sign_in_as users(:one)
      assert_equal 0, unread
      # Segunda visita sem mudança: a lista sai do cache.
      warm = queries { get project_path(@project) }
      Rails.cache.clear
      cold = queries { get project_path(@project) }
      assert_operator warm, :<, cold

      comment = mention!
      assert_equal 1, unread
      post notification_reads_path, params: { keys: [ "c#{comment.id}" ] }
      assert_equal 0, unread
      assert_equal [ true ], bell.map { it["seen"] }

      # Outra pessoa muda a etapa de um card meu: novidade nova, sem esperar o cache.
      as users(:two)
      @card.update_columns(stage: Card.stages[:measuring]) # sem log: não vira aviso
      @card.reload.move_to!(2)
      Current.reset
      assert_equal 1, unread
      assert_includes bell.map { it["kind"] }, "etapa"

      users(:one).notification_preferences.create!(kind: "etapa", bell: false, mail: false)
      assert_equal 0, unread
    end
  end

  test "ligação vinda de outro projeto trava o card e muda o contador" do
    with_memory_cache do
      sign_in_as users(:one)
      other = build_project(admin: users(:two))
      as users(:two)
      blocker = other.cards.create!(title: "Contrato", area: other.areas.first)
      Current.reset
      before = unread
      as users(:one)
      blocker.link_to!(@card, kind: "blocks", dependency: "ff")
      Current.reset
      assert_equal before + 1, unread
      # A predecessora (em projeto que a pessoa nem vê) termina: a trava some.
      blocker.update_columns(stage: Card.stages[:finished], updated_at: Time.current)
      assert_equal before, unread
    end
  end

  private
    def mention!
      @card.comments.create!(user: users(:two), body: "@Ana Souza dá uma olhada")
    end

    def unread
      get project_path(@project)
      inertia_props["unreadNotifications"]
    end

    def bell
      get project_path(@project), headers: { "X-Inertia" => "true", "X-Inertia-Version" => ViteRuby.digest,
                                             "X-Inertia-Partial-Component" => "projects/show", "X-Inertia-Partial-Data" => "notifications" }
      response.parsed_body["props"]["notifications"]
    end

    # Projeto da pessoa com cards dela em andamento, prazos, subtarefas, histórico e menções.
    def busy_project!
      project = build_project(admin: users(:two), colaborador: users(:one))
      as users(:two)
      3.times do |i|
        card = planned_card(project, owner: users(:one))
        card.move_to!(2)
        card.add_subtask!(title: "Parte #{i}", owner_id: users(:one).id, due_date: Date.current + 1)
        card.comments.create!(user: users(:two), body: "@Ana Souza veja #{i}")
      end
      Current.reset
    end

    # Consultas que vão ao banco (o cache de consultas do teste dura entre requisições).
    def queries
      ActiveRecord::Base.connection.clear_query_cache
      count = 0
      sub = ActiveSupport::Notifications.subscribe("sql.active_record") do |*, payload|
        next if payload[:name].in?(%w[SCHEMA TRANSACTION]) || payload[:cached]
        count += 1
      end
      yield
      count
    ensure
      ActiveSupport::Notifications.unsubscribe(sub)
    end

    def with_memory_cache
      original = Rails.cache
      Rails.cache = ActiveSupport::Cache::MemoryStore.new
      yield
    ensure
      Rails.cache = original
    end
end

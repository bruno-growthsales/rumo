require "test_helper"

class SeedsTest < ActiveSupport::TestCase
  test "não cria as contas de exemplo em produção" do
    with_env("production") { load Rails.root.join("db/seeds.rb") }
    assert_not User.exists?(email_address: "ana@exemplo.com")
  end

  test "em produção, só com SEED_DEMO=1" do
    ENV["SEED_DEMO"] = "1"
    with_env("production") { capture_io { load Rails.root.join("db/seeds.rb") } }
    assert User.exists?(email_address: "ana@exemplo.com")
  ensure
    ENV.delete("SEED_DEMO")
  end

  test "cria as contas de exemplo fora da produção" do
    capture_io { load Rails.root.join("db/seeds.rb") }
    assert User.exists?(email_address: "ana@exemplo.com")
  end

  # Os mesmos dados nos três idiomas: textos do db/seeds/<idioma>.yml, áreas traduzidas,
  # pessoas com o idioma certo e o histórico íntegro (gerado pelas ações normais).
  User::LOCALES.each do |locale|
    test "dados de exemplo em #{locale}" do
      text = YAML.load_file(Rails.root.join("db/seeds/#{locale}.yml"))
      with_seed_locale(locale) { assert_output(/#{Regexp.escape(text.dig("people", "ana", "email"))}/) { load Rails.root.join("db/seeds.rb") } }

      people = User.where(email_address: text["people"].values.pluck("email"))
      assert_equal [ locale ] * 4, people.pluck(:locale)
      projects = people.find_by!(email_address: text.dig("people", "ana", "email")).projects.order(:id)
      assert_equal text["projects"].values, projects.map(&:name)
      company = projects.first
      assert_equal I18n.t("templates.company.areas", locale:), company.areas.order(:position).pluck(:name)
      cards = company.cards
      assert_equal [ 16, 7, 10, 6 ], [ cards.count, cards.where(parent_id: nil).count, Solution.where(card: cards).count, Why.where(card: cards).count ]
      assert_equal text["cards"].values.pluck("title").sort, cards.where(parent_id: nil).pluck(:title).sort
      assert_equal [ 2, 1, 1, 1, 1, 1 ], Card.stages.keys.map { cards.where(parent_id: nil, stage: it).count }
      assert_equal text.dig("cards", "orders", "whys").last, cards.find_by!(title: text.dig("cards", "orders", "title")).root_cause
      objective = Objective.find_by!(title: text.dig("strategy", "objective"))
      assert_equal [ 3, 5 ], [ objective.metrics.count, MetricReading.where(metric: objective.metrics).count ]
      assert projects.all?(&:activity_intact?)
      assert_operator company.activity_logs.count, :>, 30
      assert_equal "pt-BR", I18n.locale.to_s
    end
  end

  test "idioma desconhecido para o seed" do
    with_seed_locale("fr") { assert_raises(SystemExit) { capture_io { load Rails.root.join("db/seeds.rb") } } }
  end

  private
    def with_seed_locale(locale)
      ENV["SEED_LOCALE"] = locale
      yield
    ensure
      ENV.delete("SEED_LOCALE")
      Current.reset
    end

    def with_env(name)
      original = Rails.env
      Rails.env = name
      yield
    ensure
      Rails.env = original
    end
end

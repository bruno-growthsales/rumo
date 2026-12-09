require "test_helper"

class SeedsTest < ActiveSupport::TestCase
  test "não cria as contas de exemplo em produção" do
    with_env("production") { load Rails.root.join("db/seeds.rb") }
    assert_not User.exists?(email_address: "ana@exemplo.com")
  end

  test "em produção, só com SEED_DEMO=1" do
    ENV["SEED_DEMO"] = "1"
    with_env("production") { load Rails.root.join("db/seeds.rb") }
    assert User.exists?(email_address: "ana@exemplo.com")
  ensure
    ENV.delete("SEED_DEMO")
  end

  test "cria as contas de exemplo fora da produção" do
    load Rails.root.join("db/seeds.rb")
    assert User.exists?(email_address: "ana@exemplo.com")
  end

  private
    def with_env(name)
      original = Rails.env
      Rails.env = name
      yield
    ensure
      Rails.env = original
    end
end

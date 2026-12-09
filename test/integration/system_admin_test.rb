require "test_helper"
require "rake"

class SystemAdminTest < ActionDispatch::IntegrationTest
  setup do
    Rails.application.load_tasks unless Rake::Task.task_defined?("rumo:system_admin")
    users(:one).update!(system_admin: true)
  end

  test "rake concede e revoga admin do sistema" do
    out, = capture_io { run_task("rumo:system_admin", " TWO@example.com ") }
    assert_match "two@example.com agora é admin do sistema", out
    assert users(:two).reload.system_admin?

    out, = capture_io { run_task("rumo:system_admin:revoke", "two@example.com") }
    assert_match "não é mais admin", out
    assert_not users(:two).reload.system_admin?
  end

  test "rake com e-mail sem conta falha sem mexer em ninguém" do
    _, err = capture_io { assert_raises(SystemExit) { run_task("rumo:system_admin", "ninguem@example.com") } }
    assert_match "Nenhuma conta", err
    assert_equal [ users(:one) ], User.where(system_admin: true).to_a
  end

  # O Rumo não confirma e-mail: o acesso não pode depender do endereço digitado.
  test "cadastrar ou trocar o e-mail não concede admin do sistema" do
    post registration_path, params: { name: "Intrusa", email_address: "intrusa@example.com", password: "senha-forte-123" }
    intrusa = User.find_by!(email_address: "intrusa@example.com")
    assert_not intrusa.system_admin?

    users(:one).update!(email_address: "antigo-admin@example.com")
    patch profile_path, params: { email_address: "one@example.com", password_challenge: "senha-forte-123" }
    assert_equal "one@example.com", intrusa.reload.email_address
    assert_not intrusa.system_admin?

    delete session_path
    post session_path, params: { email_address: "one@example.com", password: "senha-forte-123" }
    assert_not intrusa.reload.system_admin?
    assert users(:one).reload.system_admin?
  end

  private
    def run_task(name, *args)
      task = Rake::Task[name]
      task.reenable
      task.invoke(*args)
    end
end

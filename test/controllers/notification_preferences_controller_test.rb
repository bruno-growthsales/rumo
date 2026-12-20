require "test_helper"

# Configurações › Notificações: o resumo semanal nasce ligado só no e-mail e pode ser desligado.
class NotificationPreferencesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @project = build_project(admin: users(:one))
    sign_in_as users(:one)
  end

  test "resumo semanal aparece ligado no e-mail e sem sino" do
    get settings_path(@project, tab: "avisos")
    assert_response :success
    assert_includes inertia_props["notificationKinds"], "weekly_digest"
    assert_equal [ "weekly_digest" ], inertia_props["mailOnlyKinds"]
    assert_equal({ "bell" => false, "mail" => true }, inertia_props["preferences"]["weekly_digest"])
  end

  test "desligar o e-mail do resumo semanal" do
    patch notification_preferences_path, params: { kind: "weekly_digest", mail: false }, headers: { "X-Rumo-Via" => "settings" }
    assert_response :redirect
    pref = users(:one).notification_preferences.find_by(kind: "weekly_digest")
    assert_equal [ false, false ], [ pref.bell, pref.mail ]
    assert_not users(:one).reload.preference("weekly_digest").mail
  end

  test "tipo desconhecido não entra" do
    patch notification_preferences_path, params: { kind: "semanal", mail: false }
    assert_response :unprocessable_entity
  end
end

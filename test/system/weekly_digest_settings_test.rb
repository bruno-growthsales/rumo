require "application_system_test_case"

# Configurações › Notificações: resumo semanal só por e-mail, ligado até a pessoa desligar.
class WeeklyDigestSettingsTest < ApplicationSystemTestCase
  setup { @project = build_project(admin: users(:one)) }

  test "desliga o resumo semanal por e-mail" do
    sign_in users(:one)
    visit settings_path(@project, tab: "avisos")
    assert_text "Resumo semanal"
    assert_text "Só por e-mail"
    switch = find("button[role=switch][aria-label='Resumo semanal: por e-mail']")
    assert_equal "true", switch["aria-checked"]
    switch.click
    assert_selector "button[role=switch][aria-label='Resumo semanal: por e-mail'][aria-checked=false]"
    assert_not users(:one).reload.preference("weekly_digest").mail
  end
end

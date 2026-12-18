require "application_system_test_case"

# Aba Equipe: por pessoa, o que está em andamento, parado e a saúde; status postado pelo card.
class TeamTest < ApplicationSystemTestCase
  setup do
    @project = build_project(admin: users(:one), colaborador: users(:two))
    travel_to(5.days.ago) do
      Current.session = users(:one).sessions.create!
      @card = planned_card(@project)
      @card.move_to!(2)
      StatusUpdate.post!(card: @card, user: users(:one), health: "at_risk", note: "Esperando acesso")
      Current.reset
    end
  end

  test "mostra a equipe e atualiza o status pelo card" do
    sign_in users(:one)
    click_on "Painel"
    click_on "Equipe"
    assert_current_path "/projects/#{@project.id}/equipe"
    assert_text "Como está a equipe?"
    within("section", text: "Ana Souza", match: :first) do
      assert_text "1 card aberto"
      assert_text "Fazendo agora · 1"
      assert_text "Parados · 1"
      assert_text "sem atividade há 5 dias"
      assert_text "Em risco"
      click_on "Pedidos se perdem", match: :first
    end

    within("[role=dialog]") do
      click_on "Status"
      within("section[aria-label='Status'] section[aria-label='Status']") do
        assert_text "Esperando acesso"
        click_on "No prazo"
        fill_in "Nota curta (opcional)", with: "Acesso liberado"
        click_on "Postar status"
        assert_text "Acesso liberado"
      end
    end
    assert_equal "on_track", StatusUpdate.latest_by_card([ @card.id ])[@card.id].health
    assert_equal "card", @project.activity_logs.reorder(:seq).last.via
  end
end

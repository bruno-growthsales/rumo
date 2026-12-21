require "application_system_test_case"

# IA do projeto: o admin liga em Configurações › Projeto e a importação usa o mapeamento
# proposto (por um cliente falso), ajustado na prévia antes de confirmar.
class AiImportTest < ApplicationSystemTestCase
  CSV_TEXT = <<~CSV
    Dor do cliente;Sugestão;Nota impacto;Certeza;Time
    Pedidos se perdem;Canal único;9;8;Operações
    Pedidos se perdem;Planilha;5;6;Operações
  CSV

  setup do
    @project = build_project(admin: users(:one))
    Current.reset
    @file = Rails.root.join("tmp", "ai-import-#{SecureRandom.hex(4)}.csv")
    File.write(@file, CSV_TEXT)
  end

  teardown { FileUtils.rm_f(@file) }

  test "sem chave na instância a tela não mostra IA" do
    sign_in users(:one)
    visit settings_path(@project, tab: "projeto")
    assert_text "Importar planilha ICE"
    assert_no_text "Inteligência artificial"
  end

  test "admin liga a IA e importa com o mapeamento proposto e ajustado" do
    # A IA confunde a coluna de certeza com facilidade; a pessoa corrige na prévia.
    enable_ai!({ problem: "Dor do cliente", idea: "Sugestão", impact: "Nota impacto", ease: "Certeza" }.to_json)
    sign_in users(:one)
    visit settings_path(@project, tab: "projeto")
    assert_text "enviados a um provedor externo"
    check "Ligar IA neste projeto"
    fill_in "Limite mensal (US$)", with: "10"
    within(:xpath, "//section[@aria-labelledby='ai-title']") { click_on "Salvar" }
    assert_text "Salvo"
    assert_equal [ true, 1000 ], @project.reload.then { [ it.ai_enabled?, it.ai_monthly_limit_cents ] }

    attach_file "Importar planilha ICE", @file
    click_on "Ver prévia"
    within("[role=dialog]") do
      assert_text "Mapeamento proposto pela IA"
      assert_equal "ease", find_field("Certeza").value
      select "Confiança", from: "Certeza"
      select "Área", from: "Time"
      assert_equal 0, @project.cards.count, "a prévia não importa nada"
      click_on "Importar 2 linhas"
    end
    assert_text "Importado: 1 problemas e 2 ideias"
    card = @project.cards.find_by!(title: "Pedidos se perdem")
    sol = card.solutions.find_by!(title: "Canal único")
    assert_equal [ 9, 8, 0, "Operações" ], [ sol.impact, sol.confidence, sol.ease, card.area.name ]
    assert_equal 1, @project.ai_usages.count

    visit settings_path(@project, tab: "projeto")
    assert_text "1 chamadas"
  end
end

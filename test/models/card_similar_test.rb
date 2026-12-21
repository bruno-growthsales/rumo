require "test_helper"

# Aviso de card repetido: trigramas no título, sem diferenciar maiúscula e acento.
class CardSimilarTest < ActiveSupport::TestCase
  setup do
    @project = build_project(admin: users(:one))
    @area = @project.areas.first
  end

  def card(title, **attrs) = @project.cards.create!(title:, area: @area, **attrs)
  def similar(text, **opts) = Card.similar_to(@project, text, **opts).map(&:title)

  test "acha títulos parecidos e deixa de fora os diferentes" do
    card("Boletos vencem sem nenhum aviso")
    card("Contrato escrito do zero")
    card("Relatório semanal de vendas")

    assert_equal [ "Boletos vencem sem nenhum aviso" ], similar("Boletos vencem sem aviso")
    assert_empty similar("Contratar fornecedor")
    assert_equal [ "Relatório semanal de vendas" ], similar("Relatorio mensal de vendas")
    assert_empty similar("Nota fiscal errada")
  end

  test "ignora maiúsculas e acentos e acha o texto curto dentro de um título maior" do
    card("Clientes reclamam de boletos atrasados no app")
    assert_equal [ "Clientes reclamam de boletos atrasados no app" ], similar("BOLETOS ATRASADOS")
    card("Ação de cobrança não chega")
    assert_includes similar("acao de cobranca nao chega"), "Ação de cobrança não chega"
  end

  test "ordena do mais parecido, limita e traz a nota" do
    card("Boletos vencem sem aviso")
    card("Boletos vencem sem nenhum aviso")
    card("Boletos vencem sem nenhum aviso por e-mail")
    card("Boletos vencem")
    found = Card.similar_to(@project, "Boletos vencem sem aviso", limit: 3).to_a
    assert_equal 3, found.size
    assert_equal "Boletos vencem sem aviso", found.first.title
    assert_in_delta 1.0, found.first.similarity, 0.001
    assert found.each_cons(2).all? { |a, b| a.similarity >= b.similarity }
  end

  test "cancelado, finalizado antigo, o próprio card e outro projeto ficam de fora" do
    own = card("Boletos vencem sem nenhum aviso")
    card("Boletos vencem sem aviso nenhum", stage: :canceled)
    old = card("Boletos vencem sem aviso algum", stage: :finished)
    old.update_columns(updated_at: 1.year.ago)
    recent = card("Boletos vencem sem aviso prévio", stage: :finished)
    other = build_project(admin: users(:one))
    other.cards.create!(title: "Boletos vencem sem nenhum aviso", area: other.areas.first)

    assert_equal [ recent.title ], similar("Boletos vencem sem aviso", except: own.id)
    assert_equal 2, Card.similar_to(@project, "Boletos vencem sem aviso").size
  end

  test "texto curto demais não busca" do
    card("Boletos")
    assert_empty similar("bo")
    assert_empty similar("")
  end
end

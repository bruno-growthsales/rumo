ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"
require_relative "test_helpers/session_test_helper"

# Compila o frontend uma vez antes de dividir os testes em processos. Sem
# isso, cada processo tenta compilar ao mesmo tempo e o Vite recusa (só na
# primeira rodada de uma pasta nova; depois o build está em dia e é pulado).
ViteRuby.commands.build || abort("Falha ao compilar o frontend para os testes")

# Cliente de IA falso: devolve as respostas dadas, em ordem (a última se repete), e guarda as
# chamadas. Uma exceção na lista é levantada, como uma falha do provedor.
class FakeAiClient
  attr_reader :calls

  def initialize(*replies)
    @replies = replies.presence || [ "{}" ]
    @calls = []
  end

  def call(**args)
    @calls << args
    reply = @replies.size > 1 ? @replies.shift : @replies.first
    raise reply if reply.is_a?(Exception)
    Ai::Reply.new(content: reply, model: args[:model], tokens_in: 1_000, tokens_out: 200)
  end

  # Sinônimos do embedding falso: frases sem palavra em comum que querem dizer o mesmo.
  SYNONYMS = { "encomendas" => "pedidos", "perdemos" => "somem", "sumindo" => "somem" }.freeze

  # Embedding falso e determinístico: cada palavra (ou o sinônimo dela) marca uma posição de
  # um vetor de 3072 (como o modelo, que devolve mais que o guardado). Textos com palavras
  # em comum ficam perto. embed_error: o provedor falha.
  attr_accessor :embed_error

  def embed(**args)
    @calls << args
    raise embed_error if embed_error
    vector = Array.new(3072, 0.0)
    args[:text].downcase.scan(/\p{L}+/).each { |word| vector[Zlib.crc32(SYNONYMS.fetch(word, word)) % Ai::EMBEDDING_DIMENSIONS] += 1.0 }
    Ai::Embedded.new(vector:, model: args[:model], tokens_in: args[:text].length / 4)
  end
end

module ActiveSupport
  class TestCase
    parallelize(workers: :number_of_processors)
    fixtures :all

    # Os testes nunca chamam um provedor de IA: desligada por padrão, mesmo que a máquina
    # tenha chave no ambiente. enable_ai! liga com um cliente falso.
    setup do
      Ai.config = Ai::Config.new
      Ai.client = FakeAiClient.new
    end

    def enable_ai!(*replies, provider: "anthropic")
      Ai.config = Ai::Config.new(provider:, api_key: "chave-de-teste", fast: "claude-haiku-5-5", smart: "claude-opus-5-5")
      Ai.client = FakeAiClient.new(*replies)
    end

    # Liga só os embeddings (chave do OpenRouter), com o cliente falso.
    def enable_embeddings!
      Ai.config = Ai::Config.new(embed_key: "chave-de-teste", embed_model: Ai::DEFAULT_EMBED_MODEL)
      Ai.client = FakeAiClient.new
    end

    # Monta um projeto com pessoas de cada tipo de cadastro. Por padrão no modo trava
    # (o dos projetos que já existiam); lock_mode: escolhe outro.
    def build_project(roles = { admin: users(:one) })
      roles = roles.dup
      lock_mode = roles.delete(:lock_mode) || "strict"
      project = Project.create_from_template!(name: "Teste", template: "company", admin: roles.delete(:admin) || users(:one))
      project.update!(lock_mode:)
      roles.each { |role, user| project.memberships.create!(user:, role: role.to_s, accepted_at: Time.current) }
      project
    end

    def as(user)
      Current.session = user.sessions.create!
    end

    # Card pronto para sair do Planejamento.
    def planned_card(project, owner: users(:one))
      area = project.areas.first
      card = project.cards.create!(title: "Pedidos se perdem", impact: "Nenhum perdido", area:)
      sol = card.solutions.create!(title: "Canal único", impact: 9, confidence: 8, ease: 7)
      card.move_to!(1)
      # Usar a ideia cria a subtarefa, que leva responsável e prazo da ideia.
      sol.update!(assignee_ids: [ owner.id ], due_on: Date.current + 5)
      sol.use!
      card.update!(owner:, exec_area: area, kpi: "Pedidos perdidos", goal: "2 ou menos", measure_start: Date.current + 6, measure_end: Date.current + 30)
      card.reload
    end
  end
end

# Props da página Inertia na primeira carga (vêm num <script type="application/json">).
module InertiaPageHelper
  def inertia_page = JSON.parse(response.body[%r{<script[^>]*data-page[^>]*>(.*?)</script>}m, 1])
  def inertia_props = inertia_page["props"]
end

ActiveSupport.on_load(:action_dispatch_integration_test) { include InertiaPageHelper }

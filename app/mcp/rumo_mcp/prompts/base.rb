module RumoMcp
  module Prompts
    # Base dos prompts do MCP (viram comandos no cliente). Só montam o texto: não leem nem gravam
    # nada, então a permissão continua toda nas ferramentas que o modelo chamar depois.
    # Os argumentos chegam como texto; aqui só se confere o formato.
    class Base < MCP::Prompt
      ID = /\A[1-9]\d{0,17}\z/
      DATE = /\A\d{4}-\d{2}-\d{2}\z/

      class << self
        def template(args, server_context: nil)
          args = (args || {}).to_h.transform_keys(&:to_s)
          unknown = args.keys - arguments.map(&:name)
          raise invalid("unknown arguments: #{unknown.join(', ')}") if unknown.any?
          MCP::Prompt::Result.new(description:, messages: [ MCP::Prompt::Message.new(role: "user", content: MCP::Content::Text.new(text(args))) ])
        end

        private
          def value(args, key) = args[key].to_s.strip.presence

          def id(args, key)
            v = value(args, key) or return
            raise invalid("#{key} must be a positive integer id") unless v.match?(ID)
            v.to_i
          end

          def date(args, key)
            v = value(args, key) or return
            raise invalid("#{key} must be a date YYYY-MM-DD") unless v.match?(DATE) && Date.valid_date?(*v.split("-").map(&:to_i))
            v
          end

          def choice(args, key, options)
            v = value(args, key) or return options.first
            raise invalid("#{key} must be one of: #{options.join(', ')}") unless options.include?(v)
            v
          end

          def free_text(args, key, max: 500)
            v = value(args, key) or return
            raise invalid("#{key} is too long (max #{max} characters)") if v.length > max
            v.squish
          end

          # Um lote por sugestão, para aceitar ou desfazer tudo junto.
          def batch_id(kind) = "#{kind}-#{Date.current.iso8601}-#{SecureRandom.hex(3)}"

          def invalid(message)
            MCP::Server::RequestHandlerError.new(message, nil, error_type: :invalid_params, error_code: JsonRpcHandler::ErrorCode::INVALID_PARAMS)
          end
      end
    end
  end
end

module RumoMcp
  class ListObjectives < MCP::Tool
    tool_name "list_objectives"
    description "List the company's goals: pillars with their objectives (owner, due date, status, progress and main metrics), objectives without pillar and batches still proposed by AI. Company goals sit above projects."
    input_schema(properties: {})
    annotations(read_only_hint: true, destructive_hint: false, idempotent_hint: true, open_world_hint: false)

    def self.call(server_context:) = RumoMcp.respond(server_context, :strategy, &:overview)
  end
end

module RumoMcp
  class MoveTask < MCP::Tool
    tool_name "move_task"
    description "Move a task to another stage (0-4 or key). Moving forward goes one stage at a time while requirements allow and reports what is missing when it stops; moving back is direct."
    input_schema(properties: { id: { type: "integer" }, stage: { type: "string", description: "0-4 or idea, planning, executing, measuring, finished" } }, required: %w[id stage])
    annotations(read_only_hint: false, destructive_hint: false, idempotent_hint: true, open_world_hint: false)

    def self.call(id:, stage:, server_context:) = RumoMcp.respond(server_context) { |api| api.move_task(id:, stage:) }
  end
end

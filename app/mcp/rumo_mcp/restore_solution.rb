module RumoMcp
  class RestoreSolution < MCP::Tool
    tool_name "restore_solution"
    description "Undo remove_solution: the idea comes back to its task's list with its scores, fields, position and assignees. Returns the idea."
    input_schema(properties: { id: { type: "integer", description: "The removed idea (solution) id" } }, required: [ "id" ])
    annotations(read_only_hint: false, destructive_hint: false, idempotent_hint: true, open_world_hint: false)

    def self.call(id:, server_context:) = RumoMcp.respond(server_context) { |api| api.restore_solution(id:) }
  end
end

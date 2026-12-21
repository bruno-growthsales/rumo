module RumoMcp
  class RemoveSolution < MCP::Tool
    tool_name "remove_solution"
    description "Remove an idea from its task's list. Nothing is deleted: scores of every method, fields, position and assignees are kept, and restore_solution brings it back as it was. Removed ideas leave get_task, scores and reports. An idea in use (it became a subtask) can't be removed: cancel that subtask first (update_solution in_use: false)."
    input_schema(properties: { id: { type: "integer", description: "The idea (solution) id" } }, required: [ "id" ])
    annotations(read_only_hint: false, destructive_hint: false, idempotent_hint: true, open_world_hint: false)

    def self.call(id:, server_context:) = RumoMcp.respond(server_context) { |api| api.remove_solution(id:) }
  end
end

module RumoMcp
  class SetSubtaskDone < MCP::Tool
    tool_name "set_subtask_done"
    description "Tick or untick a subtask's checkbox. done true finishes it (stage finished, in any flow, without the stage requirements); false sends it back to the stage it had before finishing. Returns the subtask and its parent's progress."
    input_schema(properties: { id: { type: "integer", description: "The subtask (card) id" }, done: { type: "boolean" } }, required: %w[id done])
    annotations(read_only_hint: false, destructive_hint: false, idempotent_hint: true, open_world_hint: false)

    def self.call(id:, done:, server_context:) = RumoMcp.respond(server_context) { |api| api.set_subtask_done(id:, done:) }
  end
end

module RumoMcp
  class SetStepDone < MCP::Tool
    tool_name "set_step_done"
    description "Mark a step of a subtask as done or not done. When all steps are done the subtask is done."
    input_schema(properties: { subtask_id: { type: "integer" }, step_id: { type: "integer" }, done: { type: "boolean" } }, required: %w[subtask_id step_id done])
    annotations(read_only_hint: false, destructive_hint: false, idempotent_hint: true, open_world_hint: false)

    def self.call(subtask_id:, step_id:, done:, server_context:) = RumoMcp.respond(server_context) { |api| api.set_step_done(subtask_id:, step_id:, done:) }
  end
end

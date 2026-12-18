module RumoMcp
  class SetStepDone < MCP::Tool
    tool_name "set_step_done"
    description "Mark a step (of a task, subtask or solution) as done or not done. When all steps of a solution are done, the solution is done. subtask_id is ignored (kept for older clients)."
    input_schema(properties: { step_id: { type: "integer" }, done: { type: "boolean" }, subtask_id: { type: "integer" } }, required: %w[step_id done])
    annotations(read_only_hint: false, destructive_hint: false, idempotent_hint: true, open_world_hint: false)

    def self.call(step_id:, done:, server_context:, subtask_id: nil) = RumoMcp.respond(server_context) { |api| api.set_step_done(step_id:, done:, subtask_id:) }
  end
end

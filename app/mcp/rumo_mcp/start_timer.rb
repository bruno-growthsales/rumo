module RumoMcp
  class StartTimer < MCP::Tool
    tool_name "start_timer"
    description "Start the user's timer on a task (optional precision; stage times already come from the history). A person has one running timer: starting another stops the previous one."
    input_schema(properties: { task_id: { type: "integer" }, note: { type: "string", description: "What is being done (optional)" } }, required: %w[task_id])
    annotations(read_only_hint: false, destructive_hint: false, idempotent_hint: false, open_world_hint: false)

    def self.call(task_id:, server_context:, note: nil) = RumoMcp.respond(server_context, :time) { |api| api.start_timer(task_id:, note:) }
  end
end

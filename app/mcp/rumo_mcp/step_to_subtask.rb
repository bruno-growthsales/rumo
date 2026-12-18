module RumoMcp
  class StepToSubtask < MCP::Tool
    tool_name "step_to_subtask"
    description "Turn a step into a subtask (a child task of the step's task) when it needs its own steps, owner or stage. The title, first assignee (as owner) and dates move to the subtask and the step leaves the checklist. Returns the new subtask."
    input_schema(properties: { id: { type: "integer", description: "Step id" } }, required: [ "id" ])
    annotations(read_only_hint: false, destructive_hint: false, idempotent_hint: false, open_world_hint: false)

    def self.call(id:, server_context:) = RumoMcp.respond(server_context) { |api| api.step_to_subtask(id:) }
  end
end

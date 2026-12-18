module RumoMcp
  class UseIdea < MCP::Tool
    tool_name "use_idea"
    description "Choose an idea: it becomes a subtask of its task (same title, first assignee as owner, its dates), keeps the idea's ICE score (from_idea_id) and leaves the list of ideas. In the problems flow, planning asks for at least one subtask from an idea, each with owner and due date, and executing asks for all of them finished. Canceling that subtask puts the idea back in the list. Returns the new subtask."
    input_schema(properties: { id: { type: "integer", description: "The idea (solution) id" } }, required: [ "id" ])
    annotations(read_only_hint: false, destructive_hint: false, idempotent_hint: true, open_world_hint: false)

    def self.call(id:, server_context:) = RumoMcp.respond(server_context) { |api| api.use_idea(id:) }
  end
end

module RumoMcp
  class UpdateSolution < MCP::Tool
    tool_name "update_solution"
    description "Change an idea: title, assignees, dates, scores (impact, confidence, ease, reach, effort, urgency, risk_reduction, moscow: the ones the project's method uses), evidence. in_use true is the same as use_idea (the idea becomes a subtask); in_use false cancels that subtask and the idea goes back to the list. done marks the idea's subtask (prefer set_subtask_done). Send only what changes."
    input_schema(
      properties: {
        id: { type: "integer" },
        done: { type: "boolean" }, in_use: { type: "boolean" },
        title: { type: "string" },
        assignee_ids: { type: "array", items: { type: "integer" } },
        starts_on: { type: "string" }, due_on: { type: "string" },
        impact: { type: "integer", minimum: 0, maximum: 10 }, confidence: { type: "integer", minimum: 0, maximum: 10 }, ease: { type: "integer", minimum: 0, maximum: 10 },
        reach: { type: "integer", minimum: 0, description: "RICE: people reached per period" },
        effort: { type: "number", exclusiveMinimum: 0, description: "RICE: person-weeks; WSJF: job size" },
        urgency: { type: "integer", minimum: 0, maximum: 10, description: "WSJF: time criticality, 1-10" },
        risk_reduction: { type: "integer", minimum: 0, maximum: 10, description: "WSJF: risk reduction or opportunity enablement, 1-10" },
        moscow: { type: "string", enum: %w[must should could wont], description: "MoSCoW category" },
        evidence: { type: "string" }
      },
      required: [ "id" ]
    )
    annotations(read_only_hint: false, destructive_hint: false, idempotent_hint: true, open_world_hint: false)

    def self.call(id:, server_context:, **args) = RumoMcp.respond(server_context) { |api| api.update_solution(id:, **args) }
  end
end

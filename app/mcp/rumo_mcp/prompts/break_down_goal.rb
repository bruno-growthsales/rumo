module RumoMcp
  module Prompts
    class BreakDownGoal < Base
      prompt_name "break_down_goal"
      title "Break down a goal"
      description "Turn a company goal into a tree of KPI, levers and initiatives, created as a proposal (one batch) people accept or undo in the app."
      arguments [
        MCP::Prompt::Argument.new(name: "objective_id", description: "Existing objective id (see list_objectives)"),
        MCP::Prompt::Argument.new(name: "goal", description: "Or the goal in words, e.g. 1,000 paying customers by Dec 2027"),
        MCP::Prompt::Argument.new(name: "project_id", description: "Project for new initiatives (optional)")
      ]

      class << self
        private
          def text(args)
            objective_id, goal, project_id = id(args, "objective_id"), free_text(args, "goal"), id(args, "project_id")
            raise invalid("send objective_id or goal") unless objective_id || goal
            batch = batch_id("goal")
            target = objective_id ? "objective ##{objective_id} (read it with get_objective id #{objective_id})" :
              "\"#{goal}\". First check list_objectives: if an objective already matches, use it; otherwise create it with create_objective"
            <<~TEXT
              Break down a company goal in Rumo into a tree of KPI, levers and initiatives, as a proposal people review.

              Goal: #{target}.
              Batch: send proposed: true and batch_id "#{batch}" on every create_objective, create_metric and link_initiative call of this suggestion, so it can be accepted or undone as a whole. Never call accept_proposed yourself.

              1. Understand: get_objective (metrics, current value, target, due date, required vs current pace, levers without initiatives) and list_projects (projects, areas, members).
              2. KPI: if no metric measures the objective, create_metric with objective_id, start_value, target_value, unit, due_on and direction.
              3. Levers: 2 to 5 child metrics that drive the KPI (create_metric with parent_id), each with a realistic target and unit the team can influence. Show the math that ties each lever to the KPI.
              4. Initiatives: reuse existing tasks that fit (list_tasks) and link them with link_initiative. Tasks cannot be proposed, so list the new ones you would create and ask before calling create_many (#{project_id ? "project_id #{project_id}" : "in the project the person chooses"}); they start in the idea stage. Then link each one to its lever with link_initiative (proposed: true, same batch_id).

              Finish with the tree (objective > KPI > levers > initiatives) with the ids, the batch_id "#{batch}" and the choice: accept it in the app (Goals) or ask you to run accept_proposed with that batch_id; to discard, undo_batch with that batch_id removes everything still proposed (tasks created stay: offer cancel_task for them).
              Reply in the language the person uses.
            TEXT
          end
      end
    end
  end
end

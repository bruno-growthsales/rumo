module RumoMcp
  module Prompts
    class WhatsMissing < Base
      prompt_name "whats_missing"
      title "What's missing for a goal"
      description "What is left for an objective: the gap in numbers, levers without initiatives and initiatives that are stalled, blocked or late."
      arguments [ MCP::Prompt::Argument.new(name: "objective_id", description: "Objective id (see list_objectives)", required: true) ]

      class << self
        private
          def text(args)
            objective_id = id(args, "objective_id") or raise invalid("objective_id is required")
            <<~TEXT
              What is missing for objective ##{objective_id} in Rumo to be reached? Read only.

              1. get_objective id #{objective_id}: per metric, remaining, required vs current pace, projected arrival vs due date, latest readings; levers and their initiatives; levers without initiatives.
              2. For the linked initiatives, get_task when needed: stage, owner, due date, blocked_by, last activity.
              3. Answer: the gap in numbers (how much is left and by when; at the current pace it arrives on which date, or never), levers without initiatives, initiatives stalled, blocked, late or without owner, metrics without a recent reading, and what would close the gap (which lever needs more pace, which initiatives are missing).

              If you suggest new levers or links, offer to create them with proposed: true and batch_id "#{batch_id('missing')}" (the break_down_goal prompt walks through it) and only do it if the person agrees.
              Reply in the language the person uses.
            TEXT
          end
      end
    end
  end
end

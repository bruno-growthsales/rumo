# Uma solução ou um passo pode ter um ou mais responsáveis.
module Assignable
  extend ActiveSupport::Concern

  included do
    has_many :assignments, as: :assignable, dependent: :delete_all
    has_many :assignees, through: :assignments, source: :user
  end

  def assignee_names = assignees.map(&:name).sort.join(", ")

  def assigned_to?(user) = assignees.include?(user)
end

class Step < ApplicationRecord
  include Assignable

  belongs_to :solution, touch: true

  normalizes :title, with: ->(v) { v.strip }
  validates :title, presence: true
end

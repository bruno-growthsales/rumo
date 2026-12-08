class Assignment < ApplicationRecord
  belongs_to :assignable, polymorphic: true, touch: true
  belongs_to :user
end

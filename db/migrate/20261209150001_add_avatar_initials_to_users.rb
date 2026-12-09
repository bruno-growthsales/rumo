class AddAvatarInitialsToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :avatar_initials, :string
  end
end

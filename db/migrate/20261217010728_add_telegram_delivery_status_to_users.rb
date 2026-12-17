# When the user's last Telegram message went through, and the last one that didn't.
class AddTelegramDeliveryStatusToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :telegram_last_sent_at, :datetime
    add_column :users, :telegram_last_error, :string
    add_column :users, :telegram_last_error_at, :datetime
  end
end

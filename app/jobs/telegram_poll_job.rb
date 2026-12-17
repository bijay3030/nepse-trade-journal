# Every minute: reads the bot's new messages to link ("/start <code>") or unlink ("/stop")
# chats. Each result is recorded (AppSetting "telegram_poll") as the check that the bot
# can reach Telegram, for Settings → System health.
class TelegramPollJob < ApplicationJob
  queue_as :default

  STATUS_KEY = "telegram_poll".freeze

  def perform
    return unless Telegram::Client.configured?

    Telegram::Linker.poll
    AppSetting.merge_json(STATUS_KEY, ok_at: Time.current)
  rescue Telegram::Error => e
    Rails.logger.warn("TelegramPollJob: #{e.message}")
    AppSetting.merge_json(STATUS_KEY, error: e.message.to_s[0, 250], error_at: Time.current)
    nil
  end
end

# Fills in sessions the scheduled jobs missed (Maintenance::CatchUp). Runs shortly
# after the server starts and every hour; does nothing when the data is current.
#
# When prices or snapshots are still missing afterwards (a source was down), it tries
# again after FOLLOW_UP_MINUTES instead of waiting for the next hour, at most
# MAX_FOLLOW_UPS_PER_DAY times a day so a gap that can't be filled doesn't keep it busy.
# Each run is recorded for Settings → System health (AppSetting "catch_up").
class CatchUpJob < ApplicationJob
  queue_as :heavy
  limits_concurrency to: 1, key: "catch_up", duration: 3.hours

  FOLLOW_UP_MINUTES = [ 10, 20, 30 ].freeze
  MAX_FOLLOW_UPS_PER_DAY = 6
  STATUS_KEY = "catch_up".freeze

  def perform(attempt = 0)
    AppSetting.merge_json(STATUS_KEY, started_at: Time.current, running: true)
    result = Maintenance::CatchUp.call
    catch_up = Maintenance::CatchUp.new(sync_indices: false)
    if catch_up.close_missed?
      SyncMarketPricesJob.perform_later(true)
      result[:close_sync] = true
    end

    remaining = catch_up.remaining
    follow_up = schedule_follow_up(attempt) if remaining.values.any?(&:any?)
    record(result, remaining, follow_up)
    Rails.logger.info("CatchUpJob: #{result.except(:indices).inspect} remaining=#{remaining.inspect}")
    result
  rescue StandardError => e
    AppSetting.merge_json(STATUS_KEY, running: false, finished_at: Time.current, error: "#{e.class}: #{e.message}"[0, 300])
    raise
  end

  private

  def schedule_follow_up(attempt)
    wait = FOLLOW_UP_MINUTES[attempt]
    return unless wait

    today = Nepse::MarketHours.today.iso8601
    status = AppSetting.get_json(STATUS_KEY)
    used = status[:follow_ups_on] == today ? status[:follow_ups].to_i : 0
    return if used >= MAX_FOLLOW_UPS_PER_DAY

    AppSetting.merge_json(STATUS_KEY, follow_ups_on: today, follow_ups: used + 1)
    at = wait.minutes.from_now
    self.class.set(wait_until: at).perform_later(attempt + 1)
    at
  end

  def record(result, remaining, follow_up)
    filled = result.slice(:price_sessions, :flow_sessions, :snapshot_sessions).transform_values { Array(_1).map(&:to_s) }
    AppSetting.merge_json(STATUS_KEY, running: false, finished_at: Time.current, error: nil, filled: filled,
                                      close_sync: result[:close_sync] || false,
                                      remaining: remaining.transform_values { _1.map(&:to_s) }, next_follow_up_at: follow_up)
  end
end

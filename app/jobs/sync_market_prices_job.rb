class SyncMarketPricesJob < ApplicationJob
  queue_as :default

  # The closing run failed because the price sources were down (not a holiday): try
  # again sooner than tomorrow. After the last attempt the job fails, which shows in
  # Settings → System health.
  class SourceUnavailable < StandardError; end

  CLOSE_RETRY_MINUTES = [ 5, 10, 20, 30 ].freeze
  # Today's date once the closing run has started (Maintenance::CatchUp runs it when
  # the server was off at 4 PM), and once it has stored the close.
  CLOSE_STARTED_KEY = "market_close_started_on".freeze
  CLOSE_DONE_KEY = "market_close_synced_on".freeze

  retry_on SourceUnavailable, attempts: CLOSE_RETRY_MINUTES.size + 1,
                              wait: ->(executions) { CLOSE_RETRY_MINUTES.fetch(executions - 1, CLOSE_RETRY_MINUTES.last).minutes }

  # Runs every few minutes. Outside market hours it does nothing unless forced,
  # which the end-of-day schedule does to record closing prices.
  def perform(force = false)
    unless force || Nepse::MarketHours.sync_window?
      return { success: true, skipped: :market_closed }
    end

    AppSetting.set(CLOSE_STARTED_KEY, Nepse::MarketHours.today.iso8601) if force
    result = Nepse::LivePriceSync.call
    Rails.logger.info("SyncMarketPricesJob finished: #{result.except(:created_symbols, :rejected_symbols).inspect}")
    return result unless force

    # Every source showing an earlier session (e.g. a holiday) isn't a failure: there is
    # nothing new to store, so the per-symbol fallback doesn't run either. Every source
    # unreachable is: retry.
    if result[:stale]
      raise SourceUnavailable, "No price source reachable: #{result[:reasons].values.join('; ')}" if sources_down?(result)

      return result
    end

    unless result[:success]
      Rails.logger.warn("SyncMarketPricesJob: market sync failed, falling back to per-symbol prices")
      result = Nepse::DailyPriceImporterService.call
      Nepse::LivePriceSync.publish if result[:success]
    end
    raise SourceUnavailable, "Closing prices not stored: #{result[:error] || 'sync failed'}" unless result[:success]

    # The forced run is the end-of-day one: judge each setup on the close.
    result = result.merge(close: Watchlist::CloseEvaluator.call, positions: Positions::Monitor.call(close: true))
    PaperTrading::Engine.on_close
    AppSetting.set(CLOSE_DONE_KEY, Nepse::MarketHours.today.iso8601)
    result
  end

  private

  def sources_down?(result)
    reasons = Array(result[:reasons]&.values)
    reasons.any? && reasons.all? { _1.to_s.start_with?("unavailable") }
  end
end

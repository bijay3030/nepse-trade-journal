module Maintenance
  # Is the app keeping itself up to date, and does Telegram work? For Settings → System
  # health and the app-wide banner (GET /system_health).
  #
  # Checks the background worker, how current the market data and analysis are, the
  # last catch-up (CatchUpJob), recent job failures, and Telegram: whether the bot reached
  # Telegram on its last check (TelegramPollJob, every minute) and whether this user's last
  # message went through (Telegram::Notifier). Each problem is a warning or an error;
  # the worst one sets the status.
  class Health
    WORKER_STALE = 5.minutes
    POLL_STALE = 10.minutes
    CATCH_UP_STALE = 3.hours
    FAILURE_WINDOW = 24.hours
    # The jobs that keep the data current, with the names Settings shows.
    JOBS = {
      "SyncMarketPricesJob" => "Price sync",
      "SyncReferenceDataJob" => "Reference data (4:30 PM)",
      "BuildSetupSnapshotsJob" => "Nightly analysis (4:45 PM)",
      "CatchUpJob" => "Catch-up",
      "MarketEventsJob" => "Market events",
      "TelegramPollJob" => "Telegram check"
    }.freeze
    LEVELS = %w[ok warning error].freeze

    def self.call(**options) = new(**options).call

    def initialize(user: nil, now: Time.current, queue: QueueInfo.new)
      @user = user
      @now = now
      @queue = queue
      @problems = []
    end

    def call
      worker = worker_section
      data = data_section
      catch_up = catch_up_section(data)
      jobs = jobs_section
      telegram = telegram_section(worker)
      status = @problems.map { _1[:level] }.max_by { LEVELS.index(_1) } || "ok"
      { status: status, checked_at: @now, problems: @problems, worker: worker, data: data, catch_up: catch_up, jobs: jobs, telegram: telegram }
    end

    private

    def problem(level, area, message) = @problems << { level: level, area: area, message: message }

    def worker_section
      heartbeat = @queue.worker_heartbeat
      alive = heartbeat.nil? ? nil : heartbeat > @now - WORKER_STALE
      if alive == false
        problem("error", "worker", "The background worker stopped at #{clock(heartbeat)}: nothing syncs and no alerts go out. Restart the server (bin/dev).")
      end
      { alive: alive, last_heartbeat_at: heartbeat }
    end

    def data_section
      catch_up = CatchUp.new(now: @now, sync_indices: false)
      freshness = CatchUp.freshness(now: @now)
      remaining = catch_up.remaining
      index_behind = catch_up.index_behind?
      {
        latest_price_session: StockDailyPrice.maximum(:traded_on),
        latest_index_session: MarketIndexHistory.joins(:market_index).where(market_indices: { symbol: "NEPSE" }).maximum(:traded_on),
        snapshot_on: freshness[:snapshot_on],
        behind_sessions: freshness[:behind_sessions],
        missing_price_sessions: remaining[:price_sessions],
        index_behind: index_behind,
        live_feed: Nepse::LiveFeed.status(now: @now)[:state]
      }
    end

    def catch_up_section(data)
      status = AppSetting.get_json(CatchUpJob::STATUS_KEY)
      started = time(status[:started_at])
      running = status[:running] == true && started.present? && started > @now - CATCH_UP_STALE
      behind = data[:behind_sessions].to_i
      gaps = data[:missing_price_sessions].size
      if data[:index_behind] || behind.positive? || gaps.positive?
        what = [ ("market data stops at #{data[:latest_index_session] || 'no session'}" if data[:index_behind]),
                 ("prices missing for #{gaps} session#{'s' if gaps != 1}" if gaps.positive?),
                 ("analysis #{behind} session#{'s' if behind != 1} behind" if behind.positive?) ].compact.join(", ")
        next_try = running ? "catch-up is running now" : "catch-up tries again #{next_catch_up(status)}"
        problem("warning", "data", "#{what.upcase_first}; #{next_try}.")
      end
      problem("warning", "catch_up", "The last catch-up failed: #{status[:error]}") if status[:error].present? && !running
      {
        running: running, started_at: started, finished_at: time(status[:finished_at]), error: status[:error],
        filled: status[:filled] || {}, remaining: status[:remaining] || {}, close_sync: status[:close_sync] || false,
        next_follow_up_at: time(status[:next_follow_up_at])
      }
    end

    def jobs_section
      JOBS.map do |name, label|
        info = @queue.job(name, since: @now - FAILURE_WINDOW)
        next { name: name, label: label, last_success_at: nil, failures: nil, last_error: nil, last_error_at: nil } unless info

        if info[:failures].positive? && (info[:last_success_at].nil? || info[:last_error_at] > info[:last_success_at])
          problem("warning", "jobs", "#{label} failed #{info[:failures]} time#{'s' if info[:failures] != 1} in the last day, last at #{clock(info[:last_error_at])}: #{info[:last_error]}")
        end
        { name: name, label: label, **info }
      end
    end

    def telegram_section(worker)
      configured = Telegram::Client.configured?
      poll = AppSetting.get_json(TelegramPollJob::STATUS_KEY)
      ok_at = time(poll[:ok_at])
      error_at = time(poll[:error_at])
      linked = @user&.telegram_chat_id.present?
      section = { configured: configured, linked: linked, poll_ok_at: ok_at, poll_error: poll[:error], poll_error_at: error_at,
                  last_sent_at: @user&.telegram_last_sent_at, last_error: @user&.telegram_last_error, last_error_at: @user&.telegram_last_error_at }
      unless configured
        # A token that isn't a bot token's shape is ignored (Telegram::Client.env_token): say so.
        malformed = ENV["TELEGRAM_BOT_TOKEN"].to_s.strip.present?
        problem("error", "telegram", "TELEGRAM_BOT_TOKEN is set but isn't a bot token (expected <bot id>:<secret> from @BotFather), so Telegram is off. Fix it and restart the server.") if malformed
        return section.merge(reachable: nil, token_malformed: malformed)
      end

      failing = error_at.present? && (ok_at.nil? || error_at > ok_at)
      reachable = failing ? false : (ok_at.present? && ok_at > @now - POLL_STALE ? true : nil)
      if failing
        problem("error", "telegram", "Telegram can't be reached since #{clock(error_at)}: #{poll[:error]}. Alerts aren't going out.")
      elsif ok_at && ok_at <= @now - POLL_STALE && worker[:alive] != false
        problem("warning", "telegram", "The bot last reached Telegram at #{clock(ok_at)}.")
      end

      last_error_at = section[:last_error_at]
      if linked && last_error_at && (section[:last_sent_at].nil? || last_error_at > section[:last_sent_at])
        problem("error", "telegram", "Your last Telegram message failed at #{clock(last_error_at)}: #{section[:last_error]}")
      end
      section.merge(reachable: reachable, token_malformed: false)
    end

    def next_catch_up(status)
      follow_up = time(status[:next_follow_up_at])
      # CatchUpJob runs at 20 past each hour UTC (config/recurring.yml).
      at = follow_up && follow_up > @now ? follow_up : @now.utc.beginning_of_hour + 20.minutes
      at += 1.hour if at <= @now
      "at #{clock(at)}"
    end

    def time(value) = value.present? ? Time.zone.parse(value.to_s) : nil
    def clock(at)
      local = at.in_time_zone(Nepse::MarketHours::TIME_ZONE)
      local.strftime(local.to_date == Nepse::MarketHours.today(@now) ? "%-I:%M %p" : "%b %-d, %-I:%M %p")
    end

    # Solid Queue's tables: the worker's heartbeat and each job's last finish and failures.
    # nil when they can't be read (tests, or a queue database that isn't there).
    class QueueInfo
      TOKEN = /bot\d+:[\w-]+/

      def worker_heartbeat
        SolidQueue::Process.where(kind: "Worker").maximum(:last_heartbeat_at)
      rescue ActiveRecord::ActiveRecordError, NameError
        nil
      end

      def job(class_name, since:)
        jobs = SolidQueue::Job.where(class_name: class_name)
        failed = SolidQueue::FailedExecution.joins(:job).where(solid_queue_jobs: { class_name: class_name }).where(created_at: since..)
        last = failed.order(created_at: :desc).first
        { last_success_at: jobs.where.not(finished_at: nil).maximum(:finished_at), failures: failed.count,
          last_error: last && message(last.error), last_error_at: last&.created_at }
      rescue ActiveRecord::ActiveRecordError, NameError
        nil
      end

      private

      def message(error)
        error = JSON.parse(error) if error.is_a?(String) && error.start_with?("{")
        text = error.is_a?(Hash) ? "#{error['exception_class']}: #{error['message']}" : error.to_s
        text.gsub(TOKEN, "bot<token>").lines.first.to_s.strip[0, 200]
      rescue JSON::ParserError
        error.to_s[0, 200]
      end
    end
  end
end

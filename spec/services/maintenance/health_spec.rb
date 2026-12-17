require "rails_helper"

RSpec.describe Maintenance::Health do
  let(:zone) { ActiveSupport::TimeZone["Asia/Kathmandu"] }
  let(:now) { zone.parse("2026-12-17 10:00") } # Thursday morning
  let(:nepse) { MarketIndex.create!(symbol: "NEPSE", name: "NEPSE Index") }
  let(:stock) { create(:stock) }
  let(:user) { create(:user, telegram_chat_id: "42") }
  let(:queue) { instance_double(described_class::QueueInfo, worker_heartbeat: now - 30.seconds, job: nil) }

  def check = described_class.call(user: user, now: now, queue: queue)

  before do
    allow(Telegram::Client).to receive(:configured?).and_return(true)
    (14..16).each do |day|
      date = Date.new(2026, 12, day)
      nepse.histories.create!(traded_on: date, index_value: 2600, turnover: 4e9)
      create(:stock_daily_price, stock: stock, traded_on: date)
      StockSetupSnapshot.create!(stock: stock, traded_on: date, close_price: 1, zone_state: "no_setup")
    end
    AppSetting.merge_json(TelegramPollJob::STATUS_KEY, ok_at: now - 1.minute)
    user.update!(telegram_last_sent_at: now - 1.hour)
  end

  it "is ok when the data is current, the worker runs and Telegram works" do
    result = check

    expect(result).to include(status: "ok", problems: [])
    expect(result[:worker]).to eq(alive: true, last_heartbeat_at: now - 30.seconds)
    expect(result[:data]).to include(latest_price_session: Date.new(2026, 12, 16), snapshot_on: Date.new(2026, 12, 16), behind_sessions: 0, index_behind: false)
    expect(result[:telegram]).to include(configured: true, linked: true, reachable: true, last_sent_at: now - 1.hour)
  end

  it "warns when the data fell behind, and says when the catch-up tries again" do
    StockSetupSnapshot.where(traded_on: Date.new(2026, 12, 16)).delete_all
    AppSetting.merge_json(CatchUpJob::STATUS_KEY, next_follow_up_at: now + 10.minutes)

    result = check

    expect(result[:status]).to eq("warning")
    expect(result[:problems]).to contain_exactly(include(area: "data", message: "Analysis 1 session behind; catch-up tries again at 10:10 AM."))
  end

  it "says the catch-up is running" do
    StockSetupSnapshot.where(traded_on: Date.new(2026, 12, 16)).delete_all
    AppSetting.merge_json(CatchUpJob::STATUS_KEY, running: true, started_at: now - 5.minutes)

    expect(check[:problems].first[:message]).to end_with("catch-up is running now.")
    expect(check[:catch_up]).to include(running: true)
  end

  it "is an error when the worker stopped" do
    allow(queue).to receive(:worker_heartbeat).and_return(now - 2.hours)

    expect(check).to include(status: "error")
    expect(check[:problems]).to include(include(area: "worker", message: /stopped at 8:00 AM/))
  end

  it "is an error when Telegram can't be reached or the user's last message failed" do
    AppSetting.merge_json(TelegramPollJob::STATUS_KEY, error: "Telegram getUpdates failed: Errno::ECONNRESET", error_at: now - 30.seconds)
    user.update!(telegram_last_error: "Forbidden: bot was blocked", telegram_last_error_at: now - 10.minutes)

    result = check

    expect(result[:status]).to eq("error")
    expect(result[:telegram]).to include(reachable: false)
    expect(result[:problems].map { _1[:message] }).to contain_exactly(
      "Telegram can't be reached since 9:59 AM: Telegram getUpdates failed: Errno::ECONNRESET. Alerts aren't going out.",
      "Your last Telegram message failed at 9:50 AM: Forbidden: bot was blocked"
    )
  end

  it "doesn't flag a message that failed before a later one went through" do
    user.update!(telegram_last_error: "timeout", telegram_last_error_at: now - 2.hours)

    expect(check[:status]).to eq("ok")
  end

  it "warns about jobs that failed in the last day and haven't succeeded since" do
    allow(queue).to receive(:job).and_return(nil)
    allow(queue).to receive(:job).with("SyncReferenceDataJob", since: now - 24.hours)
                                 .and_return(last_success_at: now - 2.days, failures: 2, last_error: "ActiveRecord::RecordNotUnique: duplicate key", last_error_at: now - 3.hours)

    result = check

    expect(result[:problems]).to contain_exactly(include(area: "jobs", message: "Reference data (4:30 PM) failed 2 times in the last day, last at 7:00 AM: ActiveRecord::RecordNotUnique: duplicate key"))
    expect(result[:jobs].find { _1[:name] == "SyncReferenceDataJob" }).to include(failures: 2)
  end

  it "leaves Telegram out when it isn't set up" do
    allow(Telegram::Client).to receive(:configured?).and_return(false)
    allow(ENV).to receive(:[]).and_call_original
    allow(ENV).to receive(:[]).with("TELEGRAM_BOT_TOKEN").and_return(nil)
    AppSetting.merge_json(TelegramPollJob::STATUS_KEY, error: "old", error_at: now - 1.day)

    expect(check).to include(status: "ok")
    expect(check[:telegram]).to include(configured: false, reachable: nil)
  end

  it "is an error when the token is set but isn't a bot token" do
    allow(Telegram::Client).to receive(:configured?).and_return(false)
    allow(ENV).to receive(:[]).and_call_original
    allow(ENV).to receive(:[]).with("TELEGRAM_BOT_TOKEN").and_return("not-a-token")

    expect(check).to include(status: "error")
    expect(check[:telegram]).to include(token_malformed: true)
    expect(check[:problems].first[:message]).to start_with("TELEGRAM_BOT_TOKEN is set but isn't a bot token")
  end
end

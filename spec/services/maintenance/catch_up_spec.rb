require "rails_helper"

RSpec.describe Maintenance::CatchUp do
  let(:zone) { ActiveSupport::TimeZone["Asia/Kathmandu"] }
  let(:nepse) { MarketIndex.create!(symbol: "NEPSE", name: "NEPSE Index") }
  let(:stocks) { Array.new(10) { create(:stock) } }
  # Mon 5 - Fri 9 Oct 2026.
  let(:sessions) { (5..9).map { Date.new(2026, 10, _1) } }

  def stock_rows(day, count) = stocks.first(count).each { create(:stock_daily_price, stock: _1, traded_on: day) }

  before do
    sessions.each { nepse.histories.create!(traded_on: _1, index_value: 2600, turnover: 4e9) }
    allow(Nepse::Reference::IndexHistorySync).to receive(:call).and_return({ indices: {} })
    allow(Nepse::HistoryBackfillService).to receive(:call).and_return({})
    allow(Indicators::BatchCalculatorService).to receive(:call).and_return({})
    allow(Flows::Backfill).to receive(:call).and_return({})
    allow(Setups::SnapshotBuilder).to receive(:call).and_return({ success: true })
  end

  def run(at) = described_class.call(now: zone.parse(at))

  it "backfills sessions stored with far fewer stocks than usual, then the missing snapshots" do
    sessions.each { |day| stock_rows(day, [ 7, 8 ].include?(day.day) ? 3 : 10) }
    sessions.each { |day| StockBrokerFlow.create!(stock: stocks.first, traded_on: day, broker_no: 1) }
    StockSetupSnapshot.create!(stock: stocks.first, traded_on: Date.new(2026, 10, 6), close_price: 1, zone_state: "no_setup")

    result = run("2026-10-12 10:00") # Monday morning: Friday is the last complete session

    expect(result[:price_sessions]).to eq([ Date.new(2026, 10, 7), Date.new(2026, 10, 8) ])
    expect(Nepse::HistoryBackfillService).to have_received(:call).with(days: 7)
    # 6 Oct has a snapshot; 5 Oct is a gap before it, 7-9 Oct come after it.
    expect(result[:snapshot_sessions]).to eq([ Date.new(2026, 10, 5), Date.new(2026, 10, 7), Date.new(2026, 10, 8), Date.new(2026, 10, 9) ])
    expect(Setups::SnapshotBuilder).to have_received(:call).with(as_of: Date.new(2026, 10, 9))
    expect(result[:flow_sessions]).to be_empty
    expect(Nepse::Reference::IndexHistorySync).not_to have_received(:call) # Friday is stored
  end

  it "does nothing when every session is stored, and waits for today's nightly build" do
    nepse.histories.create!(traded_on: Date.new(2026, 10, 12), index_value: 2600, turnover: 4e9)
    (sessions + [ Date.new(2026, 10, 12) ]).each do |day|
      stock_rows(day, 10)
      StockBrokerFlow.create!(stock: stocks.first, traded_on: day, broker_no: 1)
    end
    sessions.each { StockSetupSnapshot.create!(stock: stocks.first, traded_on: _1, close_price: 1, zone_state: "no_setup") }

    expect(run("2026-10-12 16:30")).to include(price_sessions: [], flow_sessions: [], snapshot_sessions: [])
    expect(run("2026-10-12 17:30")[:snapshot_sessions]).to eq([ Date.new(2026, 10, 12) ])
  end

  it "re-syncs today's index when it was stored during the session, and sends the missed evening messages" do
    today = Date.new(2026, 10, 12)
    (sessions + [ today ]).each do |day|
      stock_rows(day, 10)
      StockBrokerFlow.create!(stock: stocks.first, traded_on: day, broker_no: 1)
    end
    sessions.each { StockSetupSnapshot.create!(stock: stocks.first, traded_on: _1, close_price: 1, zone_state: "no_setup") }
    nepse.histories.create!(traded_on: today, index_value: 2641.29, turnover: 4e8, updated_at: zone.parse("2026-10-12 11:26"))
    allow(TelegramBoardJob).to receive(:perform_later)
    allow(TelegramMarketSummaryJob).to receive(:perform_later)

    run("2026-10-12 18:05")

    expect(Nepse::Reference::IndexHistorySync).to have_received(:call).once
    expect(Setups::SnapshotBuilder).to have_received(:call).with(as_of: today)
    expect(TelegramBoardJob).to have_received(:perform_later)
    expect(TelegramMarketSummaryJob).to have_received(:perform_later)

    nepse.histories.find_by(traded_on: today).update!(updated_at: zone.parse("2026-10-12 16:30")) # refreshed after the close
    run("2026-10-12 19:05")
    expect(Nepse::Reference::IndexHistorySync).to have_received(:call).once
  end

  it "doesn't send the evening messages when it only fills older sessions" do
    sessions.each { |day| stock_rows(day, 10); StockBrokerFlow.create!(stock: stocks.first, traded_on: day, broker_no: 1) }
    StockSetupSnapshot.create!(stock: stocks.first, traded_on: Date.new(2026, 10, 5), close_price: 1, zone_state: "no_setup")
    allow(TelegramMarketSummaryJob).to receive(:perform_later)

    run("2026-10-12 10:00")
    expect(TelegramMarketSummaryJob).not_to have_received(:perform_later)
  end

  it "builds snapshots for gaps before the latest one" do
    sessions.each { |day| stock_rows(day, 10); StockBrokerFlow.create!(stock: stocks.first, traded_on: day, broker_no: 1) }
    [ 5, 9 ].each { StockSetupSnapshot.create!(stock: stocks.first, traded_on: Date.new(2026, 10, _1), close_price: 1, zone_state: "no_setup") }

    expect(run("2026-10-12 10:00")[:snapshot_sessions]).to eq([ Date.new(2026, 10, 6), Date.new(2026, 10, 7), Date.new(2026, 10, 8) ])
  end

  it "syncs the index when a weekday session is missing, and backfills missing floorsheets" do
    sessions.each { stock_rows(_1, 10) }
    run("2026-10-13 18:00") # Tuesday evening: Mon 12 and Tue 13 aren't stored

    expect(Nepse::Reference::IndexHistorySync).to have_received(:call).with(days: 15)
    expect(Flows::Backfill).to have_received(:call).with(sessions: 5)
  end

  describe "#remaining and #close_missed?" do
    let(:today) { Date.new(2026, 10, 12) }

    before do
      nepse.histories.create!(traded_on: today, index_value: 2600, turnover: 4e9)
      (sessions + [ today ]).each { |day| stock_rows(day, day == Date.new(2026, 10, 8) ? 3 : 10) }
      (sessions + [ today ]).each { StockSetupSnapshot.create!(stock: stocks.first, traded_on: _1, close_price: 1, zone_state: "no_setup") }
    end

    def at(time) = described_class.new(now: zone.parse(time), sync_indices: false)

    it "lists the sessions still missing prices or snapshots" do
      expect(at("2026-10-12 17:30").remaining).to eq(price_sessions: [ Date.new(2026, 10, 8) ], snapshot_sessions: [])
    end

    it "finds a missed 4 PM closing run on the same day only" do
      expect(at("2026-10-12 15:30").close_missed?).to be(false) # prices not final yet
      expect(at("2026-10-12 16:30").close_missed?).to be(true)

      AppSetting.set(SyncMarketPricesJob::CLOSE_STARTED_KEY, "2026-10-12")
      expect(at("2026-10-12 16:30").close_missed?).to be(false)
      expect(at("2026-10-13 10:00").close_missed?).to be(false) # 13 Oct hasn't traded
    end
  end
end

RSpec.describe Maintenance::CatchUp, ".freshness" do
  it "reports the latest snapshot and how many completed sessions came after it" do
    nepse = MarketIndex.create!(symbol: "NEPSE", name: "NEPSE Index")
    stock = create(:stock)
    (5..9).each { nepse.histories.create!(traded_on: Date.new(2026, 10, _1), index_value: 2600) }
    StockSetupSnapshot.create!(stock: stock, traded_on: Date.new(2026, 10, 6), close_price: 1, zone_state: "no_setup")

    result = described_class.freshness(now: ActiveSupport::TimeZone["Asia/Kathmandu"].parse("2026-10-12 10:00"))

    expect(result).to eq(snapshot_on: Date.new(2026, 10, 6), behind_sessions: 3, latest_session: Date.new(2026, 10, 9))
  end
end

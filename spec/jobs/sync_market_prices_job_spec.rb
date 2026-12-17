require "rails_helper"

RSpec.describe SyncMarketPricesJob do
  it "skips outside market hours" do
    allow(Nepse::MarketHours).to receive(:sync_window?).and_return(false)
    expect(Nepse::LivePriceSync).not_to receive(:call)

    expect(described_class.perform_now).to include(skipped: :market_closed)
  end

  it "syncs during market hours" do
    allow(Nepse::MarketHours).to receive(:sync_window?).and_return(true)
    expect(Nepse::LivePriceSync).to receive(:call).and_return({ success: true, processed: 3 })

    expect(described_class.perform_now).to include(success: true, processed: 3)
  end

  it "runs when forced even if the market is closed" do
    allow(Nepse::MarketHours).to receive(:sync_window?).and_return(false)
    expect(Nepse::LivePriceSync).to receive(:call).and_return({ success: true, processed: 3 })
    expect(Watchlist::CloseEvaluator).to receive(:call).and_return({ evaluated: 2, alerts: 1 })

    expect(described_class.perform_now(true)).to include(close: { evaluated: 2, alerts: 1 })
  end

  it "does not judge closes on the intraday runs" do
    allow(Nepse::MarketHours).to receive(:sync_window?).and_return(true)
    allow(Nepse::LivePriceSync).to receive(:call).and_return({ success: true, processed: 3 })
    expect(Watchlist::CloseEvaluator).not_to receive(:call)

    described_class.perform_now
  end

  it "stores nothing on a forced run when no source has today's prices (a holiday)" do
    allow(Nepse::LivePriceSync).to receive(:call).and_return({ success: false, stale: true, reasons: { sharesansar_summary: "prices are for 2026-11-20, not today" } })
    expect(Nepse::DailyPriceImporterService).not_to receive(:call)
    expect(Watchlist::CloseEvaluator).not_to receive(:call)

    expect(described_class.perform_now(true)).to include(stale: true)
  end

  it "falls back to per-symbol prices when a forced sync fails" do
    allow(Nepse::LivePriceSync).to receive(:call).and_return({ success: false, error: "timeout" })
    expect(Nepse::DailyPriceImporterService).to receive(:call).and_return({ success: true, processed: 2 })
    expect(Nepse::LivePriceSync).to receive(:publish)
    expect(Watchlist::CloseEvaluator).to receive(:call).and_return({ evaluated: 0, alerts: 0 })

    expect(described_class.perform_now(true)).to include(success: true, processed: 2)
  end

  describe "closing run when the sources are down" do
    include ActiveJob::TestHelper
    include ActiveSupport::Testing::TimeHelpers

    it "retries in 5 minutes when every source is unreachable, and records the start" do
      allow(Nepse::LivePriceSync).to receive(:call).and_return({ success: false, stale: true, reasons: { sharesansar_summary: "unavailable: Connection reset", sharesansar_live: "unavailable: timeout" } })
      expect(Watchlist::CloseEvaluator).not_to receive(:call)

      freeze_time do
        expect { described_class.perform_now(true) }.to have_enqueued_job(described_class).with(true).at(5.minutes.from_now)
      end
      expect(AppSetting.get(described_class::CLOSE_STARTED_KEY)).to eq(Nepse::MarketHours.today.iso8601)
      expect(AppSetting.get(described_class::CLOSE_DONE_KEY)).to be_nil
    end

    it "retries when the per-symbol fallback fails too" do
      allow(Nepse::LivePriceSync).to receive(:call).and_return({ success: false, error: "timeout" })
      allow(Nepse::DailyPriceImporterService).to receive(:call).and_return({ success: false, error: "timeout" })

      expect { described_class.perform_now(true) }.to have_enqueued_job(described_class).with(true)
    end

    it "records the close once it is stored" do
      allow(Nepse::LivePriceSync).to receive(:call).and_return({ success: true, processed: 3 })
      allow(Watchlist::CloseEvaluator).to receive(:call).and_return({})
      allow(Positions::Monitor).to receive(:call).and_return({})
      allow(PaperTrading::Engine).to receive(:on_close)

      expect { described_class.perform_now(true) }.not_to have_enqueued_job(described_class)
      expect(AppSetting.get(described_class::CLOSE_DONE_KEY)).to eq(Nepse::MarketHours.today.iso8601)
    end

    it "doesn't retry the intraday runs" do
      allow(Nepse::MarketHours).to receive(:sync_window?).and_return(true)
      allow(Nepse::LivePriceSync).to receive(:call).and_return({ success: false, stale: true, reasons: { sharesansar_live: "unavailable: timeout" } })

      expect { described_class.perform_now }.not_to have_enqueued_job(described_class)
    end
  end
end

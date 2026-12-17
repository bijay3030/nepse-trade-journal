require "rails_helper"

RSpec.describe CatchUpJob do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  let(:catch_up) { instance_double(Maintenance::CatchUp, close_missed?: false, remaining: { price_sessions: [], snapshot_sessions: [] }) }
  let(:gap) { { price_sessions: [ Date.new(2026, 12, 15) ], snapshot_sessions: [] } }

  before do
    allow(Maintenance::CatchUp).to receive(:call).and_return({ indices: nil, price_sessions: [ Date.new(2026, 12, 14) ], flow_sessions: [], snapshot_sessions: [] })
    allow(Maintenance::CatchUp).to receive(:new).and_return(catch_up)
  end

  it "records what it filled and schedules nothing when the data is current" do
    expect { described_class.perform_now }.not_to have_enqueued_job

    status = AppSetting.get_json(described_class::STATUS_KEY)
    expect(status).to include("running" => false, "error" => nil, "next_follow_up_at" => nil)
    expect(status["filled"]).to include("price_sessions" => [ "2026-12-14" ])
  end

  it "tries again in 10, then 20, then 30 minutes while prices or snapshots are still missing" do
    allow(catch_up).to receive(:remaining).and_return(gap)

    freeze_time do
      expect { described_class.perform_now }.to have_enqueued_job(described_class).with(1).at(10.minutes.from_now)
      expect { described_class.perform_now(1) }.to have_enqueued_job(described_class).with(2).at(20.minutes.from_now)
      expect { described_class.perform_now(2) }.to have_enqueued_job(described_class).with(3).at(30.minutes.from_now)
      expect { described_class.perform_now(3) }.not_to have_enqueued_job
    end
    expect(AppSetting.get_json(described_class::STATUS_KEY)["remaining"]).to eq("price_sessions" => [ "2026-12-15" ], "snapshot_sessions" => [])
  end

  it "stops the quick follow-ups after a few a day" do
    allow(catch_up).to receive(:remaining).and_return(gap)
    AppSetting.merge_json(described_class::STATUS_KEY, follow_ups_on: Nepse::MarketHours.today.iso8601, follow_ups: described_class::MAX_FOLLOW_UPS_PER_DAY)

    expect { described_class.perform_now }.not_to have_enqueued_job
  end

  it "runs the missed 4 PM closing sync" do
    allow(catch_up).to receive(:close_missed?).and_return(true)

    expect { described_class.perform_now }.to have_enqueued_job(SyncMarketPricesJob).with(true)
    expect(AppSetting.get_json(described_class::STATUS_KEY)["close_sync"]).to be(true)
  end

  it "records a failure" do
    allow(Maintenance::CatchUp).to receive(:call).and_raise(ActiveRecord::StatementInvalid, "boom")

    expect { described_class.perform_now }.to raise_error(ActiveRecord::StatementInvalid)
    expect(AppSetting.get_json(described_class::STATUS_KEY)).to include("running" => false, "error" => "ActiveRecord::StatementInvalid: boom")
  end
end

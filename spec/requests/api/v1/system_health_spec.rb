require "rails_helper"

RSpec.describe "System health", type: :request do
  include ActiveJob::TestHelper

  let(:user) { create(:user) }
  let(:headers) { { "Authorization" => "Bearer #{JWT.encode({ jti: user.jti, sub: user.id }, 'secret', 'HS256')}" } }

  def json = JSON.parse(response.body)

  it "reports the status, problems and each part" do
    get "/api/v1/system_health", headers: headers

    expect(response).to have_http_status(:ok)
    expect(json.keys).to include("status", "checked_at", "problems", "worker", "data", "catch_up", "jobs", "telegram")
    expect(json["jobs"].map { _1["name"] }).to include("SyncMarketPricesJob", "CatchUpJob")
  end

  it "queues a catch-up now" do
    expect { post "/api/v1/system_health/catch_up", headers: headers }.to have_enqueued_job(CatchUpJob)
    expect(response).to have_http_status(:accepted)
    expect(json["queued"]).to be(true)
  end
end

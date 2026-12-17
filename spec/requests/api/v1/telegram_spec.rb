require "rails_helper"

RSpec.describe "Telegram settings", type: :request do
  let(:user) { create(:user) }
  let(:headers) { { "Authorization" => "Bearer #{JWT.encode({ jti: user.jti, sub: user.id }, 'secret', 'HS256')}" } }
  let(:client) { instance_double(Telegram::Client, bot_username: "nepse_journal_bot", send_message: {}, get_updates: []) }

  def json = JSON.parse(response.body)

  before do
    allow(Telegram::Client).to receive(:configured?).and_return(true)
    allow(Telegram::Client).to receive(:new).and_return(client)
  end

  it "reports the status and returns a one-time link" do
    get "/api/v1/telegram", headers: headers
    expect(json).to include("configured" => true, "linked" => false, "pending" => false, "watchlist_alerts" => true, "board_alerts" => true, "scanner_entry_alerts" => true, "morning_watch" => true, "market_summary" => true, "event_alerts" => true)

    post "/api/v1/telegram/link", headers: headers
    code = user.reload.telegram_link_token
    expect(json).to include("code" => code, "bot_username" => "nepse_journal_bot", "link_url" => "https://t.me/nepse_journal_bot?start=#{code}")
    expect(json["pending"]).to be(true)
  end

  it "checks for the Start message, saves the switches, sends a test and unlinks" do
    post "/api/v1/telegram/link", headers: headers
    allow(client).to receive(:get_updates).and_return(
      [ { "update_id" => 1, "message" => { "text" => "/start #{user.reload.telegram_link_token}", "chat" => { "id" => 42, "type" => "private" }, "from" => { "username" => "trader" } } } ]
    )

    post "/api/v1/telegram/check", headers: headers
    expect(json).to include("linked" => true, "username" => "trader")

    patch "/api/v1/telegram", params: { board_alerts: false }, headers: headers, as: :json
    expect(json).to include("board_alerts" => false, "watchlist_alerts" => true)
    patch "/api/v1/telegram", params: { scanner_entry_alerts: false }, headers: headers, as: :json
    expect(json).to include("scanner_entry_alerts" => false, "board_alerts" => false)
    patch "/api/v1/telegram", params: { morning_watch: false }, headers: headers, as: :json
    expect(json).to include("morning_watch" => false)
    patch "/api/v1/telegram", params: { market_summary: false }, headers: headers, as: :json
    expect(json).to include("market_summary" => false)
    patch "/api/v1/telegram", params: { event_alerts: false }, headers: headers, as: :json
    expect(json).to include("event_alerts" => false)

    post "/api/v1/telegram/test", headers: headers
    expect(json["sent"]).to be(true)
    expect(client).to have_received(:send_message).with("42", /Test message/)
    expect(json["last_sent_at"]).to be_present

    allow(client).to receive(:send_message).and_raise(Telegram::Error.new("Telegram sendMessage failed: Errno::ECONNRESET"))
    post "/api/v1/telegram/test", headers: headers
    expect(response).to have_http_status(:bad_gateway)
    get "/api/v1/telegram", headers: headers
    expect(json).to include("linked" => true, "last_error" => "Telegram sendMessage failed: Errno::ECONNRESET")

    delete "/api/v1/telegram", headers: headers
    expect(json["linked"]).to be(false)
  end

  it "explains when the bot token isn't set" do
    allow(Telegram::Client).to receive(:configured?).and_return(false)

    post "/api/v1/telegram/link", headers: headers
    expect(response).to have_http_status(:service_unavailable)
    expect(json["error"]).to include("TELEGRAM_BOT_TOKEN")
  end
end

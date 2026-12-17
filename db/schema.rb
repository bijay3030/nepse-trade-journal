# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_17_010728) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "app_settings", force: :cascade do |t|
    t.string "key", null: false
    t.string "value"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["key"], name: "index_app_settings_on_key", unique: true
  end

  create_table "audit_logs", force: :cascade do |t|
    t.bigint "user_id"
    t.string "auditable_type", null: false
    t.bigint "auditable_id", null: false
    t.string "action", null: false
    t.jsonb "changes_snapshot", default: {}, null: false
    t.jsonb "metadata", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["action"], name: "index_audit_logs_on_action"
    t.index ["auditable_type", "auditable_id"], name: "index_audit_logs_on_auditable_type_and_auditable_id"
    t.index ["user_id"], name: "index_audit_logs_on_user_id"
  end

  create_table "backtest_runs", force: :cascade do |t|
    t.date "from_date"
    t.date "to_date"
    t.integer "sessions", default: 0, null: false
    t.jsonb "parameters", default: {}, null: false
    t.jsonb "results", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "brokers", force: :cascade do |t|
    t.string "broker_no", null: false
    t.string "name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["broker_no"], name: "index_brokers_on_broker_no", unique: true
  end

  create_table "daily_digests", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.date "traded_on", null: false
    t.jsonb "content", default: {}, null: false
    t.datetime "read_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id", "traded_on"], name: "index_daily_digests_on_user_id_and_traded_on", unique: true
    t.index ["user_id"], name: "index_daily_digests_on_user_id"
  end

  create_table "daily_journal_versions", force: :cascade do |t|
    t.bigint "daily_journal_id", null: false
    t.bigint "user_id"
    t.integer "version_number", null: false
    t.string "mood"
    t.integer "discipline_score"
    t.text "content"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["daily_journal_id", "version_number"], name: "index_journal_versions_on_journal_and_version", unique: true
    t.index ["daily_journal_id"], name: "index_daily_journal_versions_on_daily_journal_id"
    t.index ["user_id"], name: "index_daily_journal_versions_on_user_id"
  end

  create_table "daily_journals", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id"
    t.date "trade_date"
    t.string "mood"
    t.integer "discipline_score"
    t.text "content"
    t.datetime "deleted_at"
    t.index ["deleted_at"], name: "index_daily_journals_on_deleted_at"
    t.index ["user_id", "trade_date"], name: "index_daily_journals_on_user_id_and_trade_date", unique: true
    t.index ["user_id"], name: "index_daily_journals_on_user_id"
  end

  create_table "holdings", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "portfolio_id", null: false
    t.bigint "stock_id", null: false
    t.integer "quantity", default: 0, null: false
    t.decimal "average_buy_price", precision: 12, scale: 2, default: "0.0", null: false
    t.datetime "last_buy_date"
    t.index ["portfolio_id", "stock_id"], name: "index_holdings_on_portfolio_id_and_stock_id", unique: true
    t.index ["portfolio_id"], name: "index_holdings_on_portfolio_id"
    t.index ["stock_id"], name: "index_holdings_on_stock_id"
  end

  create_table "lab_paper_trades", force: :cascade do |t|
    t.bigint "stock_id", null: false
    t.string "strategy", null: false
    t.date "signal_on", null: false
    t.jsonb "levels", default: {}, null: false
    t.jsonb "record", default: {}, null: false
    t.string "status", default: "pending", null: false
    t.date "entry_on"
    t.decimal "entry_price", precision: 12, scale: 2
    t.date "exit_on"
    t.decimal "exit_price", precision: 12, scale: 2
    t.string "exit_reason"
    t.decimal "return_pct", precision: 8, scale: 2
    t.decimal "r_multiple", precision: 8, scale: 2
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["status"], name: "index_lab_paper_trades_on_status"
    t.index ["stock_id", "strategy", "signal_on"], name: "index_lab_paper_trades_on_stock_id_and_strategy_and_signal_on", unique: true
    t.index ["stock_id"], name: "index_lab_paper_trades_on_stock_id"
  end

  create_table "market_event_deliveries", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "market_event_id", null: false
    t.string "reason", default: "new", null: false
    t.datetime "created_at", null: false
    t.index ["market_event_id"], name: "index_market_event_deliveries_on_market_event_id"
    t.index ["user_id", "market_event_id", "reason"], name: "index_market_event_deliveries_once", unique: true
    t.index ["user_id"], name: "index_market_event_deliveries_on_user_id"
  end

  create_table "market_events", force: :cascade do |t|
    t.bigint "stock_id"
    t.string "source", null: false
    t.string "external_id", null: false
    t.string "kind", null: false
    t.string "title", null: false
    t.string "url"
    t.date "published_on", null: false
    t.date "event_on"
    t.jsonb "data", default: {}, null: false
    t.string "impact", default: "neutral", null: false
    t.string "reason"
    t.boolean "important", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["event_on"], name: "index_market_events_on_event_on"
    t.index ["published_on"], name: "index_market_events_on_published_on"
    t.index ["source", "external_id"], name: "index_market_events_on_source_and_external_id", unique: true
    t.index ["stock_id"], name: "index_market_events_on_stock_id"
  end

  create_table "market_index_archives", force: :cascade do |t|
    t.bigint "market_index_id", null: false
    t.date "traded_on", null: false
    t.decimal "index_value", precision: 12, scale: 2, null: false
    t.index ["market_index_id", "traded_on"], name: "index_market_index_archives_on_market_index_id_and_traded_on", unique: true
    t.index ["market_index_id"], name: "index_market_index_archives_on_market_index_id"
  end

  create_table "market_index_histories", force: :cascade do |t|
    t.bigint "market_index_id", null: false
    t.date "traded_on", null: false
    t.decimal "index_value", precision: 12, scale: 2, default: "0.0", null: false
    t.decimal "change_point", precision: 12, scale: 2, default: "0.0", null: false
    t.decimal "change_percent", precision: 8, scale: 2, default: "0.0", null: false
    t.decimal "turnover", precision: 18, scale: 2, default: "0.0", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["market_index_id", "traded_on"], name: "index_market_index_histories_on_market_index_id_and_traded_on", unique: true
    t.index ["market_index_id"], name: "index_market_index_histories_on_market_index_id"
  end

  create_table "market_indices", force: :cascade do |t|
    t.string "name", null: false
    t.string "symbol", null: false
    t.decimal "current_value", precision: 12, scale: 2, default: "0.0", null: false
    t.decimal "change_point", precision: 12, scale: 2, default: "0.0", null: false
    t.decimal "change_percent", precision: 8, scale: 2, default: "0.0", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "sector"
    t.string "source"
    t.index ["symbol"], name: "index_market_indices_on_symbol", unique: true
  end

  create_table "paper_trade_events", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "paper_trade_id"
    t.bigint "stock_id", null: false
    t.string "action", null: false
    t.decimal "price", precision: 12, scale: 2
    t.text "reason", null: false
    t.datetime "at", null: false
    t.jsonb "data", default: {}, null: false
    t.index ["paper_trade_id"], name: "index_paper_trade_events_on_paper_trade_id"
    t.index ["stock_id"], name: "index_paper_trade_events_on_stock_id"
    t.index ["user_id", "at"], name: "index_paper_trade_events_on_user_id_and_at"
    t.index ["user_id"], name: "index_paper_trade_events_on_user_id"
  end

  create_table "paper_trades", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "stock_id", null: false
    t.string "status", default: "pending", null: false
    t.string "trigger", null: false
    t.string "trigger_key", null: false
    t.date "signal_on", null: false
    t.text "buy_reason", null: false
    t.integer "quantity", null: false
    t.decimal "stop_price", precision: 12, scale: 2, null: false
    t.decimal "initial_stop_price", precision: 12, scale: 2, null: false
    t.decimal "target_price", precision: 12, scale: 2
    t.decimal "entry_price", precision: 12, scale: 2
    t.datetime "entry_at"
    t.decimal "buy_costs", precision: 12, scale: 2
    t.decimal "exit_price", precision: 12, scale: 2
    t.datetime "exit_at"
    t.string "exit_rule"
    t.text "sell_reason"
    t.decimal "sell_costs", precision: 12, scale: 2
    t.decimal "cgt", precision: 12, scale: 2
    t.decimal "net_pnl", precision: 14, scale: 2
    t.decimal "return_pct", precision: 8, scale: 2
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["stock_id"], name: "index_paper_trades_on_stock_id"
    t.index ["user_id", "status"], name: "index_paper_trades_on_user_id_and_status"
    t.index ["user_id", "trigger_key"], name: "index_paper_trades_on_user_id_and_trigger_key", unique: true
    t.index ["user_id"], name: "index_paper_trades_on_user_id"
  end

  create_table "portfolios", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.string "name", null: false
    t.index ["user_id", "name"], name: "index_portfolios_on_user_id_and_name", unique: true
    t.index ["user_id"], name: "index_portfolios_on_user_id"
  end

  create_table "position_alerts", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "position_id", null: false
    t.string "kind", null: false
    t.string "key", default: "", null: false
    t.text "message", null: false
    t.decimal "price", precision: 12, scale: 2
    t.datetime "read_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["position_id", "kind", "key"], name: "index_position_alerts_on_position_id_and_kind_and_key", unique: true
    t.index ["position_id"], name: "index_position_alerts_on_position_id"
    t.index ["user_id", "read_at"], name: "index_position_alerts_on_user_id_and_read_at"
    t.index ["user_id"], name: "index_position_alerts_on_user_id"
  end

  create_table "position_fills", force: :cascade do |t|
    t.bigint "position_id", null: false
    t.string "side", null: false
    t.decimal "price", precision: 12, scale: 2, null: false
    t.integer "quantity", null: false
    t.date "traded_on", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["position_id"], name: "index_position_fills_on_position_id"
  end

  create_table "positions", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "stock_id", null: false
    t.bigint "watchlist_item_id"
    t.string "status", default: "open", null: false
    t.string "setup_type"
    t.decimal "stop_price", precision: 12, scale: 2, null: false
    t.decimal "initial_stop_price", precision: 12, scale: 2, null: false
    t.decimal "target_price", precision: 12, scale: 2
    t.date "closed_on"
    t.text "notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "review_plan_followed"
    t.jsonb "review_tags", default: [], null: false
    t.text "review_lesson"
    t.datetime "reviewed_at"
    t.index ["stock_id"], name: "index_positions_on_stock_id"
    t.index ["user_id", "stock_id"], name: "index_positions_one_open_per_stock", unique: true, where: "((status)::text = 'open'::text)"
    t.index ["user_id"], name: "index_positions_on_user_id"
    t.index ["watchlist_item_id"], name: "index_positions_on_watchlist_item_id"
  end

  create_table "solid_queue_batch_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.bigint "batch_id", null: false
    t.datetime "created_at", null: false
    t.index ["batch_id"], name: "index_solid_queue_batch_executions_on_batch_id"
    t.index ["job_id"], name: "index_solid_queue_batch_executions_on_job_id", unique: true
  end

  create_table "solid_queue_batches", force: :cascade do |t|
    t.string "active_job_batch_id"
    t.string "description"
    t.text "on_finish"
    t.text "on_success"
    t.text "on_failure"
    t.text "metadata"
    t.integer "total_jobs", default: 0, null: false
    t.integer "completed_jobs", default: 0, null: false
    t.integer "failed_jobs", default: 0, null: false
    t.datetime "enqueued_at"
    t.datetime "finished_at"
    t.datetime "failed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["active_job_batch_id"], name: "index_solid_queue_batches_on_active_job_batch_id", unique: true
    t.index ["finished_at"], name: "index_solid_queue_batches_on_finished_at"
  end

  create_table "solid_queue_blocked_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.string "queue_name", null: false
    t.integer "priority", default: 0, null: false
    t.string "concurrency_key", null: false
    t.datetime "expires_at", null: false
    t.datetime "created_at", null: false
    t.index ["concurrency_key", "priority", "job_id"], name: "index_solid_queue_blocked_executions_for_release"
    t.index ["expires_at", "concurrency_key"], name: "index_solid_queue_blocked_executions_for_maintenance"
    t.index ["job_id"], name: "index_solid_queue_blocked_executions_on_job_id", unique: true
  end

  create_table "solid_queue_claimed_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.bigint "process_id"
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_claimed_executions_on_job_id", unique: true
    t.index ["process_id", "job_id"], name: "index_solid_queue_claimed_executions_on_process_id_and_job_id"
  end

  create_table "solid_queue_failed_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.text "error"
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_failed_executions_on_job_id", unique: true
  end

  create_table "solid_queue_jobs", force: :cascade do |t|
    t.string "queue_name", null: false
    t.string "class_name", null: false
    t.text "arguments"
    t.integer "priority", default: 0, null: false
    t.string "active_job_id"
    t.datetime "scheduled_at"
    t.datetime "finished_at"
    t.string "concurrency_key"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "batch_id"
    t.index ["active_job_id"], name: "index_solid_queue_jobs_on_active_job_id"
    t.index ["batch_id"], name: "index_solid_queue_jobs_on_batch_id"
    t.index ["class_name"], name: "index_solid_queue_jobs_on_class_name"
    t.index ["finished_at"], name: "index_solid_queue_jobs_on_finished_at"
    t.index ["queue_name", "finished_at"], name: "index_solid_queue_jobs_for_filtering"
    t.index ["scheduled_at", "finished_at"], name: "index_solid_queue_jobs_for_alerting"
  end

  create_table "solid_queue_pauses", force: :cascade do |t|
    t.string "queue_name", null: false
    t.datetime "created_at", null: false
    t.index ["queue_name"], name: "index_solid_queue_pauses_on_queue_name", unique: true
  end

  create_table "solid_queue_processes", force: :cascade do |t|
    t.string "kind", null: false
    t.datetime "last_heartbeat_at", null: false
    t.bigint "supervisor_id"
    t.integer "pid", null: false
    t.string "hostname"
    t.text "metadata"
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.index ["last_heartbeat_at"], name: "index_solid_queue_processes_on_last_heartbeat_at"
    t.index ["name", "supervisor_id"], name: "index_solid_queue_processes_on_name_and_supervisor_id", unique: true
    t.index ["supervisor_id"], name: "index_solid_queue_processes_on_supervisor_id"
  end

  create_table "solid_queue_ready_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.string "queue_name", null: false
    t.integer "priority", default: 0, null: false
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_ready_executions_on_job_id", unique: true
    t.index ["priority", "job_id"], name: "index_solid_queue_poll_all"
    t.index ["queue_name", "priority", "job_id"], name: "index_solid_queue_poll_by_queue"
  end

  create_table "solid_queue_recurring_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.string "task_key", null: false
    t.datetime "run_at", null: false
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_recurring_executions_on_job_id", unique: true
    t.index ["task_key", "run_at"], name: "index_solid_queue_recurring_executions_on_task_key_and_run_at", unique: true
  end

  create_table "solid_queue_recurring_tasks", force: :cascade do |t|
    t.string "key", null: false
    t.string "schedule", null: false
    t.string "command", limit: 2048
    t.string "class_name"
    t.text "arguments"
    t.string "queue_name"
    t.integer "priority", default: 0
    t.boolean "static", default: true, null: false
    t.text "description"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["key"], name: "index_solid_queue_recurring_tasks_on_key", unique: true
    t.index ["static"], name: "index_solid_queue_recurring_tasks_on_static"
  end

  create_table "solid_queue_scheduled_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.string "queue_name", null: false
    t.integer "priority", default: 0, null: false
    t.datetime "scheduled_at", null: false
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_scheduled_executions_on_job_id", unique: true
    t.index ["scheduled_at", "priority", "job_id"], name: "index_solid_queue_dispatch_all"
  end

  create_table "solid_queue_semaphores", force: :cascade do |t|
    t.string "key", null: false
    t.integer "value", default: 1, null: false
    t.datetime "expires_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["expires_at"], name: "index_solid_queue_semaphores_on_expires_at"
    t.index ["key", "value"], name: "index_solid_queue_semaphores_on_key_and_value"
    t.index ["key"], name: "index_solid_queue_semaphores_on_key", unique: true
  end

  create_table "stock_broker_flows", force: :cascade do |t|
    t.bigint "stock_id", null: false
    t.date "traded_on", null: false
    t.string "broker_no", null: false
    t.bigint "buy_quantity", default: 0, null: false
    t.bigint "sell_quantity", default: 0, null: false
    t.decimal "buy_amount", precision: 18, scale: 2, default: "0.0", null: false
    t.decimal "sell_amount", precision: 18, scale: 2, default: "0.0", null: false
    t.integer "trades", default: 0, null: false
    t.index ["stock_id", "traded_on", "broker_no"], name: "index_broker_flows_on_stock_day_broker", unique: true
    t.index ["traded_on"], name: "index_stock_broker_flows_on_traded_on"
  end

  create_table "stock_company_financials", force: :cascade do |t|
    t.bigint "stock_id", null: false
    t.string "fiscal_year", null: false
    t.string "quarter", null: false
    t.date "reported_on"
    t.decimal "eps", precision: 10, scale: 2, default: "0.0", null: false
    t.decimal "pe_ratio", precision: 10, scale: 2, default: "0.0", null: false
    t.decimal "book_value", precision: 10, scale: 2, default: "0.0", null: false
    t.decimal "pb_ratio", precision: 10, scale: 2, default: "0.0", null: false
    t.decimal "roe", precision: 6, scale: 2, default: "0.0", null: false
    t.decimal "net_profit", precision: 18, scale: 2, default: "0.0", null: false
    t.decimal "paid_up_capital", precision: 18, scale: 2, default: "0.0", null: false
    t.decimal "reserve_and_surplus", precision: 18, scale: 2, default: "0.0", null: false
    t.decimal "npl_ratio", precision: 6, scale: 2, default: "0.0", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.jsonb "field_sources", default: {}, null: false
    t.decimal "roa", precision: 8, scale: 2
    t.decimal "distributable_profit_per_share", precision: 10, scale: 2
    t.decimal "growth_rate", precision: 10, scale: 2
    t.index ["stock_id", "fiscal_year", "quarter"], name: "index_financials_on_stock_fy_quarter", unique: true
    t.index ["stock_id"], name: "index_stock_company_financials_on_stock_id"
  end

  create_table "stock_daily_indicators", force: :cascade do |t|
    t.bigint "stock_id", null: false
    t.bigint "stock_daily_price_id"
    t.date "traded_on", null: false
    t.decimal "sma_20", precision: 12, scale: 2
    t.decimal "sma_50", precision: 12, scale: 2
    t.decimal "sma_150", precision: 12, scale: 2
    t.decimal "sma_200", precision: 12, scale: 2
    t.decimal "ema_20", precision: 12, scale: 2
    t.decimal "ema_50", precision: 12, scale: 2
    t.decimal "atr_14", precision: 12, scale: 2
    t.decimal "atr_percent", precision: 8, scale: 2
    t.bigint "avg_volume_10"
    t.bigint "avg_volume_20"
    t.bigint "avg_volume_50"
    t.decimal "rvol", precision: 8, scale: 2
    t.decimal "high_52w", precision: 12, scale: 2
    t.decimal "low_52w", precision: 12, scale: 2
    t.decimal "pct_below_high_52w", precision: 8, scale: 2
    t.decimal "pct_above_low_52w", precision: 8, scale: 2
    t.decimal "change_pct_1d", precision: 8, scale: 2
    t.decimal "change_pct_20d", precision: 8, scale: 2
    t.decimal "change_pct_50d", precision: 8, scale: 2
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["stock_daily_price_id"], name: "index_stock_daily_indicators_on_stock_daily_price_id"
    t.index ["stock_id", "traded_on"], name: "index_stock_daily_indicators_on_stock_id_and_traded_on", unique: true
    t.index ["stock_id"], name: "index_stock_daily_indicators_on_stock_id"
    t.index ["traded_on"], name: "index_stock_daily_indicators_on_traded_on"
  end

  create_table "stock_daily_prices", force: :cascade do |t|
    t.bigint "stock_id", null: false
    t.date "traded_on", null: false
    t.decimal "open_price", precision: 12, scale: 2, default: "0.0", null: false
    t.decimal "high_price", precision: 12, scale: 2, default: "0.0", null: false
    t.decimal "low_price", precision: 12, scale: 2, default: "0.0", null: false
    t.decimal "close_price", precision: 12, scale: 2, default: "0.0", null: false
    t.decimal "previous_close", precision: 12, scale: 2, default: "0.0", null: false
    t.decimal "change_amount", precision: 12, scale: 2, default: "0.0", null: false
    t.decimal "change_percent", precision: 8, scale: 2, default: "0.0", null: false
    t.bigint "volume", default: 0, null: false
    t.decimal "turnover", precision: 18, scale: 2, default: "0.0", null: false
    t.integer "total_trades", default: 0, null: false
    t.decimal "vwap", precision: 12, scale: 2, default: "0.0", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["stock_id", "traded_on"], name: "index_stock_daily_prices_on_stock_id_and_traded_on", unique: true
    t.index ["stock_id"], name: "index_stock_daily_prices_on_stock_id"
    t.index ["traded_on"], name: "index_stock_daily_prices_on_traded_on"
  end

  create_table "stock_dividends", force: :cascade do |t|
    t.bigint "stock_id", null: false
    t.string "fiscal_year", null: false
    t.decimal "cash_percent", precision: 8, scale: 2
    t.decimal "bonus_percent", precision: 8, scale: 2
    t.decimal "total_percent", precision: 8, scale: 2
    t.date "announced_on"
    t.date "book_close_on"
    t.date "agm_on"
    t.string "source", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "history_refreshed_at"
    t.index ["stock_id", "fiscal_year"], name: "index_stock_dividends_on_stock_id_and_fiscal_year", unique: true
    t.index ["stock_id"], name: "index_stock_dividends_on_stock_id"
  end

  create_table "stock_intraday_volumes", force: :cascade do |t|
    t.bigint "stock_id", null: false
    t.date "traded_on", null: false
    t.integer "minute", null: false
    t.bigint "volume", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["stock_id", "traded_on", "minute"], name: "index_intraday_volumes_unique", unique: true
    t.index ["stock_id"], name: "index_stock_intraday_volumes_on_stock_id"
    t.index ["traded_on"], name: "index_stock_intraday_volumes_on_traded_on"
  end

  create_table "stock_price_archives", force: :cascade do |t|
    t.bigint "stock_id", null: false
    t.date "traded_on", null: false
    t.decimal "open_price", precision: 12, scale: 2
    t.decimal "high_price", precision: 12, scale: 2
    t.decimal "low_price", precision: 12, scale: 2
    t.decimal "close_price", precision: 12, scale: 2, null: false
    t.bigint "volume"
    t.index ["stock_id", "traded_on"], name: "index_stock_price_archives_on_stock_id_and_traded_on", unique: true
    t.index ["stock_id"], name: "index_stock_price_archives_on_stock_id"
  end

  create_table "stock_setup_snapshots", force: :cascade do |t|
    t.bigint "stock_id", null: false
    t.date "traded_on", null: false
    t.decimal "close_price", precision: 12, scale: 2, null: false
    t.integer "trend_rules_passed", default: 0, null: false
    t.jsonb "trend_checks", default: [], null: false
    t.integer "rs_rating"
    t.decimal "rs_score", precision: 10, scale: 4
    t.string "setup_type"
    t.string "zone_state", null: false
    t.decimal "entry_zone_low", precision: 12, scale: 2
    t.decimal "entry_zone_high", precision: 12, scale: 2
    t.decimal "invalidation_price", precision: 12, scale: 2
    t.decimal "target_price", precision: 12, scale: 2
    t.decimal "pivot_price", precision: 12, scale: 2
    t.decimal "distance_to_zone_pct", precision: 8, scale: 2
    t.integer "setup_quality", default: 0, null: false
    t.integer "readiness_score", default: 0, null: false
    t.jsonb "readiness_components", default: {}, null: false
    t.boolean "in_buy_zone", default: false, null: false
    t.jsonb "screener_row", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "flow_state"
    t.decimal "flow_score", precision: 8, scale: 2
    t.jsonb "flow", default: {}, null: false
    t.decimal "avg_turnover", precision: 18, scale: 2
    t.decimal "change_pct", precision: 8, scale: 2
    t.jsonb "guards", default: [], null: false
    t.jsonb "extension", default: {}, null: false
    t.jsonb "signals", default: {}, null: false
    t.index ["stock_id", "traded_on"], name: "index_stock_setup_snapshots_on_stock_id_and_traded_on", unique: true
    t.index ["stock_id"], name: "index_stock_setup_snapshots_on_stock_id"
    t.index ["traded_on", "in_buy_zone"], name: "index_stock_setup_snapshots_on_traded_on_and_in_buy_zone"
    t.index ["traded_on", "readiness_score"], name: "index_stock_setup_snapshots_on_traded_on_and_readiness_score"
  end

  create_table "stocks", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "symbol", null: false
    t.string "name", null: false
    t.string "sector", null: false
    t.decimal "last_price", precision: 12, scale: 2, default: "0.0", null: false
    t.datetime "last_updated", null: false
    t.decimal "change_percent", precision: 8, scale: 2, default: "0.0", null: false
    t.bigint "volume", default: 0, null: false
    t.string "security_type", default: "Equity", null: false
    t.bigint "listed_shares", default: 0, null: false
    t.decimal "paid_up_value", precision: 12, scale: 2, default: "100.0", null: false
    t.decimal "market_cap", precision: 18, scale: 2, default: "0.0", null: false
    t.decimal "high_52w", precision: 12, scale: 2, default: "0.0", null: false
    t.decimal "low_52w", precision: 12, scale: 2, default: "0.0", null: false
    t.boolean "is_active", default: true, null: false
    t.text "description"
    t.string "company_website"
    t.jsonb "field_sources", default: {}, null: false
    t.integer "chukul_id"
    t.integer "chukul_sector_id"
    t.index ["chukul_id"], name: "index_stocks_on_chukul_id", unique: true
    t.index ["is_active"], name: "index_stocks_on_is_active"
    t.index ["sector"], name: "index_stocks_on_sector"
    t.index ["security_type"], name: "index_stocks_on_security_type"
    t.index ["symbol"], name: "index_stocks_on_symbol", unique: true
  end

  create_table "telegram_deliveries", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "stock_id", null: false
    t.string "kind", null: false
    t.date "traded_on", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["stock_id"], name: "index_telegram_deliveries_on_stock_id"
    t.index ["user_id", "stock_id", "kind", "traded_on"], name: "index_telegram_deliveries_once_per_day", unique: true
    t.index ["user_id"], name: "index_telegram_deliveries_on_user_id"
  end

  create_table "trade_executions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "trade_plan_id", null: false
    t.decimal "actual_entry_price", precision: 12, scale: 2, null: false
    t.integer "quantity", null: false
    t.datetime "entry_time", null: false
    t.string "broker"
    t.decimal "broker_fees", precision: 12, scale: 2, default: "0.0", null: false
    t.string "order_type"
    t.string "entry_efficiency"
    t.text "notes"
    t.datetime "deleted_at"
    t.index ["deleted_at"], name: "index_trade_executions_on_deleted_at"
    t.index ["trade_plan_id"], name: "index_trade_executions_on_trade_plan_id", unique: true
  end

  create_table "trade_plans", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.bigint "stock_id", null: false
    t.bigint "trading_strategy_id"
    t.string "status", default: "planned", null: false
    t.string "entry_strategy"
    t.string "analysis_type"
    t.text "entry_trigger_description"
    t.decimal "planned_entry_price", precision: 12, scale: 2
    t.decimal "target_price", precision: 12, scale: 2
    t.decimal "stop_loss_price", precision: 12, scale: 2
    t.decimal "position_size_percent", precision: 6, scale: 2
    t.integer "planned_quantity"
    t.string "expected_hold_duration"
    t.string "market_condition_at_entry"
    t.string "emotional_state_at_entry"
    t.string "sector_trend"
    t.text "news_catalyst"
    t.datetime "deleted_at"
    t.index ["deleted_at"], name: "index_trade_plans_on_deleted_at"
    t.index ["status"], name: "index_trade_plans_on_status"
    t.index ["stock_id"], name: "index_trade_plans_on_stock_id"
    t.index ["trading_strategy_id"], name: "index_trade_plans_on_trading_strategy_id"
    t.index ["user_id"], name: "index_trade_plans_on_user_id"
  end

  create_table "trade_results", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "trade_execution_id", null: false
    t.decimal "exit_price", precision: 12, scale: 2, null: false
    t.datetime "exit_date", null: false
    t.string "exit_reason"
    t.string "exit_efficiency"
    t.decimal "max_price_reached", precision: 12, scale: 2
    t.decimal "min_price_reached", precision: 12, scale: 2
    t.decimal "exit_broker_fees", precision: 12, scale: 2, default: "0.0", null: false
    t.jsonb "mistake_tags", default: [], null: false
    t.text "lesson_learned"
    t.string "emotional_state_at_exit"
    t.datetime "deleted_at"
    t.index ["deleted_at"], name: "index_trade_results_on_deleted_at"
    t.index ["trade_execution_id"], name: "index_trade_results_on_trade_execution_id", unique: true
  end

  create_table "trading_strategies", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "name", null: false
    t.text "description"
    t.boolean "is_default", default: false, null: false
    t.index ["is_default"], name: "index_trading_strategies_on_is_default"
    t.index ["name"], name: "index_trading_strategies_on_name", unique: true
  end

  create_table "users", force: :cascade do |t|
    t.string "email", default: "", null: false
    t.string "encrypted_password", default: "", null: false
    t.string "jti", null: false
    t.datetime "remember_created_at"
    t.datetime "reset_password_sent_at"
    t.string "reset_password_token"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "digest_enabled", default: true, null: false
    t.jsonb "digest_sections", default: ["market", "entry_zone", "watchlist"], null: false
    t.string "telegram_chat_id"
    t.string "telegram_username"
    t.string "telegram_link_token"
    t.datetime "telegram_link_expires_at"
    t.boolean "telegram_watchlist_alerts", default: true, null: false
    t.boolean "telegram_board_alerts", default: true, null: false
    t.decimal "trading_capital", precision: 15, scale: 2
    t.decimal "risk_per_trade_pct", precision: 5, scale: 2, default: "1.0", null: false
    t.decimal "max_open_risk_pct", precision: 5, scale: 2, default: "6.0", null: false
    t.decimal "max_sector_pct", precision: 5, scale: 2, default: "30.0", null: false
    t.jsonb "scanner_alert_signals", default: [], null: false
    t.boolean "scanner_alert_volume", default: true, null: false
    t.boolean "telegram_scanner_entry_alerts", default: true, null: false
    t.boolean "telegram_morning_watch", default: true, null: false
    t.date "telegram_morning_watch_sent_on"
    t.boolean "telegram_market_summary", default: true, null: false
    t.date "telegram_market_summary_sent_on"
    t.boolean "telegram_event_alerts", default: true, null: false
    t.boolean "paper_trading", default: true, null: false
    t.datetime "telegram_last_sent_at"
    t.string "telegram_last_error"
    t.datetime "telegram_last_error_at"
    t.index ["email"], name: "index_users_on_email", unique: true
    t.index ["jti"], name: "index_users_on_jti", unique: true
    t.index ["reset_password_token"], name: "index_users_on_reset_password_token", unique: true
    t.index ["telegram_chat_id"], name: "index_users_on_telegram_chat_id"
    t.index ["telegram_link_token"], name: "index_users_on_telegram_link_token", unique: true
  end

  create_table "watchlist_alerts", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "watchlist_item_id", null: false
    t.string "kind", null: false
    t.text "message", null: false
    t.decimal "price", precision: 12, scale: 2
    t.decimal "relative_volume", precision: 8, scale: 2
    t.datetime "read_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id", "read_at"], name: "index_watchlist_alerts_on_user_id_and_read_at"
    t.index ["user_id"], name: "index_watchlist_alerts_on_user_id"
    t.index ["watchlist_item_id"], name: "index_watchlist_alerts_on_watchlist_item_id"
  end

  create_table "watchlist_items", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "stock_id", null: false
    t.bigint "trade_plan_id"
    t.string "setup_type", default: "vcp", null: false
    t.string "status", default: "watching", null: false
    t.string "price_state"
    t.decimal "entry_zone_low", precision: 12, scale: 2, null: false
    t.decimal "entry_zone_high", precision: 12, scale: 2, null: false
    t.decimal "invalidation_price", precision: 12, scale: 2, null: false
    t.decimal "stop_loss_price", precision: 12, scale: 2
    t.decimal "target_price", precision: 12, scale: 2
    t.decimal "pivot_price", precision: 12, scale: 2
    t.decimal "price_at_add", precision: 12, scale: 2
    t.jsonb "setup_snapshot", default: {}, null: false
    t.text "notes"
    t.datetime "last_evaluated_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.date "last_close_on"
    t.string "last_close_state"
    t.decimal "last_close_price", precision: 12, scale: 2
    t.decimal "last_close_relative_volume", precision: 8, scale: 2
    t.date "touched_zone_on"
    t.jsonb "level_adjustments", default: [], null: false
    t.boolean "approach_alerted", default: false, null: false
    t.index ["status"], name: "index_watchlist_items_on_status"
    t.index ["stock_id"], name: "index_watchlist_items_on_stock_id"
    t.index ["trade_plan_id"], name: "index_watchlist_items_on_trade_plan_id"
    t.index ["user_id", "stock_id"], name: "index_watchlist_items_on_user_id_and_stock_id", unique: true
    t.index ["user_id"], name: "index_watchlist_items_on_user_id"
  end

  add_foreign_key "audit_logs", "users"
  add_foreign_key "daily_digests", "users"
  add_foreign_key "daily_journal_versions", "daily_journals"
  add_foreign_key "daily_journal_versions", "users"
  add_foreign_key "daily_journals", "users"
  add_foreign_key "holdings", "portfolios"
  add_foreign_key "holdings", "stocks"
  add_foreign_key "lab_paper_trades", "stocks", on_delete: :cascade
  add_foreign_key "market_event_deliveries", "market_events", on_delete: :cascade
  add_foreign_key "market_event_deliveries", "users", on_delete: :cascade
  add_foreign_key "market_events", "stocks", on_delete: :cascade
  add_foreign_key "market_index_archives", "market_indices", on_delete: :cascade
  add_foreign_key "market_index_histories", "market_indices"
  add_foreign_key "paper_trade_events", "paper_trades", on_delete: :cascade
  add_foreign_key "paper_trade_events", "stocks", on_delete: :cascade
  add_foreign_key "paper_trade_events", "users", on_delete: :cascade
  add_foreign_key "paper_trades", "stocks", on_delete: :cascade
  add_foreign_key "paper_trades", "users", on_delete: :cascade
  add_foreign_key "portfolios", "users"
  add_foreign_key "position_alerts", "positions", on_delete: :cascade
  add_foreign_key "position_alerts", "users", on_delete: :cascade
  add_foreign_key "position_fills", "positions", on_delete: :cascade
  add_foreign_key "positions", "stocks"
  add_foreign_key "positions", "users"
  add_foreign_key "positions", "watchlist_items", on_delete: :nullify
  add_foreign_key "solid_queue_batch_executions", "solid_queue_batches", column: "batch_id", on_delete: :cascade
  add_foreign_key "solid_queue_batch_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_blocked_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_claimed_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_failed_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_ready_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_recurring_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_scheduled_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "stock_broker_flows", "stocks"
  add_foreign_key "stock_company_financials", "stocks"
  add_foreign_key "stock_daily_indicators", "stock_daily_prices"
  add_foreign_key "stock_daily_indicators", "stocks"
  add_foreign_key "stock_daily_prices", "stocks"
  add_foreign_key "stock_dividends", "stocks"
  add_foreign_key "stock_intraday_volumes", "stocks", on_delete: :cascade
  add_foreign_key "stock_price_archives", "stocks", on_delete: :cascade
  add_foreign_key "stock_setup_snapshots", "stocks"
  add_foreign_key "telegram_deliveries", "stocks"
  add_foreign_key "telegram_deliveries", "users"
  add_foreign_key "trade_executions", "trade_plans"
  add_foreign_key "trade_plans", "stocks"
  add_foreign_key "trade_plans", "trading_strategies"
  add_foreign_key "trade_plans", "users"
  add_foreign_key "trade_results", "trade_executions"
  add_foreign_key "watchlist_alerts", "users"
  add_foreign_key "watchlist_alerts", "watchlist_items", on_delete: :cascade
  add_foreign_key "watchlist_items", "stocks"
  add_foreign_key "watchlist_items", "trade_plans"
  add_foreign_key "watchlist_items", "users"
end

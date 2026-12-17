import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query"

import api from "../../lib/axios"

export type HealthLevel = "ok" | "warning" | "error"

export type HealthProblem = { level: Exclude<HealthLevel, "ok">; area: "worker" | "data" | "catch_up" | "jobs" | "telegram"; message: string }

export type HealthJob = {
  name: string
  label: string
  last_success_at: string | null
  /** Failures in the last 24 hours; null when the job queue can't be read. */
  failures: number | null
  last_error: string | null
  last_error_at: string | null
}

/** GET /system_health (Maintenance::Health). */
export type SystemHealth = {
  status: HealthLevel
  checked_at: string
  problems: HealthProblem[]
  /** alive is null when the job queue can't be read. */
  worker: { alive: boolean | null; last_heartbeat_at: string | null }
  data: {
    latest_price_session: string | null
    latest_index_session: string | null
    snapshot_on: string | null
    behind_sessions: number
    missing_price_sessions: string[]
    index_behind: boolean
    live_feed: "live" | "delayed" | "closed" | "unknown"
  }
  catch_up: {
    running: boolean
    started_at: string | null
    finished_at: string | null
    error: string | null
    filled: Partial<Record<"price_sessions" | "flow_sessions" | "snapshot_sessions", string[]>>
    remaining: Partial<Record<"price_sessions" | "snapshot_sessions", string[]>>
    close_sync: boolean
    next_follow_up_at: string | null
  }
  jobs: HealthJob[]
  telegram: {
    configured: boolean
    /** TELEGRAM_BOT_TOKEN is set but isn't a bot token, so Telegram is off. */
    token_malformed?: boolean
    linked: boolean
    /** true: reached Telegram in the last 10 minutes; false: the last check failed; null: not known. */
    reachable: boolean | null
    poll_ok_at: string | null
    poll_error: string | null
    poll_error_at: string | null
    last_sent_at: string | null
    last_error: string | null
    last_error_at: string | null
  }
}

export const HEALTH_KEY = ["system-health"]

/** Rechecked every 2 minutes (the banner and Settings share it). */
export function useSystemHealth() {
  return useQuery({
    queryKey: HEALTH_KEY,
    queryFn: async () => (await api.get<SystemHealth>("/system_health")).data,
    refetchInterval: 120_000,
    staleTime: 60_000,
    retry: false,
  })
}

/** Queues a catch-up now instead of waiting for the next hourly run. */
export function useRunCatchUp() {
  const client = useQueryClient()
  return useMutation({
    mutationFn: async () => (await api.post<SystemHealth & { queued: boolean }>("/system_health/catch_up")).data,
    onSuccess: (data) => client.setQueryData(HEALTH_KEY, data),
  })
}

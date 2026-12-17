import { useQueryClient } from "@tanstack/react-query"
import { useEffect } from "react"
import { useLocation } from "react-router-dom"
import { RefreshCw, Send } from "lucide-react"

import { Badge, Button, Card, CardBody, CardHeader } from "../../components/ui"
import { cn } from "../../lib/cn"
import { useTelegramTest } from "../telegram/api"
import { apiErrorMessage } from "../watchlist/api"
import { HEALTH_KEY, type HealthLevel, type SystemHealth, useRunCatchUp, useSystemHealth } from "./api"

const STATUS_LABEL: Record<HealthLevel, string> = { ok: "All good", warning: "Needs a look", error: "Not working" }
const STATUS_TONE: Record<HealthLevel, "gain" | "neutral" | "loss"> = { ok: "gain", warning: "neutral", error: "loss" }

/** "9:05 AM" today, "Dec 14, 4:48 PM" on other days. */
function when(iso: string | null | undefined) {
  if (!iso) return null
  const at = new Date(iso)
  const time = at.toLocaleTimeString([], { hour: "numeric", minute: "2-digit" })
  return at.toDateString() === new Date().toDateString() ? time : `${at.toLocaleDateString([], { month: "short", day: "numeric" })}, ${time}`
}

const day = (iso: string | null) => (iso ? new Date(`${iso}T00:00:00`).toLocaleDateString([], { weekday: "short", month: "short", day: "numeric" }) : "none")
const plural = (n: number, word: string) => `${n} ${word}${n === 1 ? "" : "s"}`

function Row({ label, ok, children }: { label: string; ok: boolean | null; children: React.ReactNode }) {
  return (
    <div className="flex items-start gap-3 rounded-xl border border-mist/70 bg-white/90 px-4 py-3">
      <span aria-hidden="true" className={cn("mt-1.5 h-2.5 w-2.5 shrink-0 rounded-full", ok === true ? "bg-pine" : ok === false ? "bg-ember" : "bg-slate/40")} />
      <div className="min-w-0 text-sm">
        <p className="font-semibold text-ink">{label}</p>
        <div className="text-slate">{children}</div>
      </div>
    </div>
  )
}

function catchUpText(catchUp: SystemHealth["catch_up"]) {
  if (catchUp.running) return `Running since ${when(catchUp.started_at)}.`
  if (!catchUp.finished_at) return "Hasn't run since this check was added. It runs a minute after the server starts and every hour."
  const filled = Object.entries(catchUp.filled).flatMap(([kind, days]) => (days?.length ? [`${plural(days.length, "session")} of ${kind === "price_sessions" ? "prices" : kind === "flow_sessions" ? "broker flows" : "analysis"}`] : []))
  const parts = [`Last run ${when(catchUp.finished_at)}: ${filled.length ? `filled in ${filled.join(", ")}` : "nothing was missing"}.`]
  if (catchUp.close_sync) parts.push("It also ran the missed 4 PM closing check.")
  if (catchUp.error) parts.push(`It failed: ${catchUp.error}`)
  if (catchUp.next_follow_up_at && new Date(catchUp.next_follow_up_at) > new Date()) parts.push(`Trying again at ${when(catchUp.next_follow_up_at)}.`)
  return parts.join(" ")
}

// Settings → System health: is the data current, is the worker running, does Telegram work.
export function SystemHealthCard() {
  const client = useQueryClient()
  const { data, isLoading, isError, isFetching, refetch } = useSystemHealth()
  const catchUp = useRunCatchUp()
  const test = useTelegramTest()
  const sendTest = () => test.mutate(undefined, { onSettled: () => void client.invalidateQueries({ queryKey: HEALTH_KEY }) })

  // The banner links here (/settings#system-health).
  const { hash } = useLocation()
  const loaded = Boolean(data)
  useEffect(() => {
    if (hash === "#system-health" && loaded) document.getElementById("system-health")?.scrollIntoView?.({ behavior: "smooth", block: "start" })
  }, [hash, loaded])

  return (
    <Card id="system-health">
      <CardHeader
        title={
          <span className="flex flex-wrap items-center gap-2">
            System health
            {data ? <Badge tone={STATUS_TONE[data.status]}>{STATUS_LABEL[data.status]}</Badge> : null}
          </span>
        }
        subtitle="Whether market data is up to date and Telegram messages are going out. Missed data fills in by itself; this shows how that's going."
      />
      <CardBody className="space-y-3">
        {isLoading ? <p className="text-sm text-slate">Checking…</p> : null}
        {isError ? <p className="text-sm text-ember">Couldn't reach the server for a health check. Is it running?</p> : null}
        {data ? (
          <>
            {data.problems.length > 0 ? (
              <ul className="space-y-2" aria-label="Problems">
                {data.problems.map((problem) => (
                  <li
                    key={problem.message}
                    className={cn("rounded-xl border px-3 py-2 text-sm", problem.level === "error" ? "border-ember/40 bg-ember/5 text-ember" : "border-amber-300 bg-amber-50 text-amber-900")}
                  >
                    {problem.message}
                  </li>
                ))}
              </ul>
            ) : null}

            <div className="grid gap-3 md:grid-cols-2">
              <Row label="Background worker" ok={data.worker.alive}>
                {data.worker.alive === null
                  ? "Can't read the job queue."
                  : data.worker.alive
                    ? `Running (last heartbeat ${when(data.worker.last_heartbeat_at)}).`
                    : `Stopped at ${when(data.worker.last_heartbeat_at)}. Restart the server.`}
              </Row>
              <Row label="Market data" ok={!data.data.index_behind && data.data.behind_sessions === 0 && data.data.missing_price_sessions.length === 0}>
                Latest session {day(data.data.latest_index_session)} · prices to {day(data.data.latest_price_session)} · analysis to {day(data.data.snapshot_on)}
                {data.data.behind_sessions > 0 ? ` (${plural(data.data.behind_sessions, "session")} behind)` : ""}.
              </Row>
              <Row label="Catch-up" ok={data.catch_up.error ? false : data.catch_up.finished_at ? true : null}>
                <p>{catchUpText(data.catch_up)}</p>
                <Button type="button" variant="outline" size="sm" className="mt-2" disabled={catchUp.isPending || data.catch_up.running} onClick={() => catchUp.mutate()}>
                  {catchUp.isSuccess ? "Catch-up queued" : "Run catch-up now"}
                </Button>
              </Row>
              <Row label="Telegram" ok={!data.telegram.configured ? (data.telegram.token_malformed ? false : null) : data.telegram.reachable === false || (data.telegram.last_error_at && (!data.telegram.last_sent_at || data.telegram.last_error_at > data.telegram.last_sent_at)) ? false : data.telegram.reachable}>
                {!data.telegram.configured ? (
                  <p>{data.telegram.token_malformed ? "Off: TELEGRAM_BOT_TOKEN is set but isn't a bot token." : "Off: the server has no TELEGRAM_BOT_TOKEN."}</p>
                ) : (
                  <>
                    <p>
                      {data.telegram.reachable === false
                        ? `Bot can't reach Telegram since ${when(data.telegram.poll_error_at)}: ${data.telegram.poll_error}`
                        : data.telegram.poll_ok_at
                          ? `Bot reached Telegram ${when(data.telegram.poll_ok_at)}.`
                          : "The bot hasn't checked in yet."}
                    </p>
                    {data.telegram.linked ? (
                      <>
                        <p>
                          {data.telegram.last_sent_at ? `Your last message went through ${when(data.telegram.last_sent_at)}.` : "No message sent to you yet."}
                          {data.telegram.last_error_at ? ` Last failure ${when(data.telegram.last_error_at)}: ${data.telegram.last_error}` : ""}
                        </p>
                        <Button type="button" variant="outline" size="sm" className="mt-2" disabled={test.isPending} onClick={sendTest}>
                          <Send className="mr-1 inline h-3.5 w-3.5" aria-hidden="true" />
                          {test.isSuccess ? "Test sent: check Telegram" : "Send test message"}
                        </Button>
                      </>
                    ) : (
                      <p>Your chat isn't connected: use Connect Telegram below.</p>
                    )}
                  </>
                )}
              </Row>
            </div>

            <table className="w-full text-left text-xs text-slate" aria-label="Background jobs">
              <thead>
                <tr className="text-slate/70">
                  <th className="py-1 font-semibold">Job</th>
                  <th className="py-1 font-semibold">Last finished</th>
                  <th className="py-1 font-semibold">Failures (24 h)</th>
                </tr>
              </thead>
              <tbody>
                {data.jobs.map((job) => (
                  <tr key={job.name} className="border-t border-mist/60" title={job.last_error ?? undefined}>
                    <td className="py-1 font-medium text-ink">{job.label}</td>
                    <td className="py-1">{when(job.last_success_at) ?? "—"}</td>
                    <td className={cn("py-1", job.failures ? "font-semibold text-ember" : "")}>{job.failures ?? "—"}</td>
                  </tr>
                ))}
              </tbody>
            </table>

            {[catchUp, test].map((m) => (m.isError ? <p key={String(m === test)} className="text-sm text-ember">{apiErrorMessage(m.error)}</p> : null))}
            <div className="flex items-center justify-between text-xs text-slate/70">
              <span>Checked {when(data.checked_at)}</span>
              <Button type="button" variant="ghost" size="sm" disabled={isFetching} onClick={() => void refetch()}>
                <RefreshCw className={cn("mr-1 inline h-3.5 w-3.5", isFetching && "animate-spin")} aria-hidden="true" />
                Check again
              </Button>
            </div>
          </>
        ) : null}
      </CardBody>
    </Card>
  )
}

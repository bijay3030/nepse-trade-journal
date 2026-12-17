import { Link } from "react-router-dom"

import { useSystemHealth } from "./api"

// App-wide: shown only when something is wrong (data behind, worker stopped, Telegram failing).
export function SystemHealthBanner() {
  const { data } = useSystemHealth()
  if (!data || data.status === "ok" || data.problems.length === 0) return null

  const error = data.status === "error"
  const [first, ...rest] = data.problems
  return (
    <div
      role="status"
      aria-label="System health"
      className={error ? "mt-3 rounded-xl border border-ember/40 bg-ember/5 px-3 py-2 text-sm text-ember" : "mt-3 rounded-xl border border-amber-300 bg-amber-50 px-3 py-2 text-sm text-amber-900"}
    >
      {first.message}
      {rest.length > 0 ? ` (+${rest.length} more)` : ""}{" "}
      <Link to="/settings#system-health" className="font-semibold underline">
        System health
      </Link>
    </div>
  )
}

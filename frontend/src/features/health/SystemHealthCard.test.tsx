import { fireEvent, screen, waitFor } from "@testing-library/react"
import { vi } from "vitest"

import { renderWithClient } from "../../test/renderWithClient"
import type { SystemHealth } from "./api"
import { SystemHealthBanner } from "./SystemHealthBanner"
import { SystemHealthCard } from "./SystemHealthCard"

const { mockGet, mockPost } = vi.hoisted(() => ({ mockGet: vi.fn(), mockPost: vi.fn() }))
vi.mock("../../lib/axios", () => ({ default: { get: mockGet, post: mockPost } }))

const now = new Date().toISOString()
const healthy: SystemHealth = {
  status: "ok",
  checked_at: now,
  problems: [],
  worker: { alive: true, last_heartbeat_at: now },
  data: { latest_price_session: "2026-12-16", latest_index_session: "2026-12-16", snapshot_on: "2026-12-16", behind_sessions: 0, missing_price_sessions: [], index_behind: false, live_feed: "closed" },
  catch_up: { running: false, started_at: now, finished_at: now, error: null, filled: { price_sessions: ["2026-12-15", "2026-12-16"], flow_sessions: [], snapshot_sessions: [] }, remaining: {}, close_sync: false, next_follow_up_at: null },
  jobs: [{ name: "SyncMarketPricesJob", label: "Price sync", last_success_at: now, failures: 0, last_error: null, last_error_at: null }],
  telegram: { configured: true, linked: true, reachable: true, poll_ok_at: now, poll_error: null, poll_error_at: null, last_sent_at: now, last_error: null, last_error_at: null },
}

const broken: SystemHealth = {
  ...healthy,
  status: "error",
  problems: [
    { level: "error", area: "telegram", message: "Telegram can't be reached since 9:59 AM: Errno::ECONNRESET. Alerts aren't going out." },
    { level: "warning", area: "data", message: "Analysis 2 sessions behind; catch-up is running now." },
  ],
  telegram: { ...healthy.telegram, reachable: false, poll_error: "Errno::ECONNRESET", poll_error_at: now },
}

describe("SystemHealthCard", () => {
  beforeEach(() => {
    mockGet.mockReset()
    mockPost.mockReset()
  })

  it("shows each part when everything works", async () => {
    mockGet.mockResolvedValue({ data: healthy })
    renderWithClient(<SystemHealthCard />)

    expect(await screen.findByText("All good")).toBeInTheDocument()
    expect(screen.getByText(/filled in 2 sessions of prices/)).toBeInTheDocument()
    expect(screen.getByText(/Your last message went through/)).toBeInTheDocument()
    expect(screen.getByRole("table", { name: "Background jobs" })).toHaveTextContent("Price sync")
    expect(mockGet).toHaveBeenCalledWith("/system_health")
  })

  it("lists the problems, runs a catch-up and sends a test message", async () => {
    mockGet.mockImplementation((path: string) => Promise.resolve({ data: path === "/system_health" ? broken : {} }))
    mockPost.mockImplementation((path: string) => Promise.resolve({ data: path === "/system_health/catch_up" ? { ...broken, queued: true } : { sent: true } }))
    renderWithClient(<SystemHealthCard />)

    expect(await screen.findByText("Not working")).toBeInTheDocument()
    expect(screen.getByRole("list", { name: "Problems" })).toHaveTextContent("Telegram can't be reached")
    expect(screen.getByText(/Bot can't reach Telegram since/)).toBeInTheDocument()

    fireEvent.click(screen.getByRole("button", { name: "Run catch-up now" }))
    await waitFor(() => expect(mockPost).toHaveBeenCalledWith("/system_health/catch_up"))
    expect(await screen.findByRole("button", { name: "Catch-up queued" })).toBeInTheDocument()

    fireEvent.click(screen.getByRole("button", { name: "Send test message" }))
    await waitFor(() => expect(mockPost).toHaveBeenCalledWith("/telegram/test"))
  })

  it("says when Telegram isn't set up on the server", async () => {
    mockGet.mockResolvedValue({ data: { ...healthy, telegram: { ...healthy.telegram, configured: false, reachable: null } } })
    renderWithClient(<SystemHealthCard />)

    expect(await screen.findByText(/no TELEGRAM_BOT_TOKEN/)).toBeInTheDocument()
    expect(screen.queryByRole("button", { name: "Send test message" })).not.toBeInTheDocument()
  })
})

describe("SystemHealthBanner", () => {
  it("stays hidden when everything works", async () => {
    mockGet.mockResolvedValue({ data: healthy })
    renderWithClient(<SystemHealthBanner />)

    await waitFor(() => expect(mockGet).toHaveBeenCalled())
    expect(screen.queryByRole("status", { name: "System health" })).not.toBeInTheDocument()
  })

  it("shows the first problem and links to Settings", async () => {
    mockGet.mockResolvedValue({ data: broken })
    renderWithClient(<SystemHealthBanner />)

    const banner = await screen.findByRole("status", { name: "System health" })
    expect(banner).toHaveTextContent("Telegram can't be reached since 9:59 AM")
    expect(banner).toHaveTextContent("(+1 more)")
    expect(screen.getByRole("link", { name: "System health" })).toHaveAttribute("href", "/settings#system-health")
  })
})

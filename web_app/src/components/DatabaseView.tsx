import { useCallback, useEffect, useState } from "react";
import { Plus, Search, ChevronLeft, ChevronRight, X } from "lucide-react";
import type { AgentId, DatasetId } from "../types";
import { DATASETS, DATASET_MAP, fmtUsd, statusPillClass } from "../data/config";

interface Props {
  dataset: DatasetId;
  initialStatusFilter: string;
  onSelectDataset: (ds: DatasetId) => void;
  onLaunchAgent: (agentId: AgentId, prompt: string) => void;
  onDataMutated: () => void;
}

export function DatabaseView({
  dataset,
  initialStatusFilter,
  onSelectDataset,
  onLaunchAgent,
  onDataMutated
}: Props) {
  const cfg = DATASET_MAP[dataset];
  const [search, setSearch] = useState("");
  const [statusFilter, setStatusFilter] = useState(initialStatusFilter);
  const [page, setPage] = useState(1);
  const [pages, setPages] = useState(1);
  const [total, setTotal] = useState(0);
  const [items, setItems] = useState<Record<string, unknown>[]>([]);
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const [simOpen, setSimOpen] = useState(false);
  const [simCid, setSimCid] = useState("CUST-1001");
  const [simCp, setSimCp] = useState("Horizon Grain Supply");
  const [simAmt, setSimAmt] = useState("7500");
  const [simSt, setSimSt] = useState("PENDING_SETTLEMENT");
  const [simResult, setSimResult] = useState("");
  const [simBusy, setSimBusy] = useState(false);

  useEffect(() => {
    setStatusFilter(initialStatusFilter);
    setPage(1);
  }, [dataset, initialStatusFilter]);

  const loadData = useCallback(async () => {
    setLoading(true);
    setError(null);
    const qs = new URLSearchParams({ page: String(page), limit: "15" });
    if (search.trim()) qs.set("search", search.trim());
    if (statusFilter) qs.set("status", statusFilter);
    try {
      const data = await fetch(`${cfg.endpoint}?${qs.toString()}`).then((r) => r.json());
      setItems(data.items || []);
      setPages(data.pages || 1);
      setTotal(data.total || 0);
    } catch (err) {
      setError((err as Error).message);
    } finally {
      setLoading(false);
    }
  }, [cfg.endpoint, page, search, statusFilter]);

  useEffect(() => {
    loadData();
  }, [loadData]);

  const submitSimPayment = async () => {
    setSimBusy(true);
    try {
      const res = await fetch("/api/demo/payments", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          customerId: simCid.trim(),
          counterparty: simCp.trim(),
          amountUsd: Number(simAmt) || 7500,
          txType: "B2B_TRANSFER",
          status: simSt,
          note: "Live simulated payment injected from console"
        })
      }).then((r) => r.json());
      if (res.transaction) {
        setSimResult(`Inserted ${res.transaction.transaction_id} (${res.transaction.status}) for ${res.transaction.customer_id}.`);
        onSelectDataset("payments");
        setStatusFilter("");
        setPage(1);
        onDataMutated();
        setTimeout(() => loadData(), 100);
      } else {
        setSimResult(JSON.stringify(res));
      }
    } catch (err) {
      setSimResult("Error: " + (err as Error).message);
    } finally {
      setSimBusy(false);
    }
  };

  return (
    <div className="space-y-6">
      <div className="max-w-[74ch]">
        <h1 className="m-0 text-[26px] sm:text-[32px] font-bold tracking-[-0.025em]" style={{ color: "var(--ink-primary)" }}>
          Live Enterprise Database (5,600+ Records)
        </h1>
        <p className="m-0 mt-2 text-[16px] leading-[1.55]" style={{ color: "var(--ink-secondary)" }}>
          Browse real PostgreSQL tables powering Payments, ERP Inventory &amp; Orders, SME Lending, and Insurance. Any approved agent action or ESB write updates these rows immediately.
        </p>
      </div>

      <div className="surface-card p-6 space-y-5">
        {/* Sub-tabs + Simulate button */}
        <div className="flex items-center justify-between gap-3 flex-wrap">
          <div className="flex flex-wrap gap-2" role="tablist" aria-label="Database Tables">
            {DATASETS.map((d) => {
              const active = d.id === dataset;
              return (
                <button
                  key={d.id}
                  type="button"
                  role="tab"
                  aria-selected={active}
                  onClick={() => {
                    onSelectDataset(d.id);
                    setSearch("");
                    setStatusFilter("");
                    setPage(1);
                  }}
                  className="pressable min-h-[42px] px-4 rounded-full text-[14px] cursor-pointer border"
                  style={{
                    background: active ? "var(--accent)" : "var(--bg-surface)",
                    borderColor: active ? "var(--accent)" : "var(--separator-strong)",
                    color: active ? "var(--accent-ink)" : "var(--ink-secondary)",
                    fontWeight: active ? 600 : 500
                  }}
                >
                  {d.label}
                </button>
              );
            })}
          </div>

          <button
            type="button"
            onClick={() => setSimOpen((v) => !v)}
            className="pressable inline-flex items-center gap-1.5 min-h-[42px] px-4 rounded-xl text-[13.5px] font-semibold cursor-pointer"
            style={{ background: "var(--bg-secondary)", color: "var(--ink-primary)" }}
          >
            <Plus className="w-4 h-4" />
            <span>Simulate Payment</span>
          </button>
        </div>

        {/* Inline Payment Anomaly Simulator */}
        {simOpen && (
          <div className="p-5 rounded-xl space-y-4" style={{ background: "var(--bg-canvas)" }}>
            <div className="flex items-center justify-between gap-2">
              <strong className="text-[16px]" style={{ color: "var(--ink-primary)" }}>
                Inject Live Payment Anomaly
              </strong>
              <button
                type="button"
                onClick={() => setSimOpen(false)}
                className="pressable inline-flex items-center gap-1 text-xs font-semibold px-2.5 py-1.5 rounded-lg cursor-pointer"
                style={{ color: "var(--ink-secondary)" }}
              >
                <X className="w-4 h-4" />
                <span>Close</span>
              </button>
            </div>
            <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-3.5">
              <label className="flex flex-col gap-1.5 text-xs font-semibold" style={{ color: "var(--ink-secondary)" }}>
                Customer ID
                <input
                  type="text"
                  value={simCid}
                  onChange={(e) => setSimCid(e.target.value)}
                  className="min-h-[46px] px-3.5 rounded-xl font-mono-num text-sm border"
                  style={{ background: "var(--bg-input)", borderColor: "var(--separator-strong)", color: "var(--ink-primary)" }}
                />
              </label>
              <label className="flex flex-col gap-1.5 text-xs font-semibold" style={{ color: "var(--ink-secondary)" }}>
                Counterparty
                <input
                  type="text"
                  value={simCp}
                  onChange={(e) => setSimCp(e.target.value)}
                  className="min-h-[46px] px-3.5 rounded-xl text-sm border"
                  style={{ background: "var(--bg-input)", borderColor: "var(--separator-strong)", color: "var(--ink-primary)" }}
                />
              </label>
              <label className="flex flex-col gap-1.5 text-xs font-semibold" style={{ color: "var(--ink-secondary)" }}>
                Amount (USD)
                <input
                  type="number"
                  value={simAmt}
                  onChange={(e) => setSimAmt(e.target.value)}
                  className="min-h-[46px] px-3.5 rounded-xl font-mono-num text-sm border"
                  style={{ background: "var(--bg-input)", borderColor: "var(--separator-strong)", color: "var(--ink-primary)" }}
                />
              </label>
              <label className="flex flex-col gap-1.5 text-xs font-semibold" style={{ color: "var(--ink-secondary)" }}>
                Status
                <select
                  value={simSt}
                  onChange={(e) => setSimSt(e.target.value)}
                  className="min-h-[46px] px-3 rounded-xl font-mono-num text-xs border"
                  style={{ background: "var(--bg-input)", borderColor: "var(--separator-strong)", color: "var(--ink-primary)" }}
                >
                  <option value="PENDING_SETTLEMENT">PENDING_SETTLEMENT</option>
                  <option value="DUPLICATE_SUSPECTED">DUPLICATE_SUSPECTED</option>
                  <option value="CLEARING_TIMEOUT">CLEARING_TIMEOUT</option>
                  <option value="COMPLETED">COMPLETED</option>
                </select>
              </label>
            </div>
            <div className="flex items-center justify-between gap-3 flex-wrap">
              <span className="text-[13px] font-medium" style={{ color: "var(--ok)" }}>
                {simResult}
              </span>
              <button
                type="button"
                disabled={simBusy}
                onClick={submitSimPayment}
                className="pressable min-h-[44px] px-4 rounded-xl text-[14px] font-semibold cursor-pointer disabled:opacity-45"
                style={{ background: "var(--accent)", color: "var(--accent-ink)" }}
              >
                {simBusy ? "Inserting..." : "Insert Transaction"}
              </button>
            </div>
          </div>
        )}

        {/* Search & Filter Toolbar */}
        <form
          onSubmit={(e) => {
            e.preventDefault();
            setPage(1);
            loadData();
          }}
          className="flex flex-wrap items-center gap-3"
        >
          <div className="relative flex-1 min-w-[220px]">
            <Search className="w-4 h-4 absolute left-3.5 top-1/2 -translate-y-1/2 pointer-events-none" style={{ color: "var(--ink-muted)" }} />
            <input
              type="search"
              value={search}
              onChange={(e) => setSearch(e.target.value)}
              placeholder="Search by ID, customer name, hub, SKU, or counterparty..."
              className="w-full min-h-[48px] pl-10 pr-4 rounded-xl text-[15px] border"
              style={{ background: "var(--bg-input)", borderColor: "var(--separator-strong)", color: "var(--ink-primary)" }}
            />
          </div>

          {cfg.statuses.length > 0 && (
            <select
              value={statusFilter}
              onChange={(e) => {
                setStatusFilter(e.target.value);
                setPage(1);
              }}
              aria-label="Filter by status"
              className="min-h-[48px] min-w-[200px] px-3.5 rounded-xl text-[14px] border"
              style={{ background: "var(--bg-input)", borderColor: "var(--separator-strong)", color: "var(--ink-primary)" }}
            >
              {cfg.statuses.map((st) => (
                <option key={st} value={st === "ALL" ? "" : st}>
                  {st === "ALL" ? "All Statuses" : st}
                </option>
              ))}
            </select>
          )}

          <button
            type="submit"
            className="pressable min-h-[48px] px-5 rounded-[14px] text-[15px] font-semibold cursor-pointer"
            style={{ background: "var(--accent)", color: "var(--accent-ink)" }}
          >
            Search
          </button>
        </form>

        {/* Data Table */}
        <div className="overflow-x-auto">
          <table className="w-full border-collapse text-left text-[14px]">
            <thead>
              <tr style={{ borderBottom: "1px solid var(--separator-strong)", color: "var(--ink-muted)" }}>
                {cfg.columns.map((col) => (
                  <th key={col} className="py-3 px-3.5 text-xs font-semibold whitespace-nowrap">
                    {col}
                  </th>
                ))}
              </tr>
            </thead>
            <tbody>
              {loading ? (
                Array.from({ length: 5 }).map((_, idx) => (
                  <tr key={idx} style={{ borderBottom: "1px solid var(--separator)" }}>
                    <td colSpan={cfg.columns.length} className="py-3.5 px-3.5">
                      <div className="skeleton-bar" />
                    </td>
                  </tr>
                ))
              ) : error ? (
                <tr>
                  <td colSpan={cfg.columns.length} className="py-6 px-3.5 text-sm" style={{ color: "var(--err)" }}>
                    Error loading table: {error}
                  </td>
                </tr>
              ) : items.length === 0 ? (
                <tr>
                  <td colSpan={cfg.columns.length} className="py-6 px-3.5 text-sm" style={{ color: "var(--ink-muted)" }}>
                    No matching records found. Try clearing your filter.
                  </td>
                </tr>
              ) : (
                items.map((item, idx) => (
                  <tr
                    key={idx}
                    className="transition-colors hover:bg-black/[0.02] dark:hover:bg-white/[0.02]"
                    style={{ borderBottom: "1px solid var(--separator)" }}
                  >
                    {dataset === "customers" && (
                      <>
                        <td className="py-3 px-3.5 font-mono-num text-xs whitespace-nowrap">{String(item.customer_id)}</td>
                        <td className="py-3 px-3.5">
                          <strong style={{ color: "var(--ink-primary)" }}>{String(item.customer_name)}</strong>
                          <div className="font-mono-num text-[11.5px]" style={{ color: "var(--ink-muted)" }}>
                            {String(item.bank_account_id)}
                          </div>
                        </td>
                        <td className="py-3 px-3.5">{String(item.segment)}</td>
                        <td className="py-3 px-3.5 whitespace-nowrap">{String(item.city)}</td>
                        <td className="py-3 px-3.5 font-mono-num whitespace-nowrap">{fmtUsd(item.balance_usd)}</td>
                        <td className="py-3 px-3.5 font-mono-num whitespace-nowrap">{String(item.current_dsr_percent)}% · {String(item.credit_score)}</td>
                        <td className="py-3 px-3.5">{String(item.primary_store)}</td>
                        <td className="py-3 px-3.5">
                          <button
                            type="button"
                            onClick={() =>
                              onLaunchAgent(
                                "customer360",
                                `Build a consented Customer 360 view for ${item.customer_id} across Banking, Payments, Insurance, and Retail.`
                              )
                            }
                            className="pressable text-xs font-semibold px-2.5 py-1.5 rounded-lg cursor-pointer whitespace-nowrap"
                            style={{ color: "var(--accent)", background: "var(--accent-soft)" }}
                          >
                            360 View
                          </button>
                        </td>
                      </>
                    )}

                    {dataset === "payments" && (
                      <>
                        <td className="py-3 px-3.5 font-mono-num text-xs whitespace-nowrap">{String(item.transaction_id)}</td>
                        <td className="py-3 px-3.5">
                          <span className="font-mono-num text-xs whitespace-nowrap">{String(item.customer_id)}</span>
                          <div className="text-[12px]" style={{ color: "var(--ink-muted)" }}>
                            {String(item.customer_name)}
                          </div>
                        </td>
                        <td className="py-3 px-3.5">{String(item.counterparty)}</td>
                        <td className="py-3 px-3.5 font-mono-num text-xs">{String(item.tx_type)}</td>
                        <td className="py-3 px-3.5 font-mono-num">{fmtUsd(item.amount_usd)}</td>
                        <td className="py-3 px-3.5">
                          <span className={`${statusPillClass(item.status)} font-mono-num text-[11px] font-semibold px-2.5 py-0.5 rounded-full`}>
                            {String(item.status)}
                          </span>
                        </td>
                        <td className="py-3 px-3.5 font-mono-num text-xs">{String(item.erp_po_number || "—")}</td>
                        <td className="py-3 px-3.5">
                          <button
                            type="button"
                            onClick={() =>
                              onLaunchAgent(
                                "payments",
                                `Inspect payment ${item.transaction_id} for ${item.customer_id} and recommend resolution per PAYMENT-REFUND-SOP-2026.`
                              )
                            }
                            className="pressable text-xs font-semibold px-2.5 py-1.5 rounded-lg cursor-pointer whitespace-nowrap"
                            style={{ color: "var(--accent)", background: "var(--accent-soft)" }}
                          >
                            Investigate
                          </button>
                        </td>
                      </>
                    )}

                    {dataset === "inventory" && (
                      <>
                        <td className="py-3 px-3.5 font-mono-num text-xs whitespace-nowrap">{String(item.sku)}</td>
                        <td className="py-3 px-3.5">
                          <strong>{String(item.product_name)}</strong>
                          <div className="text-[12px]" style={{ color: "var(--ink-muted)" }}>
                            {String(item.supplier)}
                          </div>
                        </td>
                        <td className="py-3 px-3.5">{String(item.location_name)}</td>
                        <td className="py-3 px-3.5">{String(item.city)}</td>
                        <td className="py-3 px-3.5 font-mono-num">{String(item.stock_qty)} / {String(item.reorder_point)}</td>
                        <td className="py-3 px-3.5 font-mono-num">{fmtUsd(item.unit_price_usd)}</td>
                        <td className="py-3 px-3.5">
                          <span className={`${statusPillClass(item.status)} font-mono-num text-[11px] font-semibold px-2.5 py-0.5 rounded-full`}>
                            {String(item.status)}
                          </span>
                        </td>
                        <td className="py-3 px-3.5">
                          <button
                            type="button"
                            onClick={() =>
                              onLaunchAgent(
                                "erp",
                                `Inventory for ${item.sku} at ${item.location_name} is ${item.stock_qty} (reorder point ${item.reorder_point}). Check ERP alerts and draft a replenishment PO.`
                              )
                            }
                            className="pressable text-xs font-semibold px-2.5 py-1.5 rounded-lg cursor-pointer whitespace-nowrap"
                            style={{ color: "var(--accent)", background: "var(--accent-soft)" }}
                          >
                            Draft PO
                          </button>
                        </td>
                      </>
                    )}

                    {dataset === "orders" && (
                      <>
                        <td className="py-3 px-3.5 font-mono-num text-xs whitespace-nowrap">{String(item.po_number)}</td>
                        <td className="py-3 px-3.5 font-mono-num text-xs whitespace-nowrap">{String(item.customer_id)}</td>
                        <td className="py-3 px-3.5">{String(item.store_location)}</td>
                        <td className="py-3 px-3.5 font-mono-num text-xs">{String(item.sku)} × {String(item.quantity)}</td>
                        <td className="py-3 px-3.5 font-mono-num">{fmtUsd(item.total_amount_usd)}</td>
                        <td className="py-3 px-3.5">
                          <span className={`${statusPillClass(item.status)} font-mono-num text-[11px] font-semibold px-2.5 py-0.5 rounded-full`}>
                            {String(item.status)}
                          </span>
                        </td>
                        <td className="py-3 px-3.5">
                          <span className={`${statusPillClass(item.payment_status)} font-mono-num text-[11px] font-semibold px-2.5 py-0.5 rounded-full`}>
                            {String(item.payment_status)}
                          </span>
                        </td>
                        <td className="py-3 px-3.5 font-mono-num text-xs">{String(item.source_channel)}</td>
                      </>
                    )}

                    {dataset === "loans" && (
                      <>
                        <td className="py-3 px-3.5 font-mono-num text-xs whitespace-nowrap">{String(item.application_id)}</td>
                        <td className="py-3 px-3.5">
                          <span className="font-mono-num text-xs whitespace-nowrap">{String(item.customer_id)}</span>
                          <div className="text-[12px]" style={{ color: "var(--ink-muted)" }}>
                            {String(item.customer_name)}
                          </div>
                        </td>
                        <td className="py-3 px-3.5 font-mono-num">{fmtUsd(item.requested_amount_usd)}</td>
                        <td className="py-3 px-3.5 font-mono-num">{String(item.tenure_months)}m</td>
                        <td className="py-3 px-3.5 font-mono-num">{String(item.projected_dsr_percent)}%</td>
                        <td className="py-3 px-3.5 font-mono-num">{String(item.credit_score)}</td>
                        <td className="py-3 px-3.5">
                          <span className={`${statusPillClass(item.status)} font-mono-num text-[11px] font-semibold px-2.5 py-0.5 rounded-full`}>
                            {String(item.status)}
                          </span>
                        </td>
                        <td className="py-3 px-3.5">
                          <button
                            type="button"
                            onClick={() =>
                              onLaunchAgent(
                                "lending",
                                `Run SME loan pre-check for ${item.customer_id} application ${item.application_id} under CREDIT-POLICY-2026.`
                              )
                            }
                            className="pressable text-xs font-semibold px-2.5 py-1.5 rounded-lg cursor-pointer whitespace-nowrap"
                            style={{ color: "var(--accent)", background: "var(--accent-soft)" }}
                          >
                            Pre-Check
                          </button>
                        </td>
                      </>
                    )}

                    {dataset === "policies" && (
                      <>
                        <td className="py-3 px-3.5 font-mono-num text-xs whitespace-nowrap">{String(item.policy_id)}</td>
                        <td className="py-3 px-3.5">
                          <span className="font-mono-num text-xs whitespace-nowrap">{String(item.customer_id)}</span>
                          <div className="text-[12px]" style={{ color: "var(--ink-muted)" }}>
                            {String(item.customer_name)}
                          </div>
                        </td>
                        <td className="py-3 px-3.5">{String(item.plan_name)}</td>
                        <td className="py-3 px-3.5 font-mono-num">{fmtUsd(item.sum_assured_usd)}</td>
                        <td className="py-3 px-3.5 font-mono-num">{fmtUsd(item.premium_annual_usd)}</td>
                        <td className="py-3 px-3.5 font-mono-num text-xs">{String(item.open_claims)}</td>
                        <td className="py-3 px-3.5">
                          <span className={`${statusPillClass(item.status)} font-mono-num text-[11px] font-semibold px-2.5 py-0.5 rounded-full`}>
                            {String(item.status)}
                          </span>
                        </td>
                        <td className="py-3 px-3.5">
                          <button
                            type="button"
                            onClick={() =>
                              onLaunchAgent(
                                "customer360",
                                `Review insurance policy ${item.policy_id} and Customer 360 profile for ${item.customer_id}.`
                              )
                            }
                            className="pressable text-xs font-semibold px-2.5 py-1.5 rounded-lg cursor-pointer whitespace-nowrap"
                            style={{ color: "var(--accent)", background: "var(--accent-soft)" }}
                          >
                            Review
                          </button>
                        </td>
                      </>
                    )}
                  </tr>
                ))
              )}
            </tbody>
          </table>
        </div>

        {/* Pagination */}
        <div className="flex items-center justify-between gap-4 pt-2 text-[13px]" style={{ color: "var(--ink-secondary)" }}>
          <span className="tabular-nums">
            Page {page} of {pages} · {total.toLocaleString()} records
          </span>
          <div className="flex items-center gap-2">
            <button
              type="button"
              disabled={page <= 1}
              onClick={() => setPage((p) => Math.max(1, p - 1))}
              className="pressable inline-flex items-center gap-1 min-h-[40px] px-3.5 rounded-xl text-xs font-semibold cursor-pointer disabled:opacity-40"
              style={{ background: "var(--bg-secondary)", color: "var(--ink-primary)" }}
            >
              <ChevronLeft className="w-4 h-4" />
              <span>Previous</span>
            </button>
            <button
              type="button"
              disabled={page >= pages}
              onClick={() => setPage((p) => Math.min(pages, p + 1))}
              className="pressable inline-flex items-center gap-1 min-h-[40px] px-3.5 rounded-xl text-xs font-semibold cursor-pointer disabled:opacity-40"
              style={{ background: "var(--bg-secondary)", color: "var(--ink-primary)" }}
            >
              <span>Next</span>
              <ChevronRight className="w-4 h-4" />
            </button>
          </div>
        </div>
      </div>
    </div>
  );
}

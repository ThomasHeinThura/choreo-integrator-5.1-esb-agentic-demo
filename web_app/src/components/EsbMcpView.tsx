import { useEffect, useState } from "react";
import { ChevronDown, Play, GitCompare, FileCode2 } from "lucide-react";
import type { EsbRoutesResponse, McpToolInfo } from "../types";
import { MCP_DEFAULT_ARGS } from "../data/config";

interface Props {
  mcpTools: McpToolInfo[];
  autoRunXmlTrigger: number;
  onDataMutated: () => void;
}

const XML_FLOUR = `<PurchaseOrder>
  <customerId>CUST-1001</customerId>
  <supplier>Horizon Grain Supply</supplier>
  <store>Central Hub #14</store>
  <sku>SKU-FLR-25</sku>
  <quantity>40</quantity>
  <requestedBy>Legacy-ERP-EDI</requestedBy>
</PurchaseOrder>`;

const XML_COFFEE = `<PurchaseOrder>
  <customerId>CUST-1003</customerId>
  <supplier>Pacific Beverage Group</supplier>
  <store>Metro Store #08</store>
  <sku>SKU-COF-30</sku>
  <quantity>25</quantity>
  <requestedBy>Store-POS-XML</requestedBy>
</PurchaseOrder>`;

export function EsbMcpView({ mcpTools, autoRunXmlTrigger, onDataMutated }: Props) {
  const [xmlText, setXmlText] = useState(XML_FLOUR);
  const [xmlOut, setXmlOut] = useState("// Transformed JSON response & ESB headers will appear here");
  const [xmlBusy, setXmlBusy] = useState(false);

  const [recCid, setRecCid] = useState("CUST-1001");
  const [recTx, setRecTx] = useState("TX-88412");
  const [recPo, setRecPo] = useState("PO-2026-1001");
  const [recNote, setRecNote] = useState("Cleared B2B wire matched with PO");
  const [recOut, setRecOut] = useState("// ESB reconciliation receipt will appear here");
  const [recBusy, setRecBusy] = useState(false);

  const [selectedTool, setSelectedTool] = useState("");
  const [mcpArgs, setMcpArgs] = useState('{"customerId":"CUST-1001"}');
  const [mcpOut, setMcpOut] = useState("// Live MCP JSON-RPC response will appear here");
  const [mcpBusy, setMcpBusy] = useState(false);

  const [routesData, setRoutesData] = useState<EsbRoutesResponse | null>(null);

  useEffect(() => {
    if (mcpTools.length > 0 && !selectedTool) {
      const first = mcpTools[0].name;
      setSelectedTool(first);
      setMcpArgs(MCP_DEFAULT_ARGS[first] || "{}");
    }
  }, [mcpTools, selectedTool]);

  useEffect(() => {
    fetch("/api/esb/routes")
      .then((r) => r.json())
      .then((d: EsbRoutesResponse) => setRoutesData(d))
      .catch(() => {});
  }, []);

  const sendXmlBridge = async () => {
    setXmlBusy(true);
    try {
      const res = await fetch("/api/esb/xml-bridge", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ xml: xmlText })
      }).then((r) => r.json());
      setXmlOut(JSON.stringify(res, null, 2));
      onDataMutated();
    } catch (err) {
      setXmlOut("ESB XML Bridge Error: " + (err as Error).message);
    } finally {
      setXmlBusy(false);
    }
  };

  useEffect(() => {
    if (autoRunXmlTrigger > 0) {
      sendXmlBridge();
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [autoRunXmlTrigger]);

  const runReconcile = async () => {
    setRecBusy(true);
    try {
      const res = await fetch("/api/esb/reconcile", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          customerId: recCid.trim(),
          transactionId: recTx.trim(),
          poNumber: recPo.trim(),
          note: recNote.trim()
        })
      }).then((r) => r.json());
      setRecOut(JSON.stringify(res, null, 2));
      onDataMutated();
    } catch (err) {
      setRecOut("Reconcile error: " + (err as Error).message);
    } finally {
      setRecBusy(false);
    }
  };

  const runMcpTool = async () => {
    if (!selectedTool) return;
    let parsed: Record<string, unknown> = {};
    try {
      parsed = JSON.parse(mcpArgs || "{}");
    } catch (err) {
      setMcpOut("Invalid JSON arguments: " + (err as Error).message);
      return;
    }
    setMcpBusy(true);
    try {
      const res = await fetch("/api/mcp/test-tool", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ toolName: selectedTool, arguments: parsed })
      }).then((r) => r.json());
      setMcpOut(JSON.stringify(res, null, 2));
    } catch (err) {
      setMcpOut("MCP call error: " + (err as Error).message);
    } finally {
      setMcpBusy(false);
    }
  };

  const currentToolMeta = mcpTools.find((t) => t.name === selectedTool);

  return (
    <div className="space-y-6">
      <div className="max-w-[74ch]">
        <h1 className="m-0 text-[26px] sm:text-[32px] font-bold tracking-[-0.025em]" style={{ color: "var(--ink-primary)" }}>
          ESB Mediation &amp; MCP Tool Bus
        </h1>
        <p className="m-0 mt-2 text-[16px] leading-[1.55]" style={{ color: "var(--ink-secondary)" }}>
          Test real Apache Synapse XML-to-JSON transformation, cross-system Payment-to-ERP reconciliation, and direct JSON-RPC calls against all 8 Streamable HTTP MCP tools.
        </p>
      </div>

      {/* Locked 2-Column Grid */}
      <div className="grid grid-cols-1 lg:grid-cols-[minmax(0,1fr)_minmax(0,1fr)] gap-6 items-start">
        {/* Left: XML to JSON Bridge */}
        <div className="surface-card p-6 min-w-0">
          <div className="flex items-center justify-between gap-2 flex-wrap mb-2">
            <h2 className="m-0 text-[20px] font-semibold" style={{ color: "var(--ink-primary)" }}>
              Legacy ERP XML-to-JSON Bridge
            </h2>
            <span className="pill-accent font-mono-num text-xs font-semibold px-2.5 py-1 rounded-full">
              POST /esb/xml/purchase-order
            </span>
          </div>
          <p className="m-0 mb-4 text-[14px]" style={{ color: "var(--ink-secondary)" }}>
            Submit raw legacy XML. The ESB extracts fields with XPath, transforms to JSON via Synapse PayloadFactory, and creates a real PostgreSQL order.
          </p>

          <div className="flex flex-wrap gap-2 mb-3">
            <button
              type="button"
              onClick={() => setXmlText(XML_FLOUR)}
              className="pressable min-h-[38px] px-3.5 rounded-full text-xs font-medium cursor-pointer"
              style={{ background: "var(--bg-secondary)", color: "var(--ink-primary)" }}
            >
              Preset: Bakery Flour (40 Bags)
            </button>
            <button
              type="button"
              onClick={() => setXmlText(XML_COFFEE)}
              className="pressable min-h-[38px] px-3.5 rounded-full text-xs font-medium cursor-pointer"
              style={{ background: "var(--bg-secondary)", color: "var(--ink-primary)" }}
            >
              Preset: Espresso Roast (25 Boxes)
            </button>
          </div>

          <textarea
            value={xmlText}
            onChange={(e) => setXmlText(e.target.value)}
            aria-label="Legacy ERP XML Payload"
            className="w-full min-h-[176px] p-3.5 rounded-xl font-mono-num text-[13px] leading-relaxed border resize-y"
            style={{
              background: "var(--bg-input)",
              borderColor: "var(--separator-strong)",
              color: "var(--ink-primary)"
            }}
          />

          <div className="flex justify-end mt-4">
            <button
              type="button"
              disabled={xmlBusy}
              onClick={sendXmlBridge}
              className="pressable inline-flex items-center gap-2 min-h-[48px] px-5 rounded-[14px] text-[15px] font-semibold cursor-pointer disabled:opacity-45"
              style={{ background: "var(--accent)", color: "var(--accent-ink)" }}
            >
              <FileCode2 className="w-4 h-4" />
              <span>{xmlBusy ? "Mediating via ESB..." : "Transform & Post via ESB"}</span>
            </button>
          </div>

          <pre
            className="mt-4 mb-0 p-4 rounded-xl font-mono-num text-xs leading-relaxed overflow-x-auto max-h-[320px] whitespace-pre-wrap break-words"
            style={{ background: "var(--bg-canvas)", color: "var(--ink-primary)" }}
          >
            {xmlOut}
          </pre>
        </div>

        {/* Right: Reconciliation + MCP Explorer */}
        <div className="flex flex-col gap-6 min-w-0">
          <div className="surface-card p-6 min-w-0">
            <div className="flex items-center justify-between gap-2 flex-wrap mb-2">
              <h2 className="m-0 text-[20px] font-semibold" style={{ color: "var(--ink-primary)" }}>
                Payment &lt;-&gt; ERP Reconciliation
              </h2>
              <span className="pill-ok font-mono-num text-xs font-semibold px-2.5 py-1 rounded-full">
                POST /esb/v1/erp/reconcile
              </span>
            </div>
            <p className="m-0 mb-4 text-[14px]" style={{ color: "var(--ink-secondary)" }}>
              Match a payment ledger transfer against an unpaid purchase order through the ESB to unlock dispatch.
            </p>

            <div className="grid grid-cols-1 sm:grid-cols-2 gap-3.5 mb-4">
              <label className="flex flex-col gap-1.5 text-xs font-semibold" style={{ color: "var(--ink-secondary)" }}>
                Customer ID
                <input
                  type="text"
                  value={recCid}
                  onChange={(e) => setRecCid(e.target.value)}
                  className="min-h-[46px] px-3.5 rounded-xl font-mono-num text-sm border"
                  style={{ background: "var(--bg-input)", borderColor: "var(--separator-strong)", color: "var(--ink-primary)" }}
                />
              </label>
              <label className="flex flex-col gap-1.5 text-xs font-semibold" style={{ color: "var(--ink-secondary)" }}>
                Transaction ID
                <input
                  type="text"
                  value={recTx}
                  onChange={(e) => setRecTx(e.target.value)}
                  className="min-h-[46px] px-3.5 rounded-xl font-mono-num text-sm border"
                  style={{ background: "var(--bg-input)", borderColor: "var(--separator-strong)", color: "var(--ink-primary)" }}
                />
              </label>
              <label className="flex flex-col gap-1.5 text-xs font-semibold" style={{ color: "var(--ink-secondary)" }}>
                Purchase Order
                <input
                  type="text"
                  value={recPo}
                  onChange={(e) => setRecPo(e.target.value)}
                  className="min-h-[46px] px-3.5 rounded-xl font-mono-num text-sm border"
                  style={{ background: "var(--bg-input)", borderColor: "var(--separator-strong)", color: "var(--ink-primary)" }}
                />
              </label>
              <label className="flex flex-col gap-1.5 text-xs font-semibold" style={{ color: "var(--ink-secondary)" }}>
                Note
                <input
                  type="text"
                  value={recNote}
                  onChange={(e) => setRecNote(e.target.value)}
                  className="min-h-[46px] px-3.5 rounded-xl text-sm border"
                  style={{ background: "var(--bg-input)", borderColor: "var(--separator-strong)", color: "var(--ink-primary)" }}
                />
              </label>
            </div>

            <div className="flex justify-end">
              <button
                type="button"
                disabled={recBusy}
                onClick={runReconcile}
                className="pressable inline-flex items-center gap-2 min-h-[48px] px-5 rounded-[14px] text-[15px] font-semibold cursor-pointer disabled:opacity-45"
                style={{ background: "var(--accent)", color: "var(--accent-ink)" }}
              >
                <GitCompare className="w-4 h-4" />
                <span>{recBusy ? "Reconciling..." : "Reconcile via ESB"}</span>
              </button>
            </div>

            <pre
              className="mt-4 mb-0 p-4 rounded-xl font-mono-num text-xs leading-relaxed overflow-x-auto max-h-[220px] whitespace-pre-wrap break-words"
              style={{ background: "var(--bg-canvas)", color: "var(--ink-primary)" }}
            >
              {recOut}
            </pre>
          </div>

          {/* Direct MCP Tool Explorer */}
          <div className="surface-card p-6 min-w-0">
            <div className="flex items-center justify-between gap-2 flex-wrap mb-2">
              <h2 className="m-0 text-[20px] font-semibold" style={{ color: "var(--ink-primary)" }}>
                Direct MCP Tool Explorer
              </h2>
              <span className="pill-neutral font-mono-num text-xs font-semibold px-2.5 py-1 rounded-full">
                :9091/mcp
              </span>
            </div>
            <p className="m-0 mb-4 text-[13.5px]" style={{ color: "var(--ink-secondary)" }}>
              {currentToolMeta?.description || "Invoke any registered Ballerina Streamable HTTP @mcp:Tool directly."}
            </p>

            <div className="grid grid-cols-1 sm:grid-cols-2 gap-3.5 mb-4">
              <label className="flex flex-col gap-1.5 text-xs font-semibold" style={{ color: "var(--ink-secondary)" }}>
                Tool Name
                <select
                  value={selectedTool}
                  onChange={(e) => {
                    const name = e.target.value;
                    setSelectedTool(name);
                    setMcpArgs(MCP_DEFAULT_ARGS[name] || "{}");
                  }}
                  className="min-h-[46px] px-3 rounded-xl font-mono-num text-xs border"
                  style={{ background: "var(--bg-input)", borderColor: "var(--separator-strong)", color: "var(--ink-primary)" }}
                >
                  {mcpTools.map((t) => (
                    <option key={t.name} value={t.name}>
                      {t.name}
                    </option>
                  ))}
                </select>
              </label>

              <label className="flex flex-col gap-1.5 text-xs font-semibold" style={{ color: "var(--ink-secondary)" }}>
                JSON Arguments
                <input
                  type="text"
                  value={mcpArgs}
                  onChange={(e) => setMcpArgs(e.target.value)}
                  className="min-h-[46px] px-3.5 rounded-xl font-mono-num text-xs border"
                  style={{ background: "var(--bg-input)", borderColor: "var(--separator-strong)", color: "var(--ink-primary)" }}
                />
              </label>
            </div>

            <div className="flex justify-end">
              <button
                type="button"
                disabled={mcpBusy}
                onClick={runMcpTool}
                className="pressable inline-flex items-center gap-2 min-h-[46px] px-5 rounded-[14px] text-[14px] font-semibold cursor-pointer disabled:opacity-45"
                style={{ background: "var(--bg-secondary)", color: "var(--ink-primary)" }}
              >
                <Play className="w-4 h-4" />
                <span>{mcpBusy ? "Invoking..." : "Invoke MCP Tool"}</span>
              </button>
            </div>

            <pre
              className="mt-4 mb-0 p-4 rounded-xl font-mono-num text-xs leading-relaxed overflow-x-auto max-h-[220px] whitespace-pre-wrap break-words"
              style={{ background: "var(--bg-canvas)", color: "var(--ink-primary)" }}
            >
              {mcpOut}
            </pre>
          </div>
        </div>
      </div>

      {/* Collapsible 17-Route ESB Catalog */}
      <details className="surface-card p-5 group">
        <summary className="flex items-center justify-between gap-3 cursor-pointer list-none min-h-[40px] font-semibold text-[16px]">
          <span className="flex items-center gap-2" style={{ color: "var(--ink-primary)" }}>
            <ChevronDown className="w-4 h-4 transition-transform group-open:rotate-180" />
            Registered ESB Mediation Routes ({routesData?.routes?.length || 17} Endpoints)
          </span>
          <span
            className={`px-3 py-1 rounded-full text-xs font-semibold ${routesData?.healthy ? "pill-ok" : "pill-warn"}`}
          >
            {routesData ? (routesData.healthy ? `ESB Healthy (${routesData.latencyMs} ms)` : "ESB Offline") : "Checking ESB..."}
          </span>
        </summary>

        <div className="overflow-x-auto mt-4">
          <table className="w-full border-collapse text-left text-[14px]">
            <thead>
              <tr style={{ borderBottom: "1px solid var(--separator-strong)", color: "var(--ink-muted)" }}>
                <th className="py-2.5 px-3 text-xs font-semibold">Method</th>
                <th className="py-2.5 px-3 text-xs font-semibold">ESB Path</th>
                <th className="py-2.5 px-3 text-xs font-semibold">Mediation Pattern</th>
                <th className="py-2.5 px-3 text-xs font-semibold">Downstream Target</th>
              </tr>
            </thead>
            <tbody>
              {(routesData?.routes || []).map((r) => (
                <tr key={`${r.method}-${r.path}`} style={{ borderBottom: "1px solid var(--separator)" }}>
                  <td className="py-3 px-3">
                    <span
                      className={`font-mono-num text-[11px] font-semibold px-2.5 py-0.5 rounded-full ${r.method === "POST" ? "pill-warn" : "pill-ok"}`}
                    >
                      {r.method}
                    </span>
                  </td>
                  <td className="py-3 px-3 font-mono-num text-xs" style={{ color: "var(--ink-primary)" }}>
                    {r.path}
                  </td>
                  <td className="py-3 px-3 text-[13.5px]" style={{ color: "var(--ink-primary)" }}>
                    {r.mediation}
                  </td>
                  <td className="py-3 px-3 text-[13.5px]" style={{ color: "var(--ink-secondary)" }}>
                    {r.target}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </details>
    </div>
  );
}

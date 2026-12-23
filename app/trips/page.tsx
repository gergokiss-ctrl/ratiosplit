"use client";

import { useEffect, useState } from "react";
import { calculateSettlement } from "../../lib/settlement";
import Card from "../components/Card";
import CurrencyPicker from "../components/CurrencyPicker";

const huf = (minor: number) => new Intl.NumberFormat("hu-HU", { style: "currency", currency: "HUF", maximumFractionDigits: 0 }).format(minor / 100);
const today = () => new Date().toLocaleDateString("sv-SE");
const names = (p1: string, p2: string): [string, string][] => [["EQUAL", "50/50"], ["MONTHLY_RATIO", "Monthly ratio"], ["PERSON_1_ONLY", `${p1} only`], ["PERSON_2_ONLY", `${p2} only`], ["CUSTOM_PERCENT", "Custom %"], ["EXCLUDED", "Excluded"]];

function SplitFields({ name, value, p1, p2, percent = 50 }: { name: string; value: string; p1: string; p2: string; percent?: number }) {
  const [type, setType] = useState(value);
  return (
    <>
      <label className="field">{name === "defaultSplit" ? "Default split for new expenses" : "Split"}
        <select name={name} value={type} onChange={(e) => setType(e.target.value)}>{names(p1, p2).map(([v, l]) => <option key={v} value={v}>{l}</option>)}</select>
      </label>
      {type === "CUSTOM_PERCENT" && <label className="field">{p1} share (%)<input name="percent" inputMode="decimal" defaultValue={percent} required /></label>}
    </>
  );
}

export default function TripsPage() {
  const [data, setData] = useState<{ people: any[]; trips: any[]; categories: any[] }>({ people: [], trips: [], categories: [] });
  const [message, setMessage] = useState("");
  const [busy, setBusy] = useState(false);
  const [editing, setEditing] = useState<any>(null);
  const [editTrip, setEditTrip] = useState("");
  const [confirmDelete, setConfirmDelete] = useState(false);
  async function load() {
    const res = await fetch("/api/trips", { cache: "no-store" });
    if (res.ok) setData(await res.json()); else setMessage("Could not load trips.");
  }
  useEffect(() => { load(); }, []);

  async function send(body: Record<string, unknown>) {
    setBusy(true); setMessage("");
    const res = await fetch("/api/trips", { method: "POST", body: JSON.stringify(body) });
    if (!res.ok) setMessage((await res.json().catch(() => ({}))).error ?? "Something went wrong.");
    else await load();
    setBusy(false);
    return res.ok;
  }

  async function submit(e: React.FormEvent<HTMLFormElement>, extra: Record<string, unknown>) {
    e.preventDefault();
    const form = e.currentTarget;
    if (await send({ ...Object.fromEntries(new FormData(form)), ...extra })) { form.reset(); setEditing(null); setEditTrip(""); }
  }

  const [p1, p2] = data.people;
  const total = (list: any[]) => list.reduce((sum, x) => sum + (x.splitType === "EXCLUDED" ? 0 : x.amountHufMinor), 0);

  return (
    <main className="shell">
      <header className="header">
        <h1 className="h-title">Trips</h1>
        <div className="action-row"><a className="btn secondary" href="/stats">Statistics</a><a className="btn secondary" href="/">Back</a></div>
      </header>
      {message && <div className="notice" style={{ marginTop: 14 }}>{message}</div>}
      

      {p1 && p2 && <Card id="new-trip" title="New trip">
        <form className="form" onSubmit={(e) => submit(e, { action: "createTrip" })}>
          <label className="field">Name<input name="name" required /></label>
          <div className="field"><label>Default currency</label><CurrencyPicker value="EUR" /></div>
          <SplitFields name="defaultSplit" value="EQUAL" p1={p1.name} p2={p2.name} />
          <button className="btn" disabled={busy}>Create trip</button>
        </form>
      </Card>}

      {p1 && p2 && [false, true].map((closed) => {
        const list = data.trips.filter((t) => Boolean(t.settledAt) === closed);
        const cards = list.map((trip) => {
        const result = calculateSettlement({
          person1Id: p1.id, person2Id: p2.id, person1RatioBps: 5000, person2RatioBps: 5000,
          // Ratio based expenses carry their own stored share.
          expenses: trip.expenses.map((x: any) => ["MONTHLY_RATIO", "CUSTOM_PERCENT"].includes(x.splitType)
            ? { ...x, splitType: "CUSTOM_PERCENT", customSplits: [{ personId: p1.id, ratioBps: x.person1RatioBps, amountHufMinor: null }] }
            : x),
        });
        const verdict = result.settlementDirection === "NONE" ? "All settled"
          : result.settlementDirection === "PERSON_2_TO_PERSON_1" ? `${p2.name} → ${p1.name}: ${huf(result.settlementAmount)}`
          : `${p1.name} → ${p2.name}: ${huf(result.settlementAmount)}`;
        return (
          <Card key={trip.id} id={`trip-${trip.id}`} title={`${trip.name}${trip.settledAt ? " (closed)" : ""}`}>
            <div className="muted">Default currency: {trip.currency}</div>
            <div className="summary-row"><span>Total</span><strong>{huf(total(trip.expenses))}</strong></div>
            <div className="summary-row"><span>Settlement</span><strong>{verdict}</strong></div>
            <div className="action-row">
              <button className="btn secondary small" disabled={busy} onClick={() => send({ action: "toggleSettled", tripId: trip.id })}>{trip.settledAt ? "Reopen" : "Mark settled and close"}</button>
              <button className="btn secondary small" onClick={() => { setEditTrip(editTrip === trip.id ? "" : trip.id); setConfirmDelete(false); }}>Edit trip</button>
            </div>
            {editTrip === trip.id && (
              <form className="form" onSubmit={(e) => submit(e, { action: "updateTrip", tripId: trip.id })}>
                <label className="field">Name<input name="name" defaultValue={trip.name} required /></label>
                <div className="field"><label>Default currency</label><CurrencyPicker value={trip.currency} /></div>
                <SplitFields name="defaultSplit" value={trip.defaultSplit} percent={trip.person1RatioBps / 100} p1={p1.name} p2={p2.name} />
                <button className="btn" disabled={busy}>Save trip</button>
                <button type="button" className="btn secondary" onClick={() => setEditTrip("")}>Cancel</button>
                <button type="button" className="btn secondary" disabled={busy} onClick={() => { if (confirmDelete) send({ action: "deleteTrip", tripId: trip.id }); else setConfirmDelete(true); }}>
                  {confirmDelete ? `Confirm: delete trip and ${trip.expenses.length} expense(s)` : "Delete trip"}
                </button>
              </form>
            )}
            <div style={{ overflowX: "auto" }}>
              <table>
                <thead><tr><th>Date</th><th>Description</th><th>Amount</th><th>HUF</th><th>Paid by</th><th>Split</th><th>Category</th></tr></thead>
                <tbody>
                  {trip.expenses.map((x: any) => (
                    <tr className={trip.settledAt ? "" : "clickable-row"} key={x.id} onClick={() => { if (!trip.settledAt) setEditing(x); }}>
                      <td>{x.date}</td><td>{x.title}</td><td>{x.currency} {x.amountOriginalMinor / 100}</td><td>{huf(x.amountHufMinor)}</td>
                      <td>{data.people.find((p) => p.id === x.paidByPersonId)?.name}</td>
                      <td><span className="badge">{names(p1.name, p2.name).find(([v]) => v === x.splitType)?.[1]}</span></td>
                      <td>{data.categories.find((c) => c.id === x.categoryId)?.name ?? "-"}</td>
                    </tr>
                  ))}
                  {!trip.expenses.length && <tr><td colSpan={7} className="muted">No expenses recorded for this trip yet.</td></tr>}
                </tbody>
              </table>
            </div>
            {!trip.settledAt && (() => {
              const x = editing?.tripId === trip.id ? editing : null;
              const expenseForm = (
                <form className="form" key={x?.id ?? "new"} onSubmit={(e) => submit(e, { action: "saveExpense", tripId: trip.id, expenseId: x?.id })}>
                  {x && <h3>Edit expense</h3>}
                  <label className="field">Date<input type="date" name="date" defaultValue={x?.date ?? today()} required /></label>
                  <label className="field">Description<input name="title" defaultValue={x?.title} required /></label>
                  <label className="field">Amount<input name="amount" inputMode="decimal" defaultValue={x ? x.amountOriginalMinor / 100 : ""} required /></label>
                  <div className="field"><label>Currency</label><CurrencyPicker value={x?.currency ?? trip.currency} /></div>
                  <label className="field">Rate to HUF (empty = automatic)<input name="rate" inputMode="decimal" /></label>
                  <label className="field">Paid by<select name="paidBy" defaultValue={x?.paidByPersonId}>{data.people.map((p) => <option key={p.id} value={p.id}>{p.name}</option>)}</select></label>
                  <SplitFields name="splitType" value={x?.splitType ?? trip.defaultSplit} percent={x ? x.person1RatioBps / 100 : trip.person1RatioBps / 100} p1={p1.name} p2={p2.name} />
                  <label className="field">Category<select name="categoryId" defaultValue={x?.categoryId ?? ""}><option value="">None</option>{data.categories.map((c) => <option key={c.id} value={c.id}>{c.name}</option>)}</select></label>
                  <button className="btn" disabled={busy}>{x ? "Save changes" : "Add expense"}</button>
                  {x && <button type="button" className="btn secondary" onClick={() => setEditing(null)}>Cancel</button>}
                  {x && <button type="button" className="btn secondary" disabled={busy} onClick={async () => { if (await send({ action: "deleteExpense", tripId: trip.id, expenseId: x.id })) setEditing(null); }}>Delete</button>}
                </form>
              );
              // Editing is always visible; only the add form collapses.
              return x ? expenseForm : <Card id={`add-${trip.id}`} title="Add expense">{expenseForm}</Card>;
            })()}
          </Card>
        );
        });
        if (!closed) return <div key="open">{cards}{!list.length && <p className="muted">No open trips.</p>}</div>;
        return list.length > 0 && <Card key="closed" id="closed-trips" title={`Closed trips (${list.length})`}>{cards}</Card>;
      })}
    </main>
  );
}

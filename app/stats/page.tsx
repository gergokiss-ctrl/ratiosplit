"use client";

import { useEffect, useState } from "react";
import Card from "../components/Card";

const huf = (minor: number) => new Intl.NumberFormat("hu-HU", { style: "currency", currency: "HUF", maximumFractionDigits: 0 }).format(minor / 100);
const today = () => new Date().toLocaleDateString("sv-SE");

export default function StatsPage() {
  const [trips, setTrips] = useState<any[]>([]);
  const [from, setFrom] = useState(`${new Date().getFullYear()}-01-01`);
  const [to, setTo] = useState(today());
  useEffect(() => { fetch("/api/trips", { cache: "no-store" }).then((r) => r.json()).then((d) => setTrips(d.trips ?? [])); }, []);

  const rows = trips.map((trip) => {
    const items = trip.expenses.filter((x: any) => x.splitType !== "EXCLUDED" && x.date >= from && x.date <= to);
    return { id: trip.id, name: trip.name, count: items.length, total: items.reduce((sum: number, x: any) => sum + x.amountHufMinor, 0) };
  }).filter((row) => row.count > 0);

  return (
    <main className="shell">
      <header className="header">
        <h1 className="h-title">Statistics</h1>
        <div className="action-row"><a className="btn secondary" href="/trips">Trips</a><a className="btn secondary" href="/">Back</a></div>
      </header>
      <Card id="stats-travel" title="Travel spending">
        <div className="form">
          <label className="field">From<input type="date" value={from} onChange={(e) => setFrom(e.target.value)} /></label>
          <label className="field">To<input type="date" value={to} onChange={(e) => setTo(e.target.value)} /></label>
        </div>
        <div className="summary-row"><span>Total</span><strong>{huf(rows.reduce((sum, row) => sum + row.total, 0))}</strong></div>
        {rows.map((row) => <div className="summary-row" key={row.id}><span>{row.name} ({row.count})</span><strong>{huf(row.total)}</strong></div>)}
      </Card>
    </main>
  );
}

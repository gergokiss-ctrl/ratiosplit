"use client";

import { useEffect, useState } from "react";

// Collapsible card that remembers its state in this browser.
export default function Card({ id, title, children }: { id: string; title: string; children: React.ReactNode }) {
  const [open, setOpen] = useState(true);
  const key = `rs-card-${id}`;
  useEffect(() => { try { setOpen(localStorage.getItem(key) !== "0"); } catch {} }, [key]);
  function toggle() {
    setOpen(!open);
    try { localStorage.setItem(key, open ? "0" : "1"); } catch {}
  }
  return (
    <section className="card" style={{ marginTop: 16 }}>
      <div className="toolbar">
        <h2 className="panel-title">{title}</h2>
        <button type="button" className="btn secondary small" aria-expanded={open} onClick={toggle}>{open ? "Collapse" : "Expand"}</button>
      </div>
      {open && children}
    </section>
  );
}

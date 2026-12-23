"use client";

import { useState } from "react";

const TOP = ["HUF", "EUR", "USD"];
// Currencies in everyday use. The extra words make country names searchable.
const CODES = "AED ALL AMD ARS AUD AZN BAM BDT BGN BHD BRL CAD CHF CLP CNY COP CRC CUP CVE CZK DKK DOP DZD EGP GBP GEL GHS HKD IDR ILS INR ISK JMD JOD JPY KES KGS KHR KRW KWD KZT LAK LKR MAD MDL MKD MNT MUR MVR MXN MYR NAD NOK NPR NZD OMR PAB PEN PHP PKR PLN PYG QAR RON RSD SAR SCR SEK SGD THB TND TRY TWD TZS UAH UGX UYU UZS VND ZAR".split(" ");
const PLACES: Record<string, string> = { MAD: "Morocco", EGP: "Egypt", TND: "Tunisia", GBP: "United Kingdom England", CHF: "Switzerland", CZK: "Czechia", RSD: "Serbia", BAM: "Bosnia", ALL: "Albania", THB: "Thailand", IDR: "Indonesia Bali", AED: "Emirates Dubai", TZS: "Tanzania Zanzibar", CVE: "Cape Verde", ISK: "Iceland" };

export default function CurrencyPicker({ value }: { value: string }) {
  const [selected, setSelected] = useState(value);
  const [open, setOpen] = useState(false);
  const [query, setQuery] = useState("");
  const names = new Intl.DisplayNames(["en"], { type: "currency" });
  const matches = (code: string) => `${code} ${names.of(code)} ${PLACES[code] ?? ""}`.toLowerCase().includes(query.trim().toLowerCase());
  const top = TOP.filter(matches);
  const rest = CODES.filter(matches);
  const option = (code: string) => (
    <button type="button" key={code} className="btn secondary small" style={{ textAlign: "left", border: 0 }}
      onClick={() => { setSelected(code); setOpen(false); setQuery(""); }}>{code} – {names.of(code)}</button>
  );
  return (
    <div className="field">
      <input type="hidden" name="currency" value={selected} />
      <button type="button" className="btn secondary" style={{ textAlign: "left" }} aria-expanded={open} onClick={() => setOpen(!open)}>{selected} – {names.of(selected)} ▾</button>
      {open && (
        <div style={{ display: "grid", gap: 4, maxHeight: 280, overflowY: "auto" }}>
          <input autoFocus placeholder="Search currency or country" value={query} onChange={(e) => setQuery(e.target.value)}
            onKeyDown={(e) => { if (e.key === "Enter") e.preventDefault(); }} />
          {top.map(option)}
          {top.length > 0 && rest.length > 0 && <hr style={{ width: "100%" }} />}
          {rest.map(option)}
        </div>
      )}
    </div>
  );
}

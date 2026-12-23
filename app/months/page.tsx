"use client";

import { useEffect, useMemo, useState } from "react";

type AnyRecord = Record<string, any>;
type BackupPayload = {
  people?: AnyRecord[];
  months?: AnyRecord[];
  monthlyIncomes?: AnyRecord[];
  expenses?: AnyRecord[];
  ratios?: Record<string, { person1RatioBps: number; person2RatioBps: number }>;
};
type MonthOverview = {
  key: string;
  year: string;
  incomeTotal: number;
  personIncomes: { id: string; name: string; amount: number }[];
  trackedExpenses: number;
  excludedExpenses: number;
  expenseCount: number;
  ratioText: string;
  status: string;
  locked: boolean;
  settled: boolean;
};

const STORAGE_KEY = "rs-months-card-open-v1";

function money(minor: number) {
  return new Intl.NumberFormat("hu-HU", {
    style: "currency",
    currency: "HUF",
    maximumFractionDigits: 0,
  }).format(minor / 100);
}

function monthLabel(key: string) {
  const [year, month] = key.split("-").map(Number);
  if (!year || !month) return key;
  return new Intl.DateTimeFormat("en-US", { year: "numeric", month: "long" }).format(
    new Date(Date.UTC(year, month - 1, 1))
  );
}

function monthKeyFromDate(value: unknown) {
  if (!value) return null;
  const date = new Date(String(value));
  if (Number.isNaN(date.getTime())) return null;
  return `${date.getUTCFullYear()}-${String(date.getUTCMonth() + 1).padStart(2, "0")}`;
}

function explicitMonthKey(value: AnyRecord | undefined) {
  if (!value) return null;
  const direct = value.monthKey ?? value.yearMonth ?? value.key ?? value.month;
  if (typeof direct === "string" && /^\d{4}-\d{2}$/.test(direct)) return direct;
  const numericMonth = value.monthNumber ?? value.monthIndex ?? (typeof value.month === "number" ? value.month : null);
  if (typeof value.year === "number" && typeof numericMonth === "number") {
    return `${value.year}-${String(numericMonth).padStart(2, "0")}`;
  }
  return null;
}

function minorAmount(value: AnyRecord) {
  const direct = value.amountHufMinor ?? value.amountMinor ?? value.amount ?? 0;
  const number = Number(direct);
  return Number.isFinite(number) ? number : 0;
}

function isIncludedIncome(value: AnyRecord) {
  return value.isIncluded !== false && value.included !== false;
}

function monthStatus(month: AnyRecord | undefined) {
  if (!month) return { status: "Open", locked: false, settled: false };
  const locked = Boolean(month.isLocked ?? month.lockedAt ?? month.status === "LOCKED");
  const settled = Boolean(month.isSettled ?? month.settledAt ?? month.status === "SETTLED");
  return {
    status: locked && settled ? "Settled / Locked" : locked ? "Locked" : settled ? "Settled" : "Open",
    locked,
    settled,
  };
}

function loadOpenState() {
  if (typeof window === "undefined") return {} as Record<string, boolean>;
  try {
    const value = window.localStorage.getItem(STORAGE_KEY);
    return value ? JSON.parse(value) : {};
  } catch {
    return {};
  }
}

export default function MonthsOverviewPage() {
  const [payload, setPayload] = useState<BackupPayload | null>(null);
  const [message, setMessage] = useState("");
  const [loading, setLoading] = useState(true);
  const [openMonths, setOpenMonths] = useState<Record<string, boolean>>({});
  const [stateLoaded, setStateLoaded] = useState(false);

  useEffect(() => {
    setOpenMonths(loadOpenState());
    setStateLoaded(true);
  }, []);

  useEffect(() => {
    if (!stateLoaded) return;
    try {
      window.localStorage.setItem(STORAGE_KEY, JSON.stringify(openMonths));
    } catch {}
  }, [openMonths, stateLoaded]);

  async function load() {
    setLoading(true);
    setMessage("");
    try {
      const response = await fetch("/api/backup/json", { cache: "no-store" });
      if (!response.ok) throw new Error("Could not load monthly data.");
      const raw = await response.json();
      const source = raw?.data ?? raw?.backup?.data ?? raw?.backup ?? raw;
      // Income and ratio come from the same endpoints as the main page.
      const keys = [...new Set<string>([...(source?.months ?? []), ...(source?.expenses ?? [])]
        .map((item: AnyRecord) => explicitMonthKey(item))
        .filter((key): key is string => key !== null))];
      const getJson = async (url: string) => {
        const res = await fetch(url, { cache: "no-store" });
        if (!res.ok) throw new Error("Could not load monthly data.");
        return res.json();
      };
      const details = await Promise.all(keys.map(async (key) => {
        const [income, result] = await Promise.all([getJson(`/api/incomes/${key}`), getJson(`/api/settlement/${key}`)]);
        return { key, rows: (income.monthlyIncomes ?? []) as AnyRecord[], ratio: result.effectiveRatio };
      }));

      setPayload({
        people: Array.isArray(source?.people) ? source.people : [],
        months: Array.isArray(source?.months) ? source.months : [],
        monthlyIncomes: details.flatMap((detail) => detail.rows),
        ratios: Object.fromEntries(details.map((detail) => [detail.key, detail.ratio])),
        expenses: Array.isArray(source?.expenses) ? source.expenses : [],
      });
    } catch (error: any) {
      setMessage(error?.message ?? "Could not load monthly data.");
    } finally {
      setLoading(false);
    }
  }

  useEffect(() => { load(); }, []);

  const overview = useMemo<MonthOverview[]>(() => {
    if (!payload) return [];
    const people = payload.people ?? [];
    const months = payload.months ?? [];
    const incomes = payload.monthlyIncomes ?? [];
    const expenses = payload.expenses ?? [];
    const monthById = new Map(months.map((month) => [String(month.id), month]));
    const keys = new Set<string>();

    for (const month of months) {
      const key = explicitMonthKey(month);
      if (key) keys.add(key);
    }
    for (const expense of expenses) {
      const linked = monthById.get(String(expense.monthId ?? ""));
      const key = explicitMonthKey(linked) ?? explicitMonthKey(expense) ?? monthKeyFromDate(expense.date);
      if (key) keys.add(key);
    }
    for (const income of incomes) {
      const linked = monthById.get(String(income.monthId ?? ""));
      const key = explicitMonthKey(linked) ?? explicitMonthKey(income);
      if (key) keys.add(key);
    }

    return [...keys].sort((a, b) => b.localeCompare(a)).map((key) => {
      const month = months.find((item) => explicitMonthKey(item) === key);
      const monthId = month?.id != null ? String(month.id) : null;
      const monthIncomes = incomes.filter((income) =>
        (monthId && String(income.monthId ?? "") === monthId) || explicitMonthKey(income) === key
      );
      const monthExpenses = expenses.filter((expense) =>
        (monthId && String(expense.monthId ?? "") === monthId) ||
        explicitMonthKey(expense) === key || monthKeyFromDate(expense.date) === key
      );
      const activeExpenses = monthExpenses.filter((expense) => !expense.deletedAt);
      const personIncomes = people.map((person) => {
        const amount = monthIncomes
          .filter((income) => String(income.personId ?? income.person?.id ?? "") === String(person.id))
          .filter(isIncludedIncome)
          .reduce((sum, income) => sum + minorAmount(income), 0);
        return { id: String(person.id), name: String(person.name ?? "Person"), amount };
      });
      const incomeTotal = personIncomes.reduce((sum, person) => sum + person.amount, 0);
      const trackedExpenses = activeExpenses
        .filter((expense) => expense.splitType !== "EXCLUDED")
        .reduce((sum, expense) => sum + minorAmount(expense), 0);
      const excludedExpenses = activeExpenses
        .filter((expense) => expense.splitType === "EXCLUDED")
        .reduce((sum, expense) => sum + minorAmount(expense), 0);
      const ratio = payload.ratios?.[key];
      const ratioText = ratio
        ? people.slice(0, 2).map((person, index) => `${person.name} ${((index === 0 ? ratio.person1RatioBps : ratio.person2RatioBps) / 100).toFixed(1)}%`).join(" / ")
        : "No income data";
      const status = monthStatus(month);
      return {
        key,
        year: key.slice(0, 4),
        incomeTotal,
        personIncomes,
        trackedExpenses,
        excludedExpenses,
        expenseCount: activeExpenses.length,
        ratioText,
        ...status,
      };
    }).filter((month) => month.expenseCount > 0 || month.settled || month.locked);
  }, [payload]);

  const years = useMemo(() => {
    const grouped = new Map<string, MonthOverview[]>();
    for (const month of overview) {
      const list = grouped.get(month.year) ?? [];
      list.push(month);
      grouped.set(month.year, list);
    }
    return [...grouped.entries()].sort(([a], [b]) => b.localeCompare(a));
  }, [overview]);

  function isOpen(key: string) {
    return openMonths[key] ?? true;
  }
  function toggleMonth(key: string) {
    setOpenMonths((current) => ({ ...current, [key]: !isOpen(key) }));
  }
  function setMany(keys: string[], open: boolean) {
    setOpenMonths((current) => {
      const next = { ...current };
      keys.forEach((key) => { next[key] = open; });
      return next;
    });
  }

  return (
    <main className="shell">
      <header className="header">
        <div className="logo"><div><h1 className="h-title">Monthly overview</h1></div></div>
        <div className="action-row"><a className="btn secondary" href="/">Back</a><button className="btn secondary" onClick={load}>Refresh</button></div>
      </header>
      {message && <div className="notice" style={{ marginTop: 14 }}>{message}</div>}
      <section className="card" style={{ marginTop: 16 }}>
        <div className="toolbar">
          <div><h2 className="panel-title">Years and months</h2><div className="muted">{loading ? "Loading..." : `${overview.length} month(s) in ${years.length} year(s)`}</div></div>
          <div className="action-row"><button className="btn secondary" onClick={()=>setMany(overview.map(m=>m.key),true)}>Expand all</button><button className="btn secondary" onClick={()=>setMany(overview.map(m=>m.key),false)}>Collapse all</button></div>
        </div>

        <div className="expense-list">
          {years.map(([year, months]) => (
            <section className="card" key={year} style={{ margin: 0, boxShadow: "none" }}>
              <div className="toolbar">
                <div><h2 className="panel-title">{year}</h2><div className="muted">{months.length} month(s)</div></div>
                <div className="action-row"><button className="btn secondary small" onClick={()=>setMany(months.map(m=>m.key),true)}>Expand months</button><button className="btn secondary small" onClick={()=>setMany(months.map(m=>m.key),false)}>Collapse months</button></div>
              </div>
              <div className="expense-list">
                {months.map((month) => {
                  const open = isOpen(month.key);
                  return (
                    <article className="expense-item" key={month.key} style={{ cursor: "default" }}>
                      <div className="expense-item-header">
                        <button type="button" onClick={()=>toggleMonth(month.key)} style={{ border:0, background:"transparent", textAlign:"left", padding:0, flex:1, cursor:"pointer" }}>
                          <div className="expense-title">{monthLabel(month.key)}</div>
                          <div className="expense-meta">{month.key} · {month.status}{!open ? ` · Income ${money(month.incomeTotal)} · Tracked ${money(month.trackedExpenses)}` : ""}</div>
                        </button>
                        <div className="action-row"><a className="btn secondary small" href={`/api/export/${month.key}`}>Export CSV</a><button className="btn secondary small" onClick={()=>toggleMonth(month.key)}>{open ? "Collapse" : "Expand"}</button></div>
                      </div>
                      {open && <div className="review-grid" style={{ marginTop:12 }}>
                        <div className="summary-card"><h3>Income</h3><div className="summary-row"><span>Total</span><strong>{money(month.incomeTotal)}</strong></div>{month.personIncomes.map(p=><div className="summary-row" key={p.id}><span>{p.name}</span><strong>{money(p.amount)}</strong></div>)}<div className="muted" style={{marginTop:8}}>{month.ratioText}</div></div>
                        <div className="summary-card"><h3>Expenses</h3><div className="summary-row"><span>Tracked</span><strong>{money(month.trackedExpenses)}</strong></div><div className="summary-row"><span>Excluded</span><strong>{money(month.excludedExpenses)}</strong></div><div className="summary-row"><span>Entries</span><strong>{month.expenseCount}</strong></div></div>
                        <div className="summary-card"><h3>Status</h3><div className="summary-row"><span>Settled</span><strong>{month.settled?"Yes":"No"}</strong></div><div className="summary-row"><span>Locked</span><strong>{month.locked?"Yes":"No"}</strong></div></div>
                      </div>}
                    </article>
                  );
                })}
              </div>
            </section>
          ))}
          {!loading && !overview.length && <div className="muted">No months with expense data, settled status or locked status were found.</div>}
        </div>
      </section>
    </main>
  );
}


import { NextResponse } from "next/server";
import { prisma } from "@/lib/prisma";
import { getEffectiveIncomes } from "@/lib/incomes";
import { calculateIncomeRatios } from "@/lib/ratios";
import { convertToHufMinor, parseMoneyToMinor, parsePercentToBps, parseRateToMicros } from "@/lib/money";

export const dynamic = "force-dynamic";

const SPLITS = ["MONTHLY_RATIO", "EQUAL", "PERSON_1_ONLY", "PERSON_2_ONLY", "CUSTOM_PERCENT", "EXCLUDED"];
const splitType = (value: unknown) => (SPLITS.includes(String(value)) ? String(value) : "EQUAL");

async function getJson(url: string) {
  const res = await fetch(url, { signal: AbortSignal.timeout(8000) }).catch(() => null);
  return res?.ok ? res.json().catch(() => null) : null;
}

// ECB rates first, then a community feed that covers many more currencies.
async function fetchRate(currency: string, date: string) {
  const past = date < new Date().toISOString().slice(0, 10);
  const code = currency.toLowerCase();
  const ecb = await getJson(`https://api.frankfurter.dev/v1/${past ? date : "latest"}?base=${currency}&symbols=HUF`);
  const rate = ecb?.rates?.HUF
    ?? (await getJson(`https://cdn.jsdelivr.net/npm/@fawazahmed0/currency-api@${past ? date : "latest"}/v1/currencies/${code}.json`))?.[code]?.huf;
  if (!rate) throw new Error("Could not fetch the exchange rate. Please enter it manually.");
  return Number(rate);
}

// Share of person 1 for one expense, stored with the expense.
async function shareFor(type: string, date: string, percent: unknown) {
  if (type === "CUSTOM_PERCENT") return parsePercentToBps(String(percent || 50));
  if (type !== "MONTHLY_RATIO") return 5000;
  const monthKey = date.slice(0, 7);
  const [people, month, incomes] = await Promise.all([
    prisma.person.findMany({ where: { isActive: true }, orderBy: { displayOrder: "asc" }, take: 2 }),
    prisma.month.findUnique({ where: { monthKey } }),
    getEffectiveIncomes(monthKey),
  ]);
  const income = (month?.ratioMode ?? "AUTO_FROM_INCOME") === "AUTO_FROM_INCOME" ? calculateIncomeRatios(people, incomes) : null;
  return income?.person1RatioBps ?? month?.person1RatioBps ?? 5000;
}

export async function GET() {
  const [people, trips, categories] = await Promise.all([
    prisma.person.findMany({ where: { isActive: true }, orderBy: { displayOrder: "asc" }, take: 2 }),
    prisma.trip.findMany({ orderBy: { createdAt: "desc" }, include: { expenses: { orderBy: { date: "desc" } } } }),
    prisma.category.findMany({ orderBy: { name: "asc" } }),
  ]);
  return NextResponse.json({ people, trips, categories });
}

export async function POST(req: Request) {
  try {
    const b = await req.json();
    const currency = String(b.currency || "EUR").trim().toUpperCase();
    if (b.action === "createTrip") {
      const name = String(b.name ?? "").trim();
      if (!name) throw new Error("Please name the trip.");
      await prisma.trip.create({ data: { name, currency, defaultSplit: splitType(b.defaultSplit), person1RatioBps: parsePercentToBps(b.percent || 50) } });
      return NextResponse.json({ ok: true });
    }
    const trip = await prisma.trip.findUniqueOrThrow({ where: { id: String(b.tripId) } });
    if (b.action === "updateTrip") {
      const name = String(b.name ?? "").trim();
      if (!name || !/^[A-Z]{3}$/.test(currency)) throw new Error("Name and currency are required.");
      await prisma.trip.update({ where: { id: trip.id }, data: { name, currency, defaultSplit: splitType(b.defaultSplit), person1RatioBps: parsePercentToBps(b.percent || 50) } });
      return NextResponse.json({ ok: true });
    }
    if (b.action === "deleteTrip") {
      await prisma.trip.delete({ where: { id: trip.id } });
      return NextResponse.json({ ok: true });
    }
    if (b.action === "toggleSettled") {
      await prisma.trip.update({ where: { id: trip.id }, data: { settledAt: trip.settledAt ? null : new Date() } });
      return NextResponse.json({ ok: true });
    }
    if (trip.settledAt) throw new Error("This trip is closed.");
    if (b.action === "deleteExpense") {
      await prisma.tripExpense.deleteMany({ where: { id: String(b.expenseId), tripId: trip.id } });
    } else if (b.action === "saveExpense") {
      const date = String(b.date);
      const title = String(b.title ?? "").trim();
      if (!/^\d{4}-\d{2}-\d{2}$/.test(date) || !title) throw new Error("Date and title are required.");
      const amountOriginalMinor = parseMoneyToMinor(b.amount);
      if (amountOriginalMinor <= 0) throw new Error("Enter a positive amount.");
      if (!/^[A-Z]{3}$/.test(currency)) throw new Error("Invalid currency code.");
      const type = splitType(b.splitType);
      const old = b.expenseId ? await prisma.tripExpense.findFirstOrThrow({ where: { id: String(b.expenseId), tripId: trip.id } }) : null;
      // An edit keeps the stored rate and share unless what they depend on has changed.
      const rateMicros = !b.rate && old && old.currency === currency && old.date === date
        ? old.rateMicros
        : parseRateToMicros(currency === "HUF" ? 1 : b.rate || await fetchRate(currency, date));
      const person1RatioBps = old && type === "MONTHLY_RATIO" && old.splitType === type && old.date === date
        ? old.person1RatioBps
        : await shareFor(type, date, b.percent);
      if (rateMicros > 2_000_000_000) throw new Error("Exchange rate is too large.");
      const data = {
        tripId: trip.id, date, title, currency, amountOriginalMinor, rateMicros, person1RatioBps,
        amountHufMinor: convertToHufMinor(amountOriginalMinor, rateMicros),
        paidByPersonId: String(b.paidBy), splitType: type, categoryId: String(b.categoryId || "") || null,
      };
      if (old) await prisma.tripExpense.update({ where: { id: old.id }, data });
      else await prisma.tripExpense.create({ data });
    } else throw new Error("Unknown action.");
    return NextResponse.json({ ok: true });
  } catch (e: any) {
    return NextResponse.json({ error: e.message ?? "Something went wrong." }, { status: 400 });
  }
}

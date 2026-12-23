import { NextResponse } from "next/server";
import { MonthStatus } from "@prisma/client";
import { prisma } from "@/lib/prisma";
import { getEffectiveIncomes, materializeIncomes } from "@/lib/incomes";
import { parsePercentToBps } from "@/lib/money";

function isStatusOrSettlementOnly(body: any) {
  const keys = Object.keys(body ?? {});
  return keys.length > 0 && keys.every((key) => key === "status" || key === "settled");
}

async function validateMonthCanBeLocked(monthKey: string) {
  const rows = await getEffectiveIncomes(monthKey);
  const missing = rows
    .filter((row) => row.isIncluded && row.amountHufMinor === null)
    .map((row) => `${row.person.name}: ${row.incomeSource.name}`);
  if (missing.length > 0) return `Cannot lock this month. Missing income values: ${missing.join(", ")}.`;
  return null;
}

export async function GET(_req: Request, ctx: { params: Promise<{ monthKey: string }> }) {
  const { monthKey } = await ctx.params;
  const month = await prisma.month.findUnique({ where: { monthKey } });

  // A missing month is represented virtually. Reading it must not create a database row.
  if (!month) {
    return NextResponse.json({
      id: monthKey,
      monthKey,
      status: "OPEN",
      settledAt: null,
      person1RatioBps: null,
      ratioMode: "AUTO_FROM_INCOME",
      createdAt: null,
      updatedAt: null,
      isVirtual: true,
    });
  }

  return NextResponse.json(month);
}

export async function PATCH(req: Request, ctx: { params: Promise<{ monthKey: string }> }) {
  try {
    const { monthKey } = await ctx.params;
    const body = await req.json();
    const existing = await prisma.month.upsert({ where: { monthKey }, update: {}, create: { monthKey } });

    if (existing.status === "LOCKED" && !isStatusOrSettlementOnly(body)) {
      return NextResponse.json({ error: "This month is locked. Unlock it before editing ratio settings." }, { status: 423 });
    }

    const data: any = {};
    if (body.status !== undefined) {
      if (body.status !== "OPEN" && body.status !== "LOCKED") {
        return NextResponse.json({ error: "Invalid month status." }, { status: 400 });
      }
      if (body.status === "LOCKED") {
        const validationError = await validateMonthCanBeLocked(monthKey);
        if (validationError) return NextResponse.json({ error: validationError }, { status: 400 });
      }
      data.status = body.status as MonthStatus;
    }

    if (body.settled !== undefined) data.settledAt = body.settled ? new Date() : null;

    if (body.person1Percent !== undefined && body.person1Percent !== "") {
      const person1RatioBps = parsePercentToBps(body.person1Percent);
      data.person1RatioBps = person1RatioBps;
      data.person2RatioBps = 10_000 - person1RatioBps;
    }
    if (body.ratioMode === "AUTO_FROM_INCOME" || body.ratioMode === "MANUAL") data.ratioMode = body.ratioMode;

    // Snapshot default incomes before the month gets frozen.
    if (data.status === "LOCKED" || data.settledAt) await materializeIncomes(monthKey);

    const month = await prisma.month.update({ where: { monthKey }, data });
    return NextResponse.json(month);
  } catch (e: any) {
    return NextResponse.json({ error: e.message ?? "Something went wrong." }, { status: 400 });
  }
}

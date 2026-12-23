import { NextResponse } from "next/server";
import { prisma } from "@/lib/prisma";
import { calculateIncomeRatios } from "@/lib/ratios";
import { getEffectiveIncomes } from "@/lib/incomes";
import { calculateSettlement } from "@/lib/settlement";

export async function GET(_req: Request, ctx: { params: Promise<{ monthKey: string }> }) {
  const { monthKey } = await ctx.params;
  const [people, month] = await Promise.all([
    prisma.person.findMany({ where: { isActive: true }, orderBy: { displayOrder: "asc" }, take: 2 }),
    prisma.month.findUnique({ where: { monthKey } }),
  ]);
  if (people.length < 2) return NextResponse.json({ settlement: null, error: "Two active people are not configured." }, { status: 400 });

  const [expenses, monthlyIncomes] = await Promise.all([
    prisma.expense.findMany({ where: { monthKey, deletedAt: null }, include: { customSplits: true } }),
    getEffectiveIncomes(monthKey),
  ]);

  const incomeRatio = calculateIncomeRatios(people, monthlyIncomes);
  const shouldUseIncome = (month?.ratioMode ?? "AUTO_FROM_INCOME") === "AUTO_FROM_INCOME" && incomeRatio !== null;
  const person1RatioBps = shouldUseIncome ? incomeRatio!.person1RatioBps : (month?.person1RatioBps ?? 5000);
  const person2RatioBps = shouldUseIncome ? incomeRatio!.person2RatioBps : (month?.person2RatioBps ?? 5000);

  const settlement = calculateSettlement({ person1Id: people[0].id, person2Id: people[1].id, person1RatioBps, person2RatioBps, expenses });
  return NextResponse.json({ settlement, month, people, effectiveRatio: { person1RatioBps, person2RatioBps, source: shouldUseIncome ? "income" : "manual_or_default", income: incomeRatio } });
}

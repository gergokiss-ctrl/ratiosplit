import { prisma } from "@/lib/prisma";

// MonthlyIncome.monthKey is a foreign key to Month.id, so the two must match.
export async function ensureMonth(monthKey: string) {
  const existing = await prisma.month.findUnique({ where: { monthKey } });
  if (!existing) return prisma.month.create({ data: { id: monthKey, monthKey } });
  if (existing.id !== monthKey) return prisma.month.update({ where: { monthKey }, data: { id: monthKey } });
  return existing;
}

// Saved rows, plus a virtual row for every enabled recurring source without one.
// Locked or settled months are frozen: only their saved rows count.
export async function getEffectiveIncomes(monthKey: string) {
  const [month, rows, sources] = await Promise.all([
    prisma.month.findUnique({ where: { monthKey } }),
    prisma.monthlyIncome.findMany({ where: { monthKey }, include: { incomeSource: true, person: true } }),
    prisma.incomeSource.findMany({ where: { isEnabled: true, archivedAt: null, isOneTime: false, person: { isActive: true } }, include: { person: true } }),
  ]);
  const frozen = month?.status === "LOCKED" || Boolean(month?.settledAt);
  const saved = new Set(rows.map((row) => row.incomeSourceId));
  const virtualRows = frozen ? [] : sources.filter((s) => !saved.has(s.id)).map((s) => ({
    id: `virtual:${monthKey}:${s.id}`, monthKey, personId: s.personId, incomeSourceId: s.id,
    amountHufMinor: s.defaultAmountHufMinor, isIncluded: true,
    createdAt: s.createdAt, updatedAt: s.createdAt, person: s.person, incomeSource: s, isVirtual: true,
  }));
  return [...rows, ...virtualRows];
}

// Persist the virtual rows, so later changes to defaults cannot rewrite a closed month.
export async function materializeIncomes(monthKey: string) {
  const rows = await getEffectiveIncomes(monthKey);
  await ensureMonth(monthKey);
  for (const row of rows) {
    if (!("isVirtual" in row)) continue;
    const { personId, incomeSourceId, amountHufMinor, isIncluded } = row;
    await prisma.monthlyIncome.upsert({
      where: { monthKey_incomeSourceId: { monthKey, incomeSourceId } },
      update: {},
      create: { monthKey, personId, incomeSourceId, amountHufMinor, isIncluded },
    });
  }
}

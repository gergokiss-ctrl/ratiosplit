export function calculateIncomeRatios(people: any[], monthlyIncomes: any[]) {
  const totalsByPerson: Record<string, number> = {};
  for (const person of people) totalsByPerson[person.id] = 0;
  for (const income of monthlyIncomes) {
    if (income.isIncluded) totalsByPerson[income.personId] = (totalsByPerson[income.personId] ?? 0) + (income.amountHufMinor ?? 0);
  }
  const total = Object.values(totalsByPerson).reduce((a, b) => a + b, 0);
  if (people.length < 2 || total <= 0) return null;
  const p1 = Math.round((totalsByPerson[people[0].id] * 10000) / total);
  return { person1RatioBps: p1, person2RatioBps: 10000 - p1, totalsByPerson, total };
}

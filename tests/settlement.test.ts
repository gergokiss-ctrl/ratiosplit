import { test } from "node:test";
import assert from "node:assert/strict";
import { calculateIncomeRatios } from "../lib/ratios";
import { calculateSettlement, type SettlementExpense } from "../lib/settlement";

const people = [{ id: "a" }, { id: "b" }];
const income = (personId: string, amountHufMinor: number | null, isIncluded = true) => ({ personId, amountHufMinor, isIncluded });
const expense = (amountHufMinor: number, splitType: SettlementExpense["splitType"], paidByPersonId = "a", customBps?: number): SettlementExpense => ({
  id: "x", amountHufMinor, splitType, paidByPersonId,
  customSplits: customBps === undefined ? [] : [{ personId: "a", ratioBps: customBps, amountHufMinor: null }],
});
const settle = (...expenses: SettlementExpense[]) =>
  calculateSettlement({ person1Id: "a", person2Id: "b", person1RatioBps: 6000, person2RatioBps: 4000, expenses });

test("arany a jovedelmekbol, a kihagyott tetel nem szamit", () => {
  const r = calculateIncomeRatios(people, [income("a", 600), income("b", 400), income("b", 999, false)]);
  assert.equal(r?.person1RatioBps, 6000);
  assert.equal(r?.person2RatioBps, 4000);
});

test("jovedelem nelkul nincs arany", () => {
  assert.equal(calculateIncomeRatios(people, [income("a", null)]), null);
});

test("minden felosztasi mod", () => {
  const cases: [SettlementExpense["splitType"], number, number | undefined][] = [
    ["MONTHLY_RATIO", 400, undefined], ["EQUAL", 500, undefined], ["PERSON_1_ONLY", 0, undefined],
    ["PERSON_2_ONLY", 1000, undefined], ["CUSTOM_PERCENT", 750, 2500], ["EXCLUDED", 0, undefined],
  ];
  for (const [type, owedToA, bps] of cases) assert.equal(settle(expense(1000, type, "a", bps)).balance1, owedToA, type);
});

test("az utalas iranya es osszege", () => {
  const r = settle(expense(1000, "EQUAL", "a"), expense(3000, "EQUAL", "b"));
  assert.equal(r.settlementDirection, "PERSON_1_TO_PERSON_2");
  assert.equal(r.settlementAmount, 1000);
  assert.equal(settle().settlementDirection, "NONE");
});

test("kerekitesnel nem vesz el penz", () => {
  const r = settle(expense(101, "EQUAL"), expense(333, "MONTHLY_RATIO", "b"));
  assert.equal(r.owed1 + r.owed2, 434);
  assert.equal(r.balance1 + r.balance2, 0);
});

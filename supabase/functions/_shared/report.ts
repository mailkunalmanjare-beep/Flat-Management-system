// Port of report/ and expense/ (P1-RPT-03/04, P1-EXP-01..03). One query feeds the screen, the Excel file and the PDF, so they always match.
import type { Hono } from "npm:hono@4.13.27";
import { addMonths, dmy, isDate, monthOf, today } from "./dates.ts";
import { db, type Sql, tx } from "./db.ts";
import { admin, body, type C, type Env, fail, fileResponse, found, id, invalid, isUuid, none, notFound, type Tenant, trim } from "./http.ts";
import { num, paise, rs, rupees } from "./money.ts";
import { buildPdf } from "./pdf.ts";
import { brand, logoBytes } from "./platform.ts";
import { flatInfo, requireProperty } from "./property.ts";
import { date, dec, need, obj, oneOf, type Out, str, uuid } from "./valid.ts";
import { writeXlsx, XLSX } from "./xlsx.ts";

type Ask = { org: string; from: string; to: string; property: string | null; flat: string | null };
type Def = { title: string; columns: string[]; money: number[]; rows: (a: Ask) => any };
const flatNo = (column: string) => db`(select coalesce(b.name || '-', '') || f.number from flats f left join blocks b on b.id = f.block_id where f.id = ${db(column)})`;
const of = (column: string, property: string | null) => property ? db`and ${db(column)} = ${property}` : db``;
const PAID_ON = db`(p.paid_at at time zone 'Asia/Kolkata')::date`, SIGNED = db`case when p.type = 'REVERSAL' then -p.amount else p.amount end`;

const REPORTS: Record<string, Def> = {
  collection: {
    title: "Monthly collection",
    columns: ["Date", "Receipt", "Flat", "Paid by", "Mode", "Amount"],
    money: [5],
    rows: (a) => db`select ${PAID_ON}, p.receipt_no, ${flatNo("p.flat_id")}, o.name, p.mode, ${SIGNED}
      from payments p join flats f on f.id = p.flat_id left join occupants o on o.id = p.occupant_id
      where p.org_id = ${a.org} and p.type in ('INVOICE','REVERSAL') and p.invoice_id is not null and ${PAID_ON} between ${a.from} and ${a.to}
        ${of("f.property_id", a.property)} order by p.paid_at, p.created_at`,
  },
  dues: {
    title: "Dues and defaulters",
    columns: ["Flat", "Occupant", "Phone", "Invoice", "Due date", "Days late", "Balance"],
    money: [6],
    rows: (a) => db`select ${flatNo("i.flat_id")}, o.name, o.phone, i.invoice_no, i.due_date, greatest(0, ${today()}::date - i.due_date), i.total - i.amount_paid
      from invoices i join flats f on f.id = i.flat_id left join occupants o on o.id = i.occupant_id
      where i.org_id = ${a.org} and i.status in ('UNPAID','PARTIAL','OVERDUE') and i.due_date <= ${a.to} ${of("f.property_id", a.property)} order by i.due_date, 1`,
  },
  expenses: {
    title: "Expenses by category",
    columns: ["Category", "Entries", "Amount"],
    money: [2],
    rows: (a) => db`select e.category, count(*), sum(e.amount) from expenses e
      where e.org_id = ${a.org} and e.deleted_at is null and e.expense_date between ${a.from} and ${a.to} ${of("e.property_id", a.property)}
      group by e.category order by 3 desc`,
  },
  "income-expense": {
    title: "Income vs expense",
    columns: ["Month", "Collected", "Expenses", "Net"],
    money: [1, 2, 3],
    rows: (a) => db`
      with m as (select to_char(d, 'YYYY-MM') as month from generate_series(date_trunc('month', ${a.from}::date), ${a.to}::date, interval '1 month') d),
      inc as (select to_char(p.paid_at at time zone 'Asia/Kolkata', 'YYYY-MM') as month, sum(${SIGNED}) as amt from payments p join flats f on f.id = p.flat_id
        where p.org_id = ${a.org} and p.type in ('INVOICE','REVERSAL') and p.invoice_id is not null ${of("f.property_id", a.property)} group by 1),
      exp as (select to_char(e.expense_date, 'YYYY-MM') as month, sum(e.amount) as amt from expenses e
        where e.org_id = ${a.org} and e.deleted_at is null ${of("e.property_id", a.property)} group by 1)
      select m.month, coalesce(inc.amt, 0), coalesce(exp.amt, 0), coalesce(inc.amt, 0) - coalesce(exp.amt, 0)
      from m left join inc using (month) left join exp using (month) order by m.month`,
  },
  ledger: {
    title: "Flat ledger",
    columns: ["Date", "Entry", "Reference", "Charged", "Paid", "Balance"],
    money: [3, 4, 5],
    rows: (a) => db`select d, what, ref, debit, credit, sum(debit - credit) over (order by d, seq, ref, what rows unbounded preceding) from (
        select i.issue_date as d, 0 as seq, 'Invoice' as what, i.invoice_no as ref, i.total as debit, 0::numeric as credit
        from invoices i where i.org_id = ${a.org} and i.flat_id = ${a.flat} and i.status <> 'CANCELLED'
        union all
        select ${PAID_ON}, 1, case p.type when 'REVERSAL' then 'Reversal' else 'Payment · ' || p.mode end, coalesce(p.receipt_no, p.reference, ''),
          case when p.type = 'REVERSAL' then p.amount else 0 end, case when p.type = 'REVERSAL' then 0 else p.amount end
        from payments p where p.org_id = ${a.org} and p.flat_id = ${a.flat} and p.invoice_id is not null and p.type in ('INVOICE','REVERSAL')
      ) x where d between ${a.from} and ${a.to} order by d, seq, ref, what`,
  },
};
type Value = string | number | null;
/** Money cells are paise here. */
type Report = { title: string; columns: string[]; money: number[]; rows: Value[][]; total: Value[] | null };

async function run(name: string, a: Ask): Promise<Report> {
  const def = Object.hasOwn(REPORTS, name) ? REPORTS[name] : notFound("Report");
  const limit = addMonths(monthOf(a.from), 60) + a.from.slice(7);
  if (a.from > a.to || a.to > limit) invalid("Pick a date range of up to 5 years", "from");
  if (a.property) await requireProperty(a.org, a.property);
  let title = def.title;
  if (name === "ledger") title += " · " + (await flatInfo(a.org, a.flat ?? invalid("Choose a flat", "flatId"))).label;
  const rows: Value[][] = (await def.rows(a).values()).map((r: any[]) => r.map((v, i) => def.money.includes(i) ? paise(v) : v));
  // the ledger has a running balance instead of a total
  const total = name === "ledger" || !rows.length ? null
    : def.columns.map((_, i) => i === 0 ? "Total" : def.money.includes(i) ? rows.reduce((s, r) => s + (r[i] as number), 0) : "");
  return { title, columns: def.columns, money: def.money, rows, total };
}
async function report(c: C): Promise<Response> {
  const t = admin(c), name = c.req.param("name")!, q = (k: string) => c.req.query(k) || null;
  const day = (k: string) => isDate(q(k) ?? "") ? q(k)! : invalid("This value is not valid", k);
  const ref = (k: string) => q(k) === null || isUuid(q(k)) ? q(k) : invalid("This value is not valid", k);
  const a = { org: t.orgId, from: day("from"), to: day("to"), property: ref("propertyId"), flat: ref("flatId") };
  const r = await run(name, a), period = dmy(a.from) + " – " + dmy(a.to), file = `${name}-${a.from}-${a.to}`;
  const all = r.total ? [...r.rows, r.total] : r.rows, isMoney = (i: number, v: Value) => r.money.includes(i) && typeof v === "number";
  if (q("format") === "xlsx") {
    const cell = (v: Value, i: number) => isMoney(i, v) ? { money: num(v as number) } : typeof v === "string" && isDate(v) ? { date: v } : v;
    const sheet = r.title.replace(/[\\/?*[\]:]/g, " ").slice(0, 31);
    const bytes = writeXlsx(sheet, [[r.title + " · " + period], [], r.columns.map((bold) => ({ bold })), ...all.map((x) => x.map(cell))]);
    return fileResponse(bytes, XLSX, file + ".xlsx", "attachment");
  }
  if (q("format") === "pdf") {
    const b = await brand(t.orgId), logo = await logoBytes(b, t.orgId);
    const text = (v: Value, i: number) => isMoney(i, v) ? rs(v as number) : typeof v === "string" && isDate(v) ? dmy(v) : String(v ?? "");
    const rows = all.map((x) => x.map(text));
    if (r.total) rows.at(-1)![0] = "=Total";
    const bytes = await buildPdf((p) => p.title(b.name).heading(r.title).small(period).table(r.columns, rows, r.columns.map(() => 1), r.money), logo);
    return fileResponse(bytes, "application/pdf", file + ".pdf", "attachment");
  }
  return c.json({ title: r.title, columns: r.columns, rows: r.rows.map((x) => x.map((v, i) => isMoney(i, v) ? num(v as number) : v)), moneyColumns: r.money });
}

// --- expenses: lists, filters and totals are read by the app itself ---------------------------------------------
const EXPENSE = obj({
  propertyId: need(uuid),
  category: need(oneOf("REPAIR|ELECTRICITY|WATER|SALARY|TAX|CLEANING|SECURITY|OTHER")),
  amount: need(dec(0.01, 100_000_000)),
  expenseDate: need(date()),
  vendorName: str({ max: 120 }),
  note: str({ max: 500 }),
  billKey: str({ max: 300 }),
});
async function fields(sql: Sql, t: Tenant, r: Out<typeof EXPENSE>) {
  await requireProperty(t.orgId, r.propertyId, sql);
  const billKey = trim(r.billKey);
  if (r.expenseDate > today()) invalid("Expense date cannot be in the future", "expenseDate");
  if (billKey && (!billKey.startsWith(`expenses/${t.orgId}/`) || billKey.includes(".."))) fail(400, "INVALID_FILE_KEY", "Upload the bill again", "billKey");
  return { ...r, amount: rupees(paise(r.amount)), vendorName: trim(r.vendorName), note: trim(r.note), billKey };
}
const change = async (sql: Sql, t: Tenant, expenseId: string, set: Record<string, unknown>) =>
  found((await sql`update expenses set ${sql(set)} where id = ${expenseId} and org_id = ${t.orgId} and deleted_at is null returning id`)[0], "Expense");

export function reportRoutes(app: Hono<Env>) {
  app.get("/reports/:name", report);
  app.post("/expenses", async (c) => {
    const t = admin(c), r = await body(c, EXPENSE);
    const [e] = await tx(t.userId, async (sql) => sql`insert into expenses ${sql({ orgId: t.orgId, createdBy: t.userId, ...await fields(sql, t, r) })} returning id`);
    return c.json({ id: e.id }, 201);
  });
  app.put("/expenses/:id", async (c) => {
    const t = admin(c), r = await body(c, EXPENSE);
    await tx(t.userId, async (sql) => change(sql, t, id(c), await fields(sql, t, r)));
    return none(c);
  });
  app.delete("/expenses/:id", async (c) => {
    const t = admin(c);
    await tx(t.userId, (sql) => change(sql, t, id(c), { deletedAt: new Date() }));
    return none(c);
  });
}

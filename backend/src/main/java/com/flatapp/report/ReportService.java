package com.flatapp.report;

import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.math.BigDecimal;
import java.sql.Date;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import org.apache.poi.ss.usermodel.Row;
import org.apache.poi.xssf.usermodel.XSSFWorkbook;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import com.flatapp.common.ApiException;
import com.flatapp.common.Money;
import com.flatapp.common.Pdf;
import com.flatapp.platform.OrganizationService;
import com.flatapp.property.PropertyService;

/**
 * P1-RPT-03/04: five reports, each one SQL query scoped to the org, shown on screen (JSON) or exported to Excel/PDF.
 * One query feeds all three formats, so the screen and the files always match.
 */
@Service
public class ReportService {

	public record Report(String title, List<String> columns, List<List<Object>> rows, int[] moneyColumns) {
	}

	/** :org, :from, :to, :property (nullable), :flat (ledger only). Money columns are numeric(12,2). */
	private record Def(String title, String sql, List<String> columns, int... money) {
	}

	private static final String FLAT = "(select coalesce(b.name || '-', '') || f.number from flats f left join blocks b on b.id = f.block_id where f.id = %s)";

	private static final Map<String, Def> REPORTS = Map.of(
			"collection", new Def("Monthly collection", """
					select (p.paid_at at time zone 'Asia/Kolkata')::date, p.receipt_no, %s, o.name, p.mode,
					       case when p.type = 'REVERSAL' then -p.amount else p.amount end
					from payments p join flats f on f.id = p.flat_id left join occupants o on o.id = p.occupant_id
					where p.org_id = :org and p.type in ('INVOICE','REVERSAL') and p.invoice_id is not null
					  and (p.paid_at at time zone 'Asia/Kolkata')::date between :from and :to
					  and (cast(:property as uuid) is null or f.property_id = :property)
					order by p.paid_at""".formatted(FLAT.formatted("p.flat_id")),
					List.of("Date", "Receipt", "Flat", "Paid by", "Mode", "Amount"), 5),
			"dues", new Def("Dues and defaulters", """
					select %s, o.name, o.phone, i.invoice_no, i.due_date, greatest(0, current_date - i.due_date), i.total - i.amount_paid
					from invoices i join flats f on f.id = i.flat_id left join occupants o on o.id = i.occupant_id
					where i.org_id = :org and i.status in ('UNPAID','PARTIAL','OVERDUE') and i.due_date <= :to
					  and (cast(:property as uuid) is null or f.property_id = :property)
					order by i.due_date, 1""".formatted(FLAT.formatted("i.flat_id")),
					List.of("Flat", "Occupant", "Phone", "Invoice", "Due date", "Days late", "Balance"), 6),
			"expenses", new Def("Expenses by category", """
					select e.category, count(*), sum(e.amount)
					from expenses e
					where e.org_id = :org and e.deleted_at is null and e.expense_date between :from and :to
					  and (cast(:property as uuid) is null or e.property_id = :property)
					group by e.category order by 3 desc""",
					List.of("Category", "Entries", "Amount"), 2),
			"income-expense", new Def("Income vs expense", """
					with m as (select to_char(d, 'YYYY-MM') as month from generate_series(date_trunc('month', cast(:from as date)), cast(:to as date), interval '1 month') d),
					inc as (select to_char(p.paid_at at time zone 'Asia/Kolkata', 'YYYY-MM') as month,
					               sum(case when p.type = 'REVERSAL' then -p.amount else p.amount end) as amt
					        from payments p join flats f on f.id = p.flat_id
					        where p.org_id = :org and p.type in ('INVOICE','REVERSAL') and p.invoice_id is not null
					          and (cast(:property as uuid) is null or f.property_id = :property) group by 1),
					exp as (select to_char(e.expense_date, 'YYYY-MM') as month, sum(e.amount) as amt from expenses e
					        where e.org_id = :org and e.deleted_at is null and (cast(:property as uuid) is null or e.property_id = :property) group by 1)
					select m.month, coalesce(inc.amt, 0), coalesce(exp.amt, 0), coalesce(inc.amt, 0) - coalesce(exp.amt, 0)
					from m left join inc using (month) left join exp using (month) order by m.month""",
					List.of("Month", "Collected", "Expenses", "Net"), 1, 2, 3),
			"ledger", new Def("Flat ledger", """
					select d, what, ref, debit, credit, sum(debit - credit) over (order by d, seq, ref) from (
					  select i.issue_date as d, 0 as seq, 'Invoice' as what, i.invoice_no as ref, i.total as debit, 0::numeric as credit
					  from invoices i where i.org_id = :org and i.flat_id = :flat and i.status <> 'CANCELLED'
					  union all
					  select (p.paid_at at time zone 'Asia/Kolkata')::date, 1,
					         case p.type when 'REVERSAL' then 'Reversal' else 'Payment · ' || p.mode end, coalesce(p.receipt_no, p.reference, ''),
					         case when p.type = 'REVERSAL' then p.amount else 0 end, case when p.type = 'REVERSAL' then 0 else p.amount end
					  from payments p where p.org_id = :org and p.flat_id = :flat and p.invoice_id is not null and p.type in ('INVOICE','REVERSAL')
					) x where d between :from and :to order by d, seq, ref""",
					List.of("Date", "Entry", "Reference", "Charged", "Paid", "Balance"), 3, 4, 5));

	private final JdbcClient jdbc;
	private final PropertyService properties;
	private final OrganizationService organizations;

	ReportService(JdbcClient jdbc, PropertyService properties, OrganizationService organizations) {
		this.jdbc = jdbc;
		this.properties = properties;
		this.organizations = organizations;
	}

	@Transactional(readOnly = true)
	public Report run(UUID orgId, String name, LocalDate from, LocalDate to, UUID propertyId, UUID flatId) {
		Def def = REPORTS.get(name);
		if (def == null) {
			throw ApiException.notFound("Report");
		}
		if (from.isAfter(to) || from.plusYears(5).isBefore(to)) {
			throw new ApiException(HttpStatus.BAD_REQUEST, "VALIDATION_FAILED", "Pick a date range of up to 5 years", "from");
		}
		if (propertyId != null) {
			properties.requireProperty(orgId, propertyId);
		}
		String title = def.title();
		if ("ledger".equals(name)) {
			if (flatId == null) {
				throw new ApiException(HttpStatus.BAD_REQUEST, "VALIDATION_FAILED", "Choose a flat", "flatId");
			}
			title += " · " + properties.flatInfo(orgId, flatId).label();
		}
		int cols = def.columns().size();
		List<List<Object>> rows = jdbc.sql(def.sql())
			.param("org", orgId)
			.param("from", Date.valueOf(from))
			.param("to", Date.valueOf(to))
			.param("property", propertyId)
			.param("flat", flatId)
			.query((rs, i) -> {
				List<Object> r = new ArrayList<>(cols);
				for (int c = 1; c <= cols; c++) {
					Object v = rs.getObject(c);
					r.add(v instanceof Date d ? d.toLocalDate() : v);
				}
				return r;
			})
			.list();
		return new Report(title, def.columns(), rows, def.money());
	}

	/** Totals row for money columns (not for the running-balance ledger). */
	static List<Object> totals(Report r, String name) {
		if ("ledger".equals(name) || r.rows().isEmpty()) {
			return null;
		}
		List<Object> t = new ArrayList<>();
		for (int c = 0; c < r.columns().size(); c++) {
			final int col = c;
			boolean money = java.util.Arrays.stream(r.moneyColumns()).anyMatch(m -> m == col);
			t.add(c == 0 ? "Total" : money ? r.rows().stream().map(x -> (BigDecimal) x.get(col)).reduce(BigDecimal.ZERO, BigDecimal::add) : "");
		}
		return t;
	}

	public byte[] xlsx(Report r, String name, String period) {
		try (var wb = new XSSFWorkbook(); var out = new ByteArrayOutputStream()) {
			var sheet = wb.createSheet(r.title().length() > 31 ? r.title().substring(0, 31) : r.title());
			var bold = wb.createFont();
			bold.setBold(true);
			var head = wb.createCellStyle();
			head.setFont(bold);
			var money = wb.createCellStyle();
			money.setDataFormat(wb.createDataFormat().getFormat("[>=10000000]##\\,##\\,##\\,##0.00;[>=100000]##\\,##\\,##0.00;##,##0.00"));
			var date = wb.createCellStyle();
			date.setDataFormat(wb.createDataFormat().getFormat("dd-mmm-yyyy"));
			sheet.createRow(0).createCell(0).setCellValue(r.title() + " · " + period);
			Row h = sheet.createRow(2);
			for (int c = 0; c < r.columns().size(); c++) {
				var cell = h.createCell(c);
				cell.setCellValue(r.columns().get(c));
				cell.setCellStyle(head);
			}
			List<List<Object>> all = new ArrayList<>(r.rows());
			var total = totals(r, name);
			if (total != null) {
				all.add(total);
			}
			int i = 3;
			for (var row : all) {
				Row x = sheet.createRow(i++);
				for (int c = 0; c < row.size(); c++) {
					var cell = x.createCell(c);
					Object v = row.get(c);
					switch (v) {
						case null -> {
						}
						case BigDecimal b -> {
							cell.setCellValue(b.doubleValue());
							cell.setCellStyle(money);
						}
						case Number n -> cell.setCellValue(n.doubleValue());
						case LocalDate d -> {
							cell.setCellValue(d);
							cell.setCellStyle(date);
						}
						default -> cell.setCellValue(v.toString());
					}
				}
			}
			for (int c = 0; c < r.columns().size(); c++) {
				sheet.autoSizeColumn(c);
			}
			wb.write(out);
			return out.toByteArray();
		}
		catch (IOException e) {
			throw new IllegalStateException(e);
		}
	}

	public byte[] pdf(UUID orgId, Report r, String name, String period) {
		var brand = organizations.brand(orgId);
		byte[] logo = organizations.logo(brand, orgId);
		List<List<String>> rows = new ArrayList<>();
		for (var row : r.rows()) {
			rows.add(row.stream().map(ReportService::text).toList());
		}
		var total = totals(r, name);
		if (total != null) {
			List<String> t = new ArrayList<>(total.stream().map(ReportService::text).toList());
			t.set(0, "=Total");
			rows.add(t);
		}
		float[] widths = new float[r.columns().size()];
		java.util.Arrays.fill(widths, 1);
		return Pdf.build(p -> p.title(brand.name(), logo).heading(r.title()).small(period).table(r.columns(), rows, widths, r.moneyColumns()));
	}

	private static String text(Object v) {
		return switch (v) {
			case null -> "";
			case BigDecimal b -> Pdf.rs(b);
			case LocalDate d -> Money.date(d);
			default -> v.toString();
		};
	}

}

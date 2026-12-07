from io import BytesIO
from xml.sax.saxutils import escape

from django.http import HttpResponse
from openpyxl import Workbook
from openpyxl.cell import WriteOnlyCell
from openpyxl.styles import Alignment, Font, PatternFill
from openpyxl.utils import get_column_letter

from apps.branches.models import Branch

from ..services.reports import REPORT_TITLES


def _format_minutes(value):
    if value is None:
        return "-"
    total_minutes = max(0, int(value))
    hours, minutes = divmod(total_minutes, 60)
    if hours and minutes:
        return f"{hours}h {minutes}m"
    if hours:
        return f"{hours}h"
    return f"{minutes}m"


def _calculated_cell(value, calculation):
    status = calculation.get("primary_status")
    display_status = calculation.get("primary_status_display", status)
    parts = []
    if value not in (None, ""):
        parts.append(display_status if str(value) == str(status) else value)
    if display_status and str(value) != str(status):
        parts.append(display_status)
    if calculation.get("is_late"):
        parts.append(_format_minutes(calculation.get("late_minutes")))
    if calculation.get("is_early_out"):
        parts.append(_format_minutes(calculation.get("early_out_minutes")))
    if calculation.get("is_missing_punch") and status != "MISSING_PUNCH":
        parts.append("Missing Punch")
    return " · ".join(str(part) for part in parts if part not in (None, ""))


def _safe(value):
    value = "" if value is None else str(value)
    return "'" + value if value[:1] in ("=", "+", "-", "@", "\t", "\r") else value


def table_data(report, data):
    dates = data["dates"]
    date_headers = [f"{day:%d-%m-%Y} ({day:%A})" for day in dates]
    if report == "attendance-master":
        headers = ["Employee", "Employee ID", "Role", "Department", "Date", "Day", "First Punch", "Last Punch", "Total Working Hours", "Total Break Hours", "Status", "Late", "Late Minutes", "Early Out", "Early Out Minutes"]
        rows = [[row["employee"]["name"], row["employee"]["employee_code"],
                 row["designation"]["name"] if row.get("designation") else "",
                 row["department"]["name"] if row.get("department") else "",
                 row["attendance_date"], row["day"], row.get("first_punch_at") or "-",
                 row.get("last_punch_at") or "-", row.get("working_hours_display") or "-",
                 row.get("break_hours_display") or "-", row.get("classification_display") or "-",
                 _format_minutes((row.get("calculation") or {}).get("late_minutes")) if (row.get("calculation") or {}).get("is_late") else "-",
                 _format_minutes((row.get("calculation") or {}).get("late_minutes")) if (row.get("calculation") or {}).get("is_late") else "-",
                 _format_minutes((row.get("calculation") or {}).get("early_out_minutes")) if (row.get("calculation") or {}).get("is_early_out") else "-",
                 _format_minutes((row.get("calculation") or {}).get("early_out_minutes")) if (row.get("calculation") or {}).get("is_early_out") else "-"]
                for row in data["results"]]
    elif report == "shift-wise":
        headers = ["Employee", "Employee ID", "Role", "Department", "Date", "Day", "Shift", "From", "To", "Break From", "Break To", "First Punch", "Last Punch", "Total Working Hours", "Total Break Hours", "Status", "Late", "Late Minutes", "Early Out", "Early Out Minutes"]
        rows = [[row["name"], row["employee_code"], row.get("role") or "", row.get("department") or "",
                 row["date"], row["day"], row["shift"], row["from"], row["to"], row["break_from"], row["break_to"],
                 row["first_punch"], row["last_punch"], row.get("total_working_display") or "-", row.get("total_break_display") or "-",
                 row["calculation"].get("primary_status_display", row["calculation"]["primary_status"]), _format_minutes(row["calculation"].get("late_minutes")) if row["calculation"].get("is_late") else "-",
                 _format_minutes(row["calculation"].get("late_minutes")) if row["calculation"].get("is_late") else "-", _format_minutes(row["calculation"].get("early_out_minutes")) if row["calculation"].get("is_early_out") else "-",
                 _format_minutes(row["calculation"].get("early_out_minutes")) if row["calculation"].get("is_early_out") else "-"]
                for row in data["results"]]
    elif report == "muster":
        headers = ["Employee", "Employee ID", "Role", "Department", "Full Days", "Half Days", "Absent Days", "Week Off", "Exception Days", "Leaves", "Holidays", *date_headers]
        rows = [[row["name"], row["employee_code"], row.get("role") or "", row.get("department") or "",
                 row["full_days"], row["half_days"], row["absent_days"], row["week_off_days"], row.get("exception_days", row["review_days"]),
                 row.get("leave_days") if row.get("leave_days") is not None else "-",
                 row.get("holiday_days") if row.get("holiday_days") is not None else "-",
                 *[_calculated_cell(value, calculation) for value, calculation in zip(row["values"], row["calculations"])]]
                for row in data["results"]]
    elif report == "leave-taken":
        headers = ["Employee", "Employee ID", "Role", "Leave Type", "From Date", "To Date", "Days", "Status"]
        rows = [[row["name"], row["employee_code"], row.get("role") or "", row["leave_type"],
                 row["start_date"], row["end_date"], row["days"], row["status"]]
                for row in data["results"]]
    else:
        first = data["results"][0] if data["results"] else {}
        prefix = ["Employee", "Employee ID", "Role", "Department"]
        if report == "branch-wise-punch":
            prefix.append("Branch")
        if report == "working-hours":
            prefix += ["Total Working Hours", "Total Break Hours"]
        headers = prefix + date_headers
        rows = []
        for row in data["results"]:
            line = [row["name"], row["employee_code"], row.get("role") or "", row.get("department") or ""]
            if report == "branch-wise-punch":
                line.append(row.get("branch") or "")
            if report == "working-hours":
                line.extend([row.get("total_working_display") or "-", row.get("total_break_display") or "-"])
            line.extend(_calculated_cell(value, calculation) for value, calculation in zip(row.get("values", []), row.get("calculations", [])))
            rows.append(line)
    return headers, rows


def export_report(report, data, query):
    headers, rows = table_data(report, data)
    start, end = query["start_date"], query["end_date"]
    branch_name = Branch.objects.filter(pk=query.get("branch")).values_list("name", flat=True).first() if query.get("branch") else "All branches"
    filename = f"{report}-{start.isoformat()}-to-{end.isoformat()}"
    if query["export_format"] == "xlsx":
        workbook = Workbook(write_only=True)
        sheet = workbook.create_sheet(REPORT_TITLES[report][:31])
        header = []
        for index, value in enumerate(headers, start=1):
            cell = WriteOnlyCell(sheet, value=_safe(value))
            cell.font = Font(bold=True, color="FFFFFF")
            cell.fill = PatternFill("solid", fgColor="1976D2")
            cell.alignment = Alignment(horizontal="center", vertical="center")
            sheet.column_dimensions[get_column_letter(index)].width = min(34, max(14, len(str(value)) + 2))
            header.append(cell)
        sheet.append(header)
        for row in rows:
            sheet.append([_safe(value) if isinstance(value, str) else value for value in row])
        stream = BytesIO()
        workbook.save(stream)
        response = HttpResponse(stream.getvalue(), content_type="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet")
        response["Content-Disposition"] = f'attachment; filename="{filename}.xlsx"'
        return response

    from reportlab.lib import colors
    from reportlab.lib.enums import TA_CENTER
    from reportlab.lib.pagesizes import landscape, letter
    from reportlab.lib.styles import ParagraphStyle, getSampleStyleSheet
    from reportlab.lib.units import mm
    from reportlab.platypus import LongTable, Paragraph, SimpleDocTemplate, TableStyle

    stream = BytesIO()
    doc = SimpleDocTemplate(stream, pagesize=landscape(letter), leftMargin=8 * mm, rightMargin=8 * mm,
                            topMargin=12 * mm, bottomMargin=14 * mm)
    styles = getSampleStyleSheet()
    title = ParagraphStyle("ReportTitle", parent=styles["Title"], alignment=TA_CENTER, fontSize=14)
    meta = ParagraphStyle("ReportMeta", parent=styles["Normal"], fontSize=8)
    cell_style = ParagraphStyle("ReportCell", parent=styles["Normal"], fontSize=6, leading=7)
    story = [Paragraph(escape(REPORT_TITLES[report]), title), Paragraph(
        f"Date range: {start:%d %b %Y} to {end:%d %b %Y} &nbsp;&nbsp; Branch: {escape(branch_name or 'All branches')}", meta)]
    if data.get("source_available") is False:
        story.append(Paragraph(escape(data.get("message", "No records available.")), meta))
    matrix = [headers]
    matrix.extend([[Paragraph(escape(_safe(value)), cell_style) for value in row] for row in rows])
    widths = [max(13 * mm, min(38 * mm, 250 * mm / max(len(headers), 1)))] * len(headers)
    table = LongTable(matrix, repeatRows=1, colWidths=widths)
    table.setStyle(TableStyle([
        ("BACKGROUND", (0, 0), (-1, 0), colors.HexColor("#eaf4fc")),
        ("TEXTCOLOR", (0, 0), (-1, 0), colors.HexColor("#153b5b")),
        ("FONTNAME", (0, 0), (-1, 0), "Helvetica-Bold"),
        ("FONTSIZE", (0, 0), (-1, -1), 6), ("GRID", (0, 0), (-1, -1), .25, colors.HexColor("#cbd5e1")),
        ("VALIGN", (0, 0), (-1, -1), "MIDDLE"),
        ("ROWBACKGROUNDS", (0, 1), (-1, -1), [colors.white, colors.HexColor("#f8fafc")]),
    ]))

    def page_number(canvas, document):
        canvas.saveState()
        canvas.setFont("Helvetica", 8)
        canvas.drawRightString(landscape(letter)[0] - 8 * mm, 7 * mm, f"Page {document.page}")
        canvas.restoreState()

    story.append(table)
    doc.build(story, onFirstPage=page_number, onLaterPages=page_number)
    response = HttpResponse(stream.getvalue(), content_type="application/pdf")
    response["Content-Disposition"] = f'attachment; filename="{filename}.pdf"'
    return response

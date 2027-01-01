import { useEffect, useMemo, useState } from "react";
import { Box, Button, Checkbox, FormControlLabel, IconButton, Popover, Stack, Typography } from "@mui/material";
import {
  ArrowDown,
  ArrowUp,
  ArrowUpDown,
  AlertTriangle,
  CalendarDays,
  ChevronDown,
  Download,
  FileText,
  Funnel,
} from "lucide-react";
import { colors, palette } from "../../../theme/colors";
import { typography } from "../../../theme/typography";
import { ReportTableStyles } from "../components/ReportTableStyles";
import { downloadReport, reportsApi } from "../api/reportsApi";
import { AttendanceLogDrawer } from "../../attendance/components/attendance-log/AttendanceLogDrawer";

function EmployeeStyleColumnHeader({ label, column, sort, onSort, sortOptions, options, filterValue = [], onFilterChange }) {
  const [anchor, setAnchor] = useState(null);
  const [sortAnchor, setSortAnchor] = useState(null);
  const [query, setQuery] = useState("");
  const [draft, setDraft] = useState([]);
  const active = sort.key === column;
  const Icon = active ? (sort.direction === "asc" ? ArrowUp : ArrowDown) : ArrowUpDown;
  const visibleOptions = useMemo(() => options.filter((option) => `${option.label} ${option.sublabel ?? ""}`.toLowerCase().includes(query.trim().toLowerCase())), [options, query]);
  const visibleValues = visibleOptions.map((option) => option.value);
  const allChecked = visibleValues.length > 0 && visibleValues.every((value) => draft.includes(value));
  const toggle = (value) => setDraft((current) => current.includes(value) ? current.filter((item) => item !== value) : [...current, value]);
  return (
    <div className="am-employee-header-controls">
      <span>{label}</span>
      <IconButton size="small" aria-label={`Sort ${label} column`} aria-haspopup="dialog" onClick={(event) => setSortAnchor(event.currentTarget)} sx={{ p: 0.25, color: active ? "secondary.main" : "text.secondary", opacity: active ? 1 : 0.55 }}><Icon size={15} /></IconButton>
      <span aria-hidden="true" className="am-employee-header-divider" />
      <IconButton size="small" aria-label={`Filter ${label}`} aria-haspopup="dialog" onClick={(event) => { setDraft(filterValue); setQuery(""); setAnchor(event.currentTarget) }} sx={{ p: 0.25, color: filterValue.length ? "secondary.main" : "text.secondary", opacity: filterValue.length ? 1 : 0.55 }}><Funnel size={15} /></IconButton>
      <Popover open={Boolean(sortAnchor)} anchorEl={sortAnchor} onClose={() => setSortAnchor(null)} anchorOrigin={{ vertical: "bottom", horizontal: "left" }} slotProps={{ paper: { role: "dialog", "aria-label": `${label} sort`, sx: { mt: 0.5, width: 320, maxWidth: "calc(100vw - 24px)", p: 2, border: "1px solid", borderColor: "divider", borderRadius: 2, boxShadow: 6 } } }}>
        <Typography variant="caption" color="text.secondary" sx={{ display: "block", mb: 1 }}>Sort “{label}” column by</Typography>
        {sortOptions.map((option, index) => <Stack key={option.field} direction="row" sx={{ alignItems: "center", justifyContent: "space-between", gap: 2, py: 1.25, borderTop: index ? "1px solid" : 0, borderColor: "divider" }}>
          <Box sx={{ minWidth: 0 }}><Typography variant="body2" sx={{ fontWeight: 650 }}>{option.label}</Typography><Typography variant="caption" color="text.secondary">{option.hint}</Typography></Box>
          <Stack direction="row" sx={{ gap: 0.5, flexShrink: 0 }}>{[["asc", ArrowUp, "ascending"], ["desc", ArrowDown, "descending"]].map(([direction, SortIcon, word]) => <IconButton key={direction} size="small" aria-label={`Sort by ${option.label} ${word}`} aria-pressed={active && sort.sortField === option.field && sort.direction === direction} onClick={() => { onSort(column, option.field, direction); setSortAnchor(null) }} sx={{ p: 0.75, border: "1px solid", borderColor: active && sort.sortField === option.field && sort.direction === direction ? "secondary.main" : "divider", color: active && sort.sortField === option.field && sort.direction === direction ? "secondary.main" : "text.secondary" }}><SortIcon size={15} /></IconButton>)}</Stack>
        </Stack>)}
      </Popover>
      <Popover open={Boolean(anchor)} anchorEl={anchor} onClose={() => setAnchor(null)} anchorOrigin={{ vertical: "bottom", horizontal: "left" }} slotProps={{ paper: { role: "dialog", "aria-label": `${label} filter`, sx: { mt: 0.5, width: 300, border: "1px solid", borderColor: "divider", borderRadius: 2, overflow: "hidden" } } }}>
        <Box sx={{ p: 1.5, pb: 1 }}><input className="am-column-filter-search" aria-label={`Search ${label}`} placeholder={`Search ${label.toLowerCase()}`} value={query} onChange={(event) => setQuery(event.target.value)} /></Box>
        <Box sx={{ maxHeight: 260, overflowY: "auto", borderTop: "1px solid", borderBottom: "1px solid", borderColor: "divider", py: 0.5 }}>
          {visibleOptions.length ? <>
            <FormControlLabel sx={{ display: "flex", mx: 0, pl: 1, pr: 1.5, "&:hover": { bgcolor: "action.hover" } }} control={<Checkbox size="small" checked={allChecked} indeterminate={visibleValues.some((value) => draft.includes(value)) && !allChecked} onChange={() => setDraft((current) => allChecked ? current.filter((value) => !visibleValues.includes(value)) : [...new Set([...current, ...visibleValues])])} />} label={<Typography variant="body2" sx={{ fontWeight: 600 }}>Select All</Typography>} />
            {visibleOptions.map((option) => <FormControlLabel key={option.value} sx={{ display: "flex", mx: 0, pl: 1, pr: 1.5, "&:hover": { bgcolor: "action.hover" } }} control={<Checkbox size="small" checked={draft.includes(option.value)} onChange={() => toggle(option.value)} />} label={<Box sx={{ py: 0.25 }}><Typography variant="body2" sx={{ lineHeight: 1.35 }}>{option.label}</Typography>{option.sublabel && <Typography variant="caption" color="text.secondary" sx={{ display: "block", lineHeight: 1.3 }}>{option.sublabel}</Typography>}</Box>} />)}
          </> : <Typography variant="body2" color="text.secondary" sx={{ px: 2, py: 1.5 }}>No options</Typography>}
        </Box>
        <Stack direction="row" sx={{ alignItems: "center", gap: 1, px: 1.5, py: 1.25, bgcolor: "background.default" }}>
          <Button size="small" onClick={() => setDraft([])} disabled={!draft.length} sx={{ mr: "auto" }}>Clear All</Button>
          <Button size="small" variant="outlined" onClick={() => setAnchor(null)}>Cancel</Button>
          <Button size="small" variant="contained" onClick={() => { onFilterChange(column, draft); setAnchor(null) }} disabled={JSON.stringify([...draft].sort()) === JSON.stringify([...filterValue].sort())}>Apply</Button>
        </Stack>
      </Popover>
    </div>
  );
}

export default function AttendanceMasterPage() {
  const today = new Date();
  const toIso = (date) => `${date.getFullYear()}-${String(date.getMonth() + 1).padStart(2, "0")}-${String(date.getDate()).padStart(2, "0")}`;
  const endDefault = toIso(today);
  const startDefaultDate = new Date(today.getFullYear(), today.getMonth(), 1);
  const startDefault = toIso(startDefaultDate);
  const [startDate, setStartDate] = useState(startDefault);
  const [endDate, setEndDate] = useState(endDefault);
  const [branch, setBranch] = useState("");
  const [searchText, setSearchText] = useState("");
  const [filters, setFilters] = useState({ startDate: startDefault, endDate: endDefault, branch: "", search: "" });
  const [branches, setBranches] = useState([]);
  const [branchError, setBranchError] = useState("");
  const [rows, setRows] = useState([]);
  const [page, setPage] = useState(1);
  const [pageSize, setPageSize] = useState(10);
  const [count, setCount] = useState(0);
  const [totalPages, setTotalPages] = useState(1);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState("");
  const [exporting, setExporting] = useState("");
  const [refreshKey, setRefreshKey] = useState(0);
  const [logContext, setLogContext] = useState(null);
  const [sort, setSort] = useState({ key: "date", sortField: "attendance_date", direction: "asc", ordering: "attendance_date" });
  const [columnFilters, setColumnFilters] = useState({ employee: [], role: [], status: [] });

  useEffect(() => {
    const controller = new AbortController();
    reportsApi.branches(controller.signal)
      .then((data) => setBranches(Array.isArray(data) ? data : []))
      .catch((requestError) => {
        if (requestError.name !== "CanceledError") setBranchError("Branches could not be loaded. Please retry the page.");
      });
    return () => controller.abort();
  }, []);

  useEffect(() => {
    const controller = new AbortController();
    const params = {
      start_date: filters.startDate,
      end_date: filters.endDate,
      page,
      page_size: pageSize,
      ordering: sort.ordering,
    };
    if (filters.branch) params.branch = filters.branch;
    if (filters.search) params.search = filters.search;
    setLoading(true);
    setError("");
    reportsApi.list("attendance-master", params, controller.signal)
      .then((response) => {
        setRows(response?.results ?? []);
        setCount(response?.count ?? 0);
        setTotalPages(response?.total_pages ?? 1);
      })
      .catch((requestError) => {
        if (requestError.name !== "CanceledError") {
          setError(requestError.response?.data?.message || requestError.response?.data?.detail || "Attendance records could not be loaded. Please try again.");
          setRows([]);
          setCount(0);
        }
      })
      .finally(() => { if (!controller.signal.aborted) setLoading(false); });
    return () => controller.abort();
  }, [filters, page, pageSize, sort.ordering, refreshKey]);

  const handleSearch = () => {
    const rangeDays = startDate && endDate ? (Date.parse(`${endDate}T00:00:00`) - Date.parse(`${startDate}T00:00:00`)) / 86400000 + 1 : 0;
    if (!startDate || !endDate || startDate > endDate || endDate > endDefault || rangeDays > 92) {
      setError("Choose a valid date range within the last 92 days and ending today or earlier.");
      return;
    }
    setFilters({ startDate, endDate, branch, search: searchText.trim() });
    setSort({ key: "date", sortField: "attendance_date", direction: "asc", ordering: "attendance_date" });
    setPage(1);
  };

  const handleSortTo = (key, field, direction) => {
    setSort({ key, sortField: field, direction, ordering: `${direction === "desc" ? "-" : ""}${field}` });
    setPage(1);
  };

  const formatPunch = (value) => value ? new Date(value).toLocaleTimeString([], { hour: "2-digit", minute: "2-digit" }) : "-";
  const formatMinutes = (value) => {
    if (value == null || !Number.isFinite(Number(value))) return "-";
    const totalMinutes = Math.max(0, Math.floor(Number(value)));
    const hours = Math.floor(totalMinutes / 60);
    const minutes = totalMinutes % 60;
    if (hours && minutes) return `${hours}h ${minutes}m`;
    if (hours) return `${hours}h`;
    return `${minutes}m`;
  };
  const allDisplayRows = rows.map((item) => ({
    id: item.employee?.employee_code ?? item.employee?.id,
    employeeId: item.employee?.id,
    employeeCode: item.employee?.employee_code,
    branchId: item.branch?.id,
    employee: item.employee?.name ?? "-",
    role: item.designation?.name ?? "-",
    department: item.department?.name ?? "-",
    date: item.attendance_date,
    day: item.day ?? "-",
    firstPunch: formatPunch(item.first_punch_at),
    lastPunch: formatPunch(item.last_punch_at),
    hasPunch: Boolean(item.first_punch_at || item.last_punch_at),
    workingHours: item.working_hours_display ?? "-",
    breakHours: item.break_hours_display ?? "-",
    status: item.classification_display ?? item.classification ?? "-",
    missingPunch: Boolean(item.calculation?.is_missing_punch || item.classification === "MISSING_PUNCH" || /missing[ _-]*punch/i.test(item.classification_display ?? "")),
    late: item.calculation?.is_late ? formatMinutes(item.calculation.late_minutes) : "-",
    earlyOut: item.calculation?.is_early_out ? formatMinutes(item.calculation.early_out_minutes) : "-",
  }));
  const employeeOptions = [...new Map(allDisplayRows.map((row) => [row.employee, { value: row.employee, label: row.employee, sublabel: row.employeeCode }])).values()];
  const roleOptions = [...new Map(allDisplayRows.map((row) => {
    const value = `${row.role}\u0000${row.department}`;
    return [value, { value, label: row.role, sublabel: row.department }];
  })).values()];
  const statusOptions = [...new Set(allDisplayRows.map((row) => row.status))].map((value) => ({ value, label: value }));
  const displayRows = allDisplayRows.filter((row) =>
    (!columnFilters.employee.length || columnFilters.employee.includes(row.employee)) &&
    (!columnFilters.role.length || columnFilters.role.includes(`${row.role}\u0000${row.department}`)) &&
    (!columnFilters.status.length || columnFilters.status.includes(row.status))
  );
  const handleColumnFilter = (column, value) => setColumnFilters((current) => ({ ...current, [column]: value }));

  const openAttendanceLog = (row) => setLogContext({
    employeeId: row.employeeId, employeeCode: row.employeeCode, employeeName: row.employee,
    branchId: row.branchId, date: row.date, startDate: filters.startDate, endDate: filters.endDate,
  });

  const exportReport = async (format) => {
    setExporting(format);
    setError("");
    const params = {
      start_date: filters.startDate,
      end_date: filters.endDate,
      ordering: sort.ordering,
      export_format: format,
    };
    if (filters.branch) params.branch = filters.branch;
    if (filters.search) params.search = filters.search;
    try {
      const downloaded = await reportsApi.export("attendance-master", params);
      downloadReport(downloaded, `attendance-master.${format}`);
    } catch (requestError) {
      setError(requestError.response?.status ? "The export could not be generated. Please try again." : "Unable to connect to the attendance service.");
    } finally {
      setExporting("");
    }
  };

  return (
    <div className="am-page">
      <ReportTableStyles />

      <style>{`
        .am-page {
          width: 100%;
          min-width: 0;
          padding: 0;
          color: ${colors.textPrimary};
          font-family: ${typography.fontFamily};
          font-size: ${typography.body2.fontSize};
          line-height: ${typography.body2.lineHeight};
        }

        .am-page * {
          box-sizing: border-box;
        }

        .am-header {
          display: flex;
          align-items: center;
          justify-content: space-between;
          flex-wrap: wrap;
          gap: 0.75rem;
          margin-bottom: 0.875rem;
        }

        .am-title {
          padding: 0;
          margin: 0;
          font-size: 1.5rem;
          font-weight: 700;
          letter-spacing: -0.015em;
          line-height: 1.25;
          color: ${colors.primary || "#1a237e"};
        }

        .am-header-actions {
          display: flex;
          align-items: center;
          flex-wrap: wrap;
          gap: 0.625rem;
        }

        .am-export-btn {
          height: 2.5rem;
          padding: 0 1rem;
          display: inline-flex;
          align-items: center;
          justify-content: center;
          gap: 0.5rem;
          border: 1px solid transparent;
          border-radius: 8px;
          background: ${palette?.lyra?.primaryGradient || colors.primaryBlue || "#2563eb"};
          color: ${colors.surface || "#ffffff"};
          font-family: inherit;
          font-size: ${typography.button.fontSize};
          font-weight: ${typography.button.fontWeight};
          line-height: ${typography.button.lineHeight};
          white-space: nowrap;
          cursor: pointer;
          box-shadow: ${palette?.lyra?.actionShadow || "0 2px 6px rgba(37, 99, 235, 0.22)"};
          transition: opacity 140ms ease, transform 140ms ease, box-shadow 140ms ease;
        }

        .am-export-btn:hover {
          box-shadow: inset 0 0 0 100vmax rgba(0, 0, 0, 0.22), ${palette?.lyra?.actionShadow || "0 4px 10px rgba(37, 99, 235, 0.28)"};
        }

        .am-export-btn:active {
          transform: translateY(1px);
        }

        .am-export-btn:focus-visible,
        .am-button:focus-visible,
        .am-sort:focus-visible {
          outline: 3px solid ${colors.focusRing};
          outline-offset: 2px;
        }

        .am-filter-card {
          width: 100%;
          margin-bottom: 1rem;
          background: ${colors.surface};
          border: 1px solid ${colors.border};
          border-radius: 12px;
          box-shadow: 0 1px 2px rgba(15, 23, 42, 0.04);
        }

        .am-table-card {
          width: 100%;
          overflow: hidden;
          background: ${colors.surface};
          border: 1px solid ${colors.border};
          border-radius: 12px;
          box-shadow: 0 1px 2px rgba(15, 23, 42, 0.04);
        }

        .am-toolbar {
          display: flex;
          align-items: center;
          justify-content: space-between;
          flex-wrap: wrap;
          gap: 0.75rem;
          padding: 1rem 1.25rem;
        }

        .am-filters {
          display: flex;
          align-items: center;
          flex-wrap: wrap;
          gap: 0.5rem;
        }

        .am-date {
          width: 18.75rem;
          max-width: 100%;
          height: 2.5rem;
          display: flex;
          align-items: center;
          gap: 0.625rem;
          padding: 0 0.75rem;
          border: 1px solid ${colors.border};
          border-radius: 8px;
          background: ${colors.surface};
        }

        .am-date:focus-within {
          border-color: ${colors.primaryBlue};
          box-shadow: 0 0 0 3px ${colors.focusSubtle};
        }

        .am-date svg {
          flex-shrink: 0;
          color: ${colors.textSecondary};
        }

        .am-date input {
          width: 46%;
          min-width: 0;
          border: 0;
          outline: none;
          color: ${colors.textPrimary};
          background: transparent;
          font-family: inherit;
          font-size: ${typography.body2.fontSize};
        }

        .am-arrow {
          color: ${colors.disabled};
        }

        .am-department {
          position: relative;
          width: 13.75rem;
          height: 2.5rem;
        }

        .am-department select {
          width: 100%;
          height: 100%;
          padding: 0 2.25rem 0 0.8125rem;
          appearance: none;
          border: 1px solid ${colors.border};
          border-radius: 8px;
          background: ${colors.surface};
          color: ${colors.textSecondary};
          font-family: inherit;
          font-size: ${typography.body2.fontSize};
          outline: none;
        }

        .am-department select:focus {
          border-color: ${colors.primaryBlue};
          box-shadow: 0 0 0 3px ${colors.focusSubtle};
        }

        .am-department svg {
          position: absolute;
          right: 12px;
          top: 11px;
          pointer-events: none;
          color: ${colors.textSecondary};
        }

        .am-button {
          height: 2.5rem;
          padding: 0 0.875rem;
          display: inline-flex;
          align-items: center;
          justify-content: center;
          gap: 0.5rem;
          border: 1px solid ${colors.border};
          border-radius: 8px;
          background: ${colors.surface};
          color: ${colors.textPrimary};
          font-family: inherit;
          font-size: ${typography.button.fontSize};
          font-weight: ${typography.button.fontWeight};
          line-height: ${typography.button.lineHeight};
          text-transform: none;
          white-space: nowrap;
          cursor: pointer;
          transition: background-color 140ms ease,
            border-color 140ms ease,
            box-shadow 140ms ease;
        }

        .am-search {
          min-width: 105px;
          border-color: transparent;
          background: ${palette.lyra.primaryGradient};
          color: ${colors.surface};
          font-weight: ${typography.button.fontWeight};
        }

        .am-search:hover {
          background: ${palette.lyra.primaryGradient};
          box-shadow: inset 0 0 0 100vmax rgba(0, 0, 0, 0.22), ${palette.lyra.actionShadow};
        }

        .am-button:hover:not(.am-search) {
          background: ${colors.hover};
          border-color: ${colors.borderStrong};
        }

        .am-search-input {
          height: 2.5rem;
          width: 11.875rem;
          max-width: 100%;
          padding: 0 0.75rem;
          border: 1px solid ${colors.border};
          border-radius: 8px;
          background: ${colors.surface};
          color: ${colors.textPrimary};
          font-family: inherit;
          font-size: ${typography.body2.fontSize};
          outline: none;
        }

        .am-search-input::placeholder {
          color: ${colors.textSecondary};
        }

        .am-search-input:focus {
          border-color: ${colors.primaryBlue};
          box-shadow: 0 0 0 3px ${colors.focusSubtle};
        }

        .am-table-wrap {
          width: 100%;
          max-height: 70vh;
          overflow: auto;
        }

        .am-table {
          width: 100%;
          min-width: 1120px;
          table-layout: auto;
          border-collapse: separate;
          border-spacing: 0;
          font-family: inherit;
          font-size: 0.8125rem;
          line-height: 1.4;
        }

        .am-table th {
          position: sticky;
          top: 0;
          z-index: 2;
          height: 2.875rem;
          padding: 0.625rem 0.875rem;
          background: ${colors.infoBackground};
          color: ${colors.primary};
          text-align: left;
          font-family: inherit;
          font-size: 0.8125rem;
          font-weight: 600;
          letter-spacing: 0;
          text-transform: none;
          white-space: nowrap;
          line-height: 1.3;
          border-bottom: 1px solid ${colors.border};
        }

        .am-table td {
          height: 4rem;
          padding: 0.625rem 0.75rem;
          color: ${colors.textPrimary};
          white-space: nowrap;
          background: ${colors.surface};
          border-bottom: 1px solid ${colors.border};
          font-family: inherit;
          font-size: 0.875rem;
          line-height: 1.35;
          vertical-align: middle;
        }

        .am-table tbody tr:hover td {
          background: ${colors.hover};
        }

        .am-table .am-employee {
          position: sticky;
          left: 0;
          z-index: 1;
          width: 220px;
          min-width: 220px;
          max-width: 220px;
          padding-right: 1.125rem;
          background: ${colors.surface};
        }

        .am-table .am-role {
          position: sticky;
          left: 220px;
          z-index: 1;
          width: 210px;
          min-width: 210px;
          max-width: 210px;
          padding-right: 1.125rem;
          border-right: 1px solid ${colors.border};
          background: ${colors.surface};
          box-shadow: none;
        }

        .am-table thead .am-employee,
        .am-table thead .am-role {
          z-index: 4;
          background: ${colors.infoBackground};
        }

        .am-table tbody tr:hover .am-employee,
        .am-table tbody tr:hover .am-role {
          background: ${colors.hover};
        }

        .am-sort {
          width: 100%;
          min-width: 0;
          padding: 0;
          display: flex;
          align-items: center;
          justify-content: space-between;
          gap: 0.75rem;
          border: 0;
          background: transparent;
          color: inherit;
          font: inherit;
          font-weight: 700;
          text-align: left;
          cursor: pointer;
        }

        .am-sort-label {
          white-space: nowrap;
        }

        .am-sort-tools {
          display: inline-flex;
          align-items: center;
          gap: 0.5rem;
          flex-shrink: 0;
          color: ${colors.textSecondary};
        }

        .am-sort-tools svg {
          flex-shrink: 0;
          color: ${colors.textSecondary};
        }

        .am-employee-header-controls { display:flex; align-items:center; gap:3px; min-width:0; white-space:nowrap; }
        .am-employee-header-controls > span:first-child { margin-right:3px; }
        .am-employee-header-divider { width:1px; height:0.875rem; margin:0 2px; background:${colors.border}; }
        .am-column-filter-search { width:100%; height:2.25rem; padding:0 0.625rem; border:1px solid ${colors.border}; border-radius:6px; color:${colors.textPrimary}; font:inherit; font-size:0.875rem; outline:none; }
        .am-column-filter-search:focus { border-color:${colors.primaryBlue}; box-shadow:0 0 0 3px ${colors.focusSubtle}; }

        .am-filter-icon {
          display: inline-flex;
          align-items: center;
          justify-content: center;
          padding-left: 0.5rem;
          border-left: 1px solid ${colors.border};
          flex-shrink: 0;
        }

        .am-employee-name {
          font-size: ${typography.subtitle2.fontSize};
          font-weight: ${typography.subtitle2.fontWeight};
          line-height: ${typography.subtitle2.lineHeight};
          color: ${colors.textPrimary};
          white-space: nowrap;
        }

        .am-subtext {
          margin-top: 3px;
          color: ${colors.textSecondary};
          font-size: ${typography.caption.fontSize};
          line-height: ${typography.caption.lineHeight};
          white-space: nowrap;
        }

        .am-status {
          display: inline-flex;
          align-items: center;
          gap: 0.5rem;
          text-decoration: underline;
          text-underline-offset: 2px;
        }

        .am-status-dot {
          width: 9px;
          height: 0.5625rem;
          border: 2px solid ${colors.primaryBlue};
          border-radius: 50%;
          flex-shrink: 0;
        }

        .am-empty {
          height: 6.25rem !important;
          text-align: center;
          color: ${colors.textSecondary} !important;
        }

        .am-error { margin: 0 0 0.75rem; padding: 0.625rem 0.875rem; color: #9f1d1d; background: #fff1f0; border: 1px solid #f0b6b1; border-radius: 8px; }

        .am-footer {
          display: flex;
          align-items: center;
          justify-content: space-between;
          flex-wrap: wrap;
          gap: 0.75rem;
          padding: 0.75rem 1.25rem;
          color: ${colors.textSecondary};
          font-size: ${typography.caption.fontSize};
          line-height: ${typography.caption.lineHeight};
          border-top: 1px solid ${colors.border};
        }

        .am-pagination { display: flex; align-items: center; gap: 0.5rem; }
        .am-pagination button, .am-pagination select { min-height: 2.125rem; padding: 0 0.625rem; color: ${colors.textPrimary}; border: 1px solid ${colors.border}; border-radius: 6px; background: ${colors.surface}; font: inherit; cursor: pointer; }
        .am-pagination button[aria-current="page"] { color: white; background: ${colors.primaryBlue}; border-color: ${colors.primaryBlue}; }
        .am-pagination button:disabled { opacity: .5; cursor: default; }
        .am-pagination label { display: flex; align-items: center; gap: 0.375rem; white-space: nowrap; }

        @media (max-width: 1100px) {
          .am-toolbar {
            align-items: flex-start;
            flex-direction: column;
          }

          .am-filters {
            gap: 0.625rem;
          }
        }

        @media (max-width: 600px) {
          .am-header {
            align-items: stretch;
            flex-direction: column;
            margin-bottom: 0.75rem;
          }

          .am-title {
            font-size: 1.25rem;
            line-height: 1.25;
          }

          .am-header-actions {
            width: 100%;
          }

          .am-export-btn {
            flex: 1;
            padding: 0 0.75rem;
          }

          .am-filter-card {
            margin-bottom: 0.75rem;
          }

          .am-toolbar {
            padding: 0.75rem 1rem;
          }

          .am-filters {
            width: 100%;
            flex-direction: column;
            align-items: stretch;
          }

          .am-date,
          .am-department {
            width: 100%;
          }

          .am-date {
            gap: 0.3125rem;
            padding: 0 0.5rem;
          }

          .am-date input {
            font-size: ${typography.caption.fontSize};
          }

          .am-search {
            width: 100%;
          }
        }

        @media print {
          body * {
            visibility: hidden;
          }

          .am-header,
          .am-header .am-title,
          .am-table-card,
          .am-table-card * {
            visibility: visible;
          }

          .am-header-actions {
            display: none;
          }

          .am-header {
            position: static;
            margin-bottom: 0.625rem;
          }

          .am-filter-card {
            display: none;
          }

          .am-table-card {
            position: static;
            width: 100%;
            border: 0;
            box-shadow: none;
          }

          .am-table-wrap {
            max-height: none;
            overflow: visible;
          }

          .am-table {
            min-width: 0;
            font-size: 0.625rem;
          }

          .am-table th {
            position: static;
            height: auto;
            padding: 0.375rem 0.25rem;
            print-color-adjust: exact;
          }

          .am-table td {
            height: auto;
            padding: 0.4375rem 0.25rem;
          }

          .am-table .am-employee,
          .am-table .am-role {
            position: static;
            left: auto;
            width: auto;
            min-width: 0;
            max-width: none;
          }

          @page {
            size: landscape;
            margin: 10mm;
          }
        }
      `}</style>

      <div className="am-header">
        <h1 className="am-title">Attendance Master</h1>

        <div className="am-header-actions">
          <button type="button" className="am-export-btn" onClick={() => exportReport("xlsx")} disabled={Boolean(exporting) || loading}>
            <Download size={16} />
            <span>{exporting === "xlsx" ? "Exporting…" : "Export Excel"}</span>
          </button>

          <button
            type="button"
            className="am-export-btn"
            onClick={() => exportReport("pdf")} disabled={Boolean(exporting) || loading}
          >
            <FileText size={16} />
            <span>{exporting === "pdf" ? "Exporting…" : "Export PDF"}</span>
          </button>
        </div>
      </div>

      <section className="am-filter-card">
        <div className="am-toolbar">
          <div className="am-filters">
            <div className="am-date">
              <CalendarDays size={18} />

              <input
                type="date"
                aria-label="Start date"
                value={startDate}
                max={endDate}
                onChange={(event) => setStartDate(event.target.value)}
              />

              <span className="am-arrow">→</span>

              <input
                type="date"
                aria-label="End date"
                value={endDate}
                max={endDefault}
                min={startDate}
                onChange={(event) => setEndDate(event.target.value)}
              />
            </div>

            <div className="am-department">
              <select
                aria-label="Choose Branch"
                value={branch}
                onChange={(event) => setBranch(event.target.value)}
                disabled={Boolean(branchError)}
              >
                <option value="">Choose Branch</option>
                {branches.map((item) => <option key={item.id} value={item.id}>{item.name}</option>)}
              </select>

              <ChevronDown size={19} />
            </div>

            <input
              type="text"
              className="am-search-input"
              placeholder="Search employee..."
              aria-label="Search employee"
              value={searchText}
              onChange={(event) => setSearchText(event.target.value)}
              onKeyDown={(event) => {
                if (event.key === "Enter") handleSearch();
              }}
            />

            <button
              type="button"
              className="am-button am-search"
              onClick={handleSearch}
            >
              Search
            </button>
          </div>
        </div>
      </section>

      {branchError && <div role="alert" className="am-error">{branchError}</div>}
      {error && !loading && <div role="alert" className="am-error">{error}</div>}
      <section className="am-table-card">
        <div className="am-table-wrap">
          <table className="am-table">
            <thead>
              <tr>
                <th className="am-employee">
                  <EmployeeStyleColumnHeader label="Employee" column="employee" sort={sort} onSort={handleSortTo} sortOptions={[{ field: "employee_name", label: "Employee Name wise", hint: "Sort Alphabetically A → Z" }, { field: "employee_code", label: "Employee Code wise", hint: "Sort Alphanumerically A → Z" }]} options={employeeOptions} filterValue={columnFilters.employee} onFilterChange={handleColumnFilter} />
                </th>

                <th className="am-role">
                  <EmployeeStyleColumnHeader label="Roles" column="role" sort={sort} onSort={handleSortTo} sortOptions={[{ field: "designation", label: "Roles wise", hint: "Sort Alphabetically A → Z" }]} options={roleOptions} filterValue={columnFilters.role} onFilterChange={handleColumnFilter} />
                </th>

                <th>Date</th>

                <th>Day</th>
                <th>First Punch</th>
                <th>Last Punch</th>

                <th>
                  Total
                  <br />
                  Working Hours
                </th>

                <th>Late</th>
                <th>Early Out</th>

                <th>
                  Total
                  <br />
                  Break Hours
                </th>

                <th>
                  <EmployeeStyleColumnHeader label="Status" column="status" sort={sort} onSort={handleSortTo} sortOptions={[{ field: "classification", label: "Status wise", hint: "Sort Alphabetically A → Z" }]} options={statusOptions} filterValue={columnFilters.status} onFilterChange={handleColumnFilter} />
                </th>
              </tr>
            </thead>

            <tbody>
              {loading ? (
                <tr><td colSpan={11} className="am-empty">Loading attendance records…</td></tr>
              ) : displayRows.length > 0 ? (
                displayRows.map((row) => (
                  <tr key={`${row.id}-${row.date}`}>
                    <td className="am-employee">
                      <div className="am-employee-name">{row.employee}</div>
                      <div className="am-subtext">{row.id}</div>
                    </td>

                    <td className="am-role">
                      <div className="am-employee-name">{row.role}</div>
                      <div className="am-subtext">{row.department}</div>
                    </td>

                    <td>{row.date.split("-").reverse().join("-")}</td>

                    <td>{row.day}</td>
                    <td>{row.firstPunch === "-" ? "-" : <button type="button" className="am-log-link" onClick={() => openAttendanceLog(row)}>{row.firstPunch}</button>}</td>
                    <td>{row.lastPunch === "-" ? "-" : <button type="button" className="am-log-link" onClick={() => openAttendanceLog(row)}>{row.lastPunch}</button>}</td>
                    <td>{row.workingHours}</td>
                    <td>{row.late}</td>
                    <td>{row.earlyOut}</td>
                    <td>{row.breakHours}</td>

                    <td>
                      <button type="button" className="am-status am-log-link" onClick={() => openAttendanceLog(row)}>
                        {row.status}
                        {row.missingPunch && " ⚠️"}

                        {row.status === "Absent" && row.hasPunch && (
                          <AlertTriangle size={15} fill="#fbbf24" color="#b45309" aria-label="Incomplete shift" />
                        )}

                        {row.firstPunch === "-" && (
                          <span className="am-status-dot" />
                        )}
                      </button>
                    </td>
                  </tr>
                ))
              ) : (
                <tr>
                  <td colSpan={11} className="am-empty">
                    {error || "No attendance records found."}
                  </td>
                </tr>
              )}
            </tbody>
          </table>
        </div>

        <div className="am-footer">
          <span>Showing {count === 0 ? 0 : (page - 1) * pageSize + 1}–{Math.min(page * pageSize, count)} of {count} Results</span>
          <div className="am-pagination">
            <label>Rows per page
              <select aria-label="Rows per page" value={pageSize} onChange={(event) => { setPageSize(Number(event.target.value)); setPage(1); }}>
                {[10, 25, 50, 100].map((size) => <option key={size} value={size}>{size} / Page</option>)}
              </select>
            </label>
            <button type="button" disabled={page <= 1 || loading} onClick={() => setPage((current) => current - 1)}>Previous</button>
            {Array.from(new Set([1, page - 1, page, page + 1, totalPages])).filter((number) => number >= 1 && number <= totalPages).sort((first, second) => first - second).map((number) => (
              <button type="button" key={number} aria-current={number === page ? "page" : undefined} disabled={loading} onClick={() => setPage(number)}>{number}</button>
            ))}
            <button type="button" disabled={page >= totalPages || loading} onClick={() => setPage((current) => current + 1)}>Next</button>
          </div>
        </div>
      </section>
      <AttendanceLogDrawer open={Boolean(logContext)} context={logContext} onClose={() => setLogContext(null)} onChanged={() => setRefreshKey((value) => value + 1)} />
      <style>{`.am-log-link{padding:0;border:0;background:transparent;color:inherit;font:inherit;text-align:left;text-decoration:underline;text-underline-offset:2px;cursor:pointer}.am-log-link:focus-visible{outline:2px solid ${colors.focusRing};outline-offset:2px;border-radius:2px}`}</style>
    </div>
  );
}
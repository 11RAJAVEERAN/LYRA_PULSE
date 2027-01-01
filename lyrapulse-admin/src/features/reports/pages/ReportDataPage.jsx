import { useEffect, useMemo, useState } from 'react'
import { CalendarDays, ChevronDown as SortDown, ChevronUp, ChevronsUpDown, Download, FileText, Search } from 'lucide-react'
import { colors, palette } from '../../../theme/colors'
import { typography } from '../../../theme/typography'
import { ReportTableStyles } from '../components/ReportTableStyles'
import { downloadReport, reportsApi } from '../api/reportsApi'
import { AttendanceLogDrawer } from '../../attendance/components/attendance-log/AttendanceLogDrawer'
import { attendanceApi } from '../../attendance/api/attendanceApi'
import { ColumnHeader } from '../../employees/components/ColumnHeader'
import { NONE, fullName } from '../../employees/employeeColumns'
import apiClient from '../../../services/apiClient'

const REPORT_COLUMNS = {
  'daily-punch': [
    { key: 'name', label: 'Employee', sort: 'employee_name' },
    { key: 'role', label: 'Roles', sort: 'designation' },
    { key: 'branch', label: 'Branch' },
  ],
  'shift-wise': [
    { key: 'name', label: 'Employee', sort: 'employee_name' },
    { key: 'role', label: 'Roles', sort: 'designation' },
    { key: 'date', label: 'Date' }, { key: 'day', label: 'Day' },
    { key: 'shift', label: 'Shift' }, { key: 'from', label: 'From' },
    { key: 'to', label: 'To' }, { key: 'break_from', label: 'Break From' },
    { key: 'break_to', label: 'Break To' }, { key: 'first_punch', label: 'First Punch' },
    { key: 'last_punch', label: 'Last Punch' },
    { key: 'total_working_display', label: 'Total Working Hours' },
    { key: 'total_break_display', label: 'Total Break Hours' },
    { key: 'primary_status', label: 'Status' },
  ],
  'working-hours': [
    { key: 'name', label: 'Employee', sort: 'employee_name' },
    { key: 'role', label: 'Roles', sort: 'designation' },
    { key: 'total_working_display', label: 'Total Working Hours' },
    { key: 'total_break_display', label: 'Total Break Hours' },
    { key: 'late_days', label: 'Late Days' }, { key: 'early_out_days', label: 'Early Out Days' },
  ],
  muster: [
    { key: 'name', label: 'Employee', sort: 'employee_name' },
    { key: 'role', label: 'Roles', sort: 'designation' },
    { key: 'full_days', label: 'Full Days' }, { key: 'half_days', label: 'Half Days' },
    { key: 'absent_days', label: 'Absent Days' }, { key: 'week_off_days', label: 'Week Off' },
    { key: 'exception_days', label: 'Exception Days' },
    { key: 'leave_days', label: 'Leaves' }, { key: 'holiday_days', label: 'Holidays' },
  ],
  'branch-wise-punch': [
    { key: 'name', label: 'Employee', sort: 'employee_name' },
    { key: 'role', label: 'Roles', sort: 'designation' },
    { key: 'branch', label: 'Branch' },
  ],
  'leave-taken': [
    { key: 'name', label: 'Employee', sort: 'employee_name' },
    { key: 'role', label: 'Roles' }, { key: 'leave_type', label: 'Leave Type' },
    { key: 'start_date', label: 'From Date' }, { key: 'end_date', label: 'To Date' },
    { key: 'days', label: 'Days' }, { key: 'status', label: 'Status' },
  ],
}

const formatMinutes = (value) => {
  if (value == null || !Number.isFinite(Number(value))) return '-'
  const totalMinutes = Math.max(0, Math.floor(Number(value)))
  const hours = Math.floor(totalMinutes / 60)
  const minutes = totalMinutes % 60
  if (hours && minutes) return `${hours}h ${minutes}m`
  if (hours) return `${hours}h`
  return `${minutes}m`
}

// Keep Employee and Roles pinned while the report's remaining columns scroll horizontally.
const STICKY_REPORTS = ['daily-punch', 'shift-wise', 'working-hours', 'muster', 'branch-wise-punch', 'leave-taken']

const todayIso = () => {
  const today = new Date()
  return `${today.getFullYear()}-${String(today.getMonth() + 1).padStart(2, '0')}-${String(today.getDate()).padStart(2, '0')}`
}
const monthStartIso = () => {
  const date = new Date()
  date.setDate(1)
  return `${date.getFullYear()}-${String(date.getMonth() + 1).padStart(2, '0')}-${String(date.getDate()).padStart(2, '0')}`
}
const showDate = (value) => value ? String(value).split('-').reverse().join('-') : '-'
const formatPunchTime = (value) => value
  ? new Date(value).toLocaleTimeString('en-US', { hour: '2-digit', minute: '2-digit', hour12: true }).replace(/\s(am|pm)$/i, (match) => match.toUpperCase())
  : ''
const dailyPunchStatus = (calculation) => {
  const code = String(calculation?.primary_status ?? '').toUpperCase()
  if (calculation?.is_missing_punch || code === 'MISSING_PUNCH') return { label: 'Missing Punch ⚠️', tone: 'warning' }
  if (code === 'FD' || code === 'FULL_DAY') return { label: 'FD', tone: 'full' }
  if (code === 'HD' || code === 'HALF_DAY') return { label: 'HD', tone: 'half' }
  if (code === 'A' || code === 'ABSENT') return { label: 'Absent', tone: 'absent' }
  if (code === 'WO' || code === 'WEEK_OFF' || code === 'WEEKOFF') return { label: 'Weekly Off', tone: 'off' }
  if (code === 'L' || code === 'LEAVE' || code === 'ON_LEAVE' || code === 'APPROVED_LEAVE') return { label: 'Leave', tone: 'leave' }
  return calculation?.primary_status_display || code ? { label: calculation?.primary_status_display || code, tone: 'default' } : null
}
const showValue = (value) => {
  if (value === null || value === undefined || value === '') return '-'
  if (typeof value === 'string' && /missing[ _-]*punch/i.test(value) && !value.includes('⚠️')) return `${value} ⚠️`
  return value
}
const listData = (response) => {
  const data = response.data?.data ?? response.data
  return Array.isArray(data) ? data : []
}
const SHIFT_HEADER_COLUMNS = {
  name: {
    id: 'employee_name', filterId: 'employees', label: 'Employee', filter: 'select', sort: true,
    sortOptions: [
      { id: 'employee_name', label: 'Employee Name wise', hint: 'Sort Alphabetically A → Z' },
      { id: 'employee_code', label: 'Employee Code wise', hint: 'Sort Alphanumerically A → Z' },
    ],
  },
  role: { id: 'designation', filterId: 'roles', label: 'Roles', filter: 'select', sort: true },
  date: { id: 'attendance_date', filterId: 'date', label: 'Date', filter: 'date', sort: true },
  shift: { id: 'shift', filterId: 'shifts', label: 'Shift', filter: 'select', sort: true },
}

export default function ReportDataPage({ report, title }) {
  const [fromDate, setFromDate] = useState(monthStartIso())
  const [toDate, setToDate] = useState(todayIso())
  const [branch, setBranch] = useState('')
  const [search, setSearch] = useState('')
  const [filters, setFilters] = useState({ start_date: monthStartIso(), end_date: todayIso(), branch: '', search: '' })
  const [branches, setBranches] = useState([])
  const [dates, setDates] = useState([])
  const [rows, setRows] = useState([])
  const [filterOptions, setFilterOptions] = useState({ employees: [], roles: [], dates: [], shifts: [] })
  const [employeeFilterRows, setEmployeeFilterRows] = useState([])
  const [designationFilterRows, setDesignationFilterRows] = useState([])
  const [columnFilters, setColumnFilters] = useState({})
  const [count, setCount] = useState(0)
  const [page, setPage] = useState(1)
  const [pageSize, setPageSize] = useState(10)
  const [totalPages, setTotalPages] = useState(1)
  const [sort, setSort] = useState({ field: 'employee_name', descending: false })
  const [loading, setLoading] = useState(true)
  const [branchError, setBranchError] = useState('')
  const [error, setError] = useState('')
  const [notice, setNotice] = useState('')
  const [exporting, setExporting] = useState('')
  const [refreshKey, setRefreshKey] = useState(0)
  const [logContext, setLogContext] = useState(null)
  const [dailyPunchAttendanceRows, setDailyPunchAttendanceRows] = useState({})
  const [dailyPunchAttendanceError, setDailyPunchAttendanceError] = useState('')

  useEffect(() => {
    if (report !== 'daily-punch') return undefined
    const controller = new AbortController()
    setDailyPunchAttendanceRows({})
    setDailyPunchAttendanceError('')
    const loadPunchRows = async () => {
      const params = { start_date: filters.start_date, end_date: filters.end_date, page: 1, page_size: 100 }
      if (filters.branch) params.branch = filters.branch
      if (filters.search) params.search = filters.search
      const firstPage = await attendanceApi.list(params, controller.signal)
      const attendancePages = [firstPage.results ?? []]
      const pageCount = Number(firstPage.total_pages ?? 1)
      if (pageCount > 1) {
        const remainingPages = await Promise.all(Array.from({ length: pageCount - 1 }, (_, index) =>
          attendanceApi.list({ ...params, page: index + 2 }, controller.signal),
        ))
        attendancePages.push(...remainingPages.map((pageData) => pageData.results ?? []))
      }
      return attendancePages.flat()
    }
    loadPunchRows()
      .then((attendanceRows) => {
        if (controller.signal.aborted) return
        const byEmployeeAndDate = {}
        attendanceRows.forEach((attendanceRow) => {
          const employeeId = attendanceRow.employee?.id
          if (employeeId == null || !attendanceRow.attendance_date) return
          const employeeKey = String(employeeId)
          byEmployeeAndDate[employeeKey] ??= {}
          byEmployeeAndDate[employeeKey][attendanceRow.attendance_date] = attendanceRow
        })
        setDailyPunchAttendanceRows(byEmployeeAndDate)
      })
      .catch((requestError) => {
        if (!controller.signal.aborted) setDailyPunchAttendanceError(requestError.response?.data?.message || 'Punch details could not be loaded.')
      })
    return () => controller.abort()
  }, [filters, refreshKey, report])

  useEffect(() => {
    const controller = new AbortController()
    reportsApi.branches(controller.signal)
      .then((data) => setBranches(Array.isArray(data) ? data : []))
      .catch((requestError) => {
        if (requestError.name !== 'CanceledError') setBranchError('Branch options could not be loaded.')
      })
    return () => controller.abort()
  }, [])

  useEffect(() => {
    if (!STICKY_REPORTS.includes(report)) return undefined
    let active = true
    Promise.all([apiClient.get('/employees/'), apiClient.get('/designations/')])
      .then(([employeeResponse, designationResponse]) => {
        if (!active) return
        setEmployeeFilterRows(listData(employeeResponse))
        setDesignationFilterRows(listData(designationResponse))
      })
      .catch(() => {
        // Keep the report-provided choices as a fallback if directory options are unavailable.
      })
    return () => { active = false }
  }, [report])

  useEffect(() => {
    const controller = new AbortController()
    const params = { ...filters, page, page_size: pageSize, ordering: `${sort.descending ? '-' : ''}${sort.field}` }
    if (report === 'shift-wise') {
      Object.entries(columnFilters).forEach(([key, value]) => {
        if (key === 'date') {
          if (value.from) params.date_from = value.from
          if (value.to) params.date_to = value.to
        } else if (value?.length) params[key] = value.join(',')
      })
    }
    if (!params.branch) delete params.branch
    if (!params.search) delete params.search
    const clientFilters = ['working-hours', 'muster'].includes(report) ? columnFilters : {}
    const clientFiltered = Boolean(clientFilters.employees?.length || clientFilters.roles?.length)
    // Working-hours and muster have no employee/role filters, so while one is active
    // every page is fetched and filtered/paginated here. The backend is left untouched.
    const loadRows = async () => {
      if (!clientFiltered) return reportsApi.list(report, params, controller.signal)
      const base = { ...params, page_size: 100 }
      const first = await reportsApi.list(report, { ...base, page: 1 }, controller.signal)
      let all = first.results ?? []
      for (let next = 2; next <= (first.total_pages ?? 1); next += 1) {
        const more = await reportsApi.list(report, { ...base, page: next }, controller.signal)
        all = all.concat(more.results ?? [])
      }
      const matches = all.filter((row) => (!clientFilters.employees?.length || clientFilters.employees.includes(String(row.id)))
        && (!clientFilters.roles?.length || clientFilters.roles.includes(row.role ? `name:${String(row.role).trim().toLowerCase()}` : NONE)))
      const pages = Math.max(1, Math.ceil(matches.length / pageSize))
      const start = (Math.min(page, pages) - 1) * pageSize
      return { ...first, results: matches.slice(start, start + pageSize), count: matches.length, total_pages: pages }
    }
    setLoading(true)
    setError('')
    loadRows()
      .then((data) => {
        setRows(data.results ?? [])
        if (report === 'shift-wise') setFilterOptions(data.filter_options ?? { employees: [], roles: [], dates: [], shifts: [] })
        setDates(data.dates ?? [])
        setCount(data.count ?? 0)
        setTotalPages(data.total_pages ?? 1)
        setNotice(data.source_available === false ? data.message : data.leave_holiday_source_available === false && report !== 'muster' ? 'Leave and holiday totals are unavailable because this project has no persisted leave or holiday records.' : '')
      })
      .catch((requestError) => {
        if (requestError.name !== 'CanceledError') {
          setRows([])
          setCount(0)
          setError(requestError.response?.data?.message || requestError.response?.data?.detail || 'Could not load this report. Please try again.')
        }
      })
      .finally(() => { if (!controller.signal.aborted) setLoading(false) })
    return () => controller.abort()
  }, [filters, page, pageSize, report, sort, refreshKey, columnFilters])

  const columns = useMemo(() => {
    const base = (REPORT_COLUMNS[report] ?? []).filter((column) => !(report === 'daily-punch' && column.key === 'branch'))
    const datesColumn = dates.map((date, index) => ({
      key: `day-${index}`,
      label: ['daily-punch', 'working-hours', 'muster'].includes(report)
        ? showDate(date)
        : `${showDate(date)} (${new Date(`${date}T12:00:00`).toLocaleDateString('en-US', { weekday: 'short' })})`,
      value: (row) => {
        const calculation = row.calculations?.[index]
        const status = calculation?.primary_status_display ?? calculation?.primary_status ?? row.values?.[index]
        if (report === 'daily-punch') {
          return row.values?.[index] ?? '-'
        }
        if (report === 'muster') {
          const statusCode = String(calculation?.primary_status ?? row.values?.[index] ?? status ?? '').toUpperCase()
          if (calculation?.is_missing_punch || statusCode === 'MISSING_PUNCH') return 'A ⚠️'
          if (statusCode === 'FD' || statusCode === 'FULL_DAY') return 'FD'
          if (statusCode === 'A' || statusCode === 'ABSENT') return 'A'
          if (statusCode === 'HD' || statusCode === 'HALF_DAY') return 'HD'
          if (['L', 'LEAVE', 'ON_LEAVE', 'APPROVED_LEAVE'].includes(statusCode)) return 'L'
          if (['WO', 'WEEK_OFF', 'WEEKOFF'].includes(statusCode)) return 'WO'
        }
        if (report === 'working-hours') {
          if (calculation?.is_missing_punch || calculation?.primary_status === 'MISSING_PUNCH') return '0h ⚠️'
          if (/absent/i.test(String(status ?? ''))) return '0h'
          const duration = row.values?.[index]
          return duration == null || duration === '' || duration === '-' ? '0h' : duration
        }
        const musterValue = report === 'muster' ? status : row.values?.[index]
        const flags = calculation ? [
          report === 'muster' || musterValue === calculation.primary_status ? null : status,
          calculation.is_late ? formatMinutes(calculation.late_minutes) : null,
          calculation.is_early_out ? formatMinutes(calculation.early_out_minutes) : null,
          calculation.is_missing_punch ? '⚠️' : null,
        ].filter(Boolean).join(' · ') : ''
        return [musterValue, flags].filter(Boolean).join(' · ')
      },
    }))
    if (report === 'daily-punch' || report === 'branch-wise-punch') return [...base, ...datesColumn]
    if (report === 'working-hours') return [...base, ...datesColumn]
    if (report === 'muster') return [...base, ...datesColumn]
    return base
  }, [dates, report])

  const employeePageOptions = useMemo(() => {
    if (report !== 'shift-wise') return filterOptions
    const eligible = employeeFilterRows.filter((employee) => !filters.branch || String(employee.branch ?? '') === String(filters.branch))
    const designationNames = new Map(designationFilterRows.map((designation) => [String(designation.id), designation.name]))
    const roleOptions = new Map()
    eligible.forEach((employee) => {
      if (employee.designation == null || employee.designation === '') roleOptions.set('0', [0, 'Unassigned'])
      else {
        const id = String(employee.designation)
        roleOptions.set(id, [Number(id), designationNames.get(id) ?? `Designation #${id}`])
      }
    })
    return {
      ...filterOptions,
      employees: employeeFilterRows.length
        ? eligible.map((employee) => [employee.id, fullName(employee) || employee.employee_code || `Employee #${employee.id}`, employee.employee_code ?? ''])
          .sort((left, right) => left[1].localeCompare(right[1], undefined, { numeric: true, sensitivity: 'base' }))
        : filterOptions.employees,
      roles: employeeFilterRows.length
        ? [...roleOptions.values()].sort((left, right) => left[1].localeCompare(right[1], undefined, { sensitivity: 'base' }))
        : filterOptions.roles,
    }
  }, [designationFilterRows, employeeFilterRows, filterOptions, filters.branch, report])

  // Employee / Roles pick-lists for the working-hours headers (same lists as the Employees page filters).
  const workingHoursOptions = useMemo(() => {
    if (!STICKY_REPORTS.includes(report)) return { employees: [], roles: [] }
    const byLabel = (left, right) => left.label.localeCompare(right.label, undefined, { numeric: true, sensitivity: 'base' })
    if (!employeeFilterRows.length) {
      const roles = new Map()
      rows.forEach((row) => { if (row.role) roles.set(`name:${String(row.role).trim().toLowerCase()}`, { value: `name:${String(row.role).trim().toLowerCase()}`, label: row.role }); else roles.set(NONE, { value: NONE, label: 'Unassigned' }) })
      return { employees: rows.map((row) => ({ value: String(row.id), label: row.name || row.employee_code, sublabel: row.employee_code ?? '' })).sort(byLabel), roles: [...roles.values()].sort(byLabel) }
    }
    const eligible = employeeFilterRows.filter((employee) => !filters.branch || String(employee.branch ?? '') === String(filters.branch))
    const designationNames = new Map(designationFilterRows.map((designation) => [String(designation.id), String(designation.name ?? '').trim()]))
    const roles = new Map()
    eligible.forEach((employee) => {
      if (employee.designation == null || employee.designation === '') { roles.set(NONE, { value: NONE, label: 'Unassigned' }); return }
      const name = designationNames.get(String(employee.designation))
      if (name) roles.set(`name:${name.toLowerCase()}`, { value: `name:${name.toLowerCase()}`, label: name })
    })
    return {
      employees: eligible.map((employee) => ({ value: String(employee.id), label: fullName(employee) || employee.employee_code || `Employee #${employee.id}`, sublabel: employee.employee_code ?? '' })).sort(byLabel),
      roles: [...roles.values()].sort(byLabel),
    }
  }, [designationFilterRows, employeeFilterRows, filters.branch, report, rows])

  const applyFilters = () => {
    const days = (Date.parse(`${toDate}T00:00:00`) - Date.parse(`${fromDate}T00:00:00`)) / 86400000 + 1
    if (!fromDate || !toDate || fromDate > toDate || toDate > todayIso() || days > 92) {
      setError('Select a valid date range of up to 92 days ending today or earlier.')
      return
    }
    setFilters({ start_date: fromDate, end_date: toDate, branch, search: search.trim() })
    setPage(1)
  }

  const toggleSort = (field) => {
    setSort((current) => ({ field, descending: current.field === field ? !current.descending : false }))
    setPage(1)
  }

  const toggleShiftSort = (field) => {
    setSort((current) => current.field !== field
      ? { field, descending: false }
      : !current.descending ? { field, descending: true } : { field: 'employee_name', descending: false })
    setPage(1)
  }

  const setShiftSort = (field, direction) => {
    setSort(direction ? { field, descending: direction === 'desc' } : { field: 'employee_name', descending: false })
    setPage(1)
  }

  const exportReport = async (format) => {
    setExporting(format)
    setError('')
    const params = { ...filters, export_format: format, ordering: `${sort.descending ? '-' : ''}${sort.field}` }
    if (report === 'shift-wise') {
      Object.entries(columnFilters).forEach(([key, value]) => {
        if (key === 'date') {
          if (value.from) params.date_from = value.from
          if (value.to) params.date_to = value.to
        } else if (value?.length) params[key] = value.join(',')
      })
    }
    if (!params.branch) delete params.branch
    if (!params.search) delete params.search
    try {
      const downloaded = await reportsApi.export(report, params)
      downloadReport(downloaded, `${report}.${format}`)
    } catch (requestError) {
      setError(requestError.response?.status ? 'The export could not be generated.' : 'Could not connect to the report service.')
    } finally {
      setExporting('')
    }
  }

  const renderCell = (row, column) => {
    let value = column.value ? column.value(row) : row[column.key]
    if (report === 'shift-wise' && column.key === 'primary_status') value = row.calculation?.primary_status_display ?? row.primary_status_display ?? value
    if (report === 'muster' && column.key === 'exception_days') value = row.exception_days ?? row.review_days ?? 0
    if (report === 'working-hours' && column.key === 'total_working_display' && (!value || value === '-')) value = '0h'
    if (report === 'working-hours' && column.key === 'late_days') value = row.calculations?.filter((item) => item.is_late).length ?? 0
    if (report === 'working-hours' && column.key === 'early_out_days') value = row.calculations?.filter((item) => item.is_early_out).length ?? 0
    if (report === 'attendance-master' && column.key === 'date') return showDate(value)
    if (report === 'shift-wise' && column.key === 'date') return showDate(value)
    if ((column.key === 'leave_days' || column.key === 'holiday_days') && value === null) return '-'
    return showValue(value)
  }

  const openAttendanceLog = (row, date) => {
    const employeeId = row.employee_id ?? row.employee?.id ?? row.id
    if (!employeeId || report === 'leave-taken') return
    const selectedDate = date ?? row.date ?? filters.start_date
    setLogContext({
      employeeId, employeeCode: row.employee_code ?? row.employee?.employee_code,
      employeeName: row.name ?? row.employee_name ?? row.employee?.name,
      branchId: row.branch_id ?? row.branch?.id ?? (typeof row.branch === 'number' ? row.branch : undefined) ?? (filters.branch || undefined),
      date: selectedDate, startDate: filters.start_date, endDate: filters.end_date,
    })
  }

  const attendanceCell = (row, column) => {
    const value = renderCell(row, column)
    if (report === 'daily-punch' && column.key === 'name') {
      return (
        <div className="wh-stack">
          <span className="wh-primary">{value}</span>
          {row.employee_code ? <span className="wh-sub">{row.employee_code}</span> : null}
        </div>
      )
    }
    if (column.key === 'name') {
      return (
        <div className="wh-stack">
          <button type="button" className="rd-log-link wh-name wh-primary" onClick={() => openAttendanceLog(row)}>{value}</button>
          {row.employee_code ? <span className="wh-sub">{row.employee_code}</span> : null}
        </div>
      )
    }
    if (column.key === 'role') {
      return (
        <div className="wh-stack">
          <span className="wh-primary">{showValue(row.role)}</span>
          {row.department ? <span className="wh-sub">{row.department}</span> : null}
        </div>
      )
    }
    if (report === 'leave-taken') return value
    const dayMatch = /^day-(\d+)$/.exec(column.key)
    if (dayMatch && report === 'daily-punch') {
      const index = Number(dayMatch[1])
      const date = dates[index]
      const calculation = row.calculations?.[index]
      const employeeId = String(row.employee_id ?? row.employee?.id ?? row.id ?? '')
      const attendanceDay = dailyPunchAttendanceRows[employeeId]?.[date]
      const sessions = attendanceDay?.sessions ?? []
      const punchEvents = sessions.flatMap((session, sessionIndex) => {
        const incomplete = !session.check_in_at || !session.check_out_at
        return [
          session.check_in_at ? { at: session.check_in_at, key: `${session.id ?? sessionIndex}-in`, missing: incomplete } : null,
          session.check_out_at ? { at: session.check_out_at, key: `${session.id ?? sessionIndex}-out`, missing: incomplete } : null,
        ].filter(Boolean)
      }).sort((left, right) => new Date(left.at) - new Date(right.at))
      const calculationMissing = Boolean(calculation?.is_missing_punch || attendanceDay?.calculation?.is_missing_punch)
      if (calculationMissing && punchEvents.length && !punchEvents.some((event) => event.missing)) punchEvents[punchEvents.length - 1].missing = true
      const fallbackTime = row.values?.[index]
      const status = dailyPunchStatus(calculation ?? {
        primary_status: attendanceDay?.classification,
        primary_status_display: attendanceDay?.classification_display,
      })
      if (punchEvents.length) {
        return <div className="daily-punch-times">{punchEvents.map((event) => <button type="button" className="rd-log-link daily-punch-time" key={event.key} onClick={() => openAttendanceLog(row, date)}>{formatPunchTime(event.at)}{event.missing ? <span className="daily-punch-warning" title="Missing Punch" aria-label="Missing Punch">⚠️</span> : null}</button>)}</div>
      }
      if (fallbackTime && fallbackTime !== '-') {
        return <div className="daily-punch-times"><button type="button" className="rd-log-link daily-punch-time" onClick={() => openAttendanceLog(row, date)}>{fallbackTime}{calculationMissing ? <span className="daily-punch-warning" title="Missing Punch" aria-label="Missing Punch">⚠️</span> : null}</button></div>
      }
      return status ? <button type="button" className={`rd-log-link daily-punch-empty-status is-${status.tone}`} onClick={() => openAttendanceLog(row, date)}>{status.label}</button> : '-'
    }
    if (dayMatch) return <button type="button" className="rd-log-link" onClick={() => openAttendanceLog(row, dates[Number(dayMatch[1])])}>{value}</button>
    if (report === 'shift-wise' && ['date', 'first_punch', 'last_punch'].includes(column.key)) {
      if (['first_punch', 'last_punch'].includes(column.key) && value === '-') return '-'
      return <button type="button" className="rd-log-link" onClick={() => openAttendanceLog(row, row.date)}>{value}</button>
    }
    if (column.key === 'name') return <button type="button" className="rd-log-link" onClick={() => openAttendanceLog(row)}>{value}</button>
    return value
  }

  return (
    <div className={`report-data-page${report === 'shift-wise' ? ' shift-wise-page' : ''}`}>
      <ReportTableStyles />
      <style>{`
        .report-data-page { width:100%; min-width:0; color:${colors.textPrimary}; font-family:${typography.fontFamily}; font-size:${typography.body2.fontSize}; }
        .report-data-page * { box-sizing:border-box; }
        .rd-header { display:flex; align-items:center; justify-content:space-between; flex-wrap:wrap; gap:0.75rem; margin-bottom:0.875rem; }
        .rd-title { margin:0; color:${colors.primary}; font-size:1.5rem; font-weight:700; line-height:1.25; }
        .rd-actions { display:flex; gap:0.5rem; }
        .rd-export,.rd-search { height:2.5rem; padding:0 0.875rem; display:inline-flex; align-items:center; gap:0.5rem; border:1px solid ${colors.border}; border-radius:8px; background:${palette?.lyra?.primaryGradient || colors.primaryBlue}; color:${colors.surface}; font:inherit; font-weight:600; cursor:pointer; }
        .rd-export:hover:not(:disabled),.rd-search:hover { box-shadow:inset 0 0 0 100vmax rgba(0, 0, 0, 0.22); }
        .rd-export:disabled { opacity:.55; cursor:default; }
        .rd-card { width:100%; margin-bottom:0.875rem; background:${colors.surface}; border:1px solid ${colors.border}; border-radius:10px; }
        .rd-filters { display:flex; align-items:center; flex-wrap:wrap; gap:0.5625rem; padding:1rem; }
        .rd-date { height:2.5rem; display:flex; align-items:center; gap:0.5rem; padding:0 0.625rem; border:1px solid ${colors.border}; border-radius:7px; }
        .rd-date input { width:8.4375rem; border:0; outline:0; color:${colors.textPrimary}; background:transparent; font:inherit; }
        .rd-select,.rd-input { height:2.5rem; min-width:190px; padding:0 0.75rem; border:1px solid ${colors.border}; border-radius:7px; background:${colors.surface}; color:${colors.textPrimary}; font:inherit; }
        .rd-table-card { width:100%; overflow:hidden; border:1px solid ${colors.border}; border-radius:10px; background:${colors.surface}; }
        .rd-scroll { max-height:70vh; overflow:auto; }
        .rd-table { width:max-content; min-width:100%; border-collapse:separate; border-spacing:0; font-family:${typography.fontFamily}; font-size:${typography.body2.fontSize}; color:${colors.textPrimary}; }
        .rd-table th { position:sticky; top:0; z-index:2; min-height:2.5rem; padding:0.5rem 0.75rem; white-space:nowrap; background:${colors.infoBackground}; color:${colors.primary}; border-bottom:1px solid ${colors.border}; font-family:${typography.fontFamily}; font-size:0.8125rem; font-weight:600; letter-spacing:0; text-align:left; vertical-align:middle; }
        .rd-table td { height:4rem; padding:0.625rem 0.75rem; white-space:nowrap; background:${colors.surface}; color:${colors.textPrimary}; border-bottom:1px solid ${colors.border}; font-family:${typography.fontFamily}; font-size:${typography.body2.fontSize}; font-weight:450; line-height:${typography.body2.lineHeight}; vertical-align:middle; }
        .rd-table tbody tr:hover td { background:${colors.hover}; }
        .rd-table td.rd-employee { min-width:220px; }
        .rd-table td.rd-role { min-width:210px; }
        .rd-log-link { padding:0; border:0; background:transparent; color:inherit; font:inherit; text-align:left; text-decoration:underline; text-underline-offset:2px; cursor:pointer; }
        .rd-log-link:focus-visible { outline:2px solid ${colors.focusRing}; outline-offset:2px; border-radius:2px; }
        .daily-punch-times { display:flex; flex-direction:column; align-items:flex-start; gap:3px; min-width:105px; }
        .daily-punch-time { display:block; width:max-content; color:${colors.textPrimary}; font-variant-numeric:tabular-nums; line-height:1.35; white-space:nowrap; }
        .daily-punch-warning { margin-left:0.375rem; color:#d97706; font-size:0.95em; }
        .daily-punch-empty-status { font-weight:500; white-space:nowrap; text-decoration:underline; text-underline-offset:2px; }
        .daily-punch-empty-status.is-warning { color:#b45309; }
        .daily-punch-empty-status.is-absent,.daily-punch-empty-status.is-off { color:${colors.textPrimary}; }
        .rd-sort { display:flex; align-items:center; justify-content:space-between; gap:0.625rem; width:100%; padding:0; border:0; background:transparent; color:inherit; font:inherit; font-weight:inherit; cursor:pointer; }
        .rd-message { margin:0 0 0.75rem; padding:0.625rem 0.875rem; border-radius:8px; background:${colors.infoBackground}; color:${colors.textSecondary}; }
        .rd-error { color:#982020; background:#fff1f0; }
        .rd-empty { min-width:300px; height:6.25rem; text-align:center; color:${colors.textSecondary}; }
        .rd-footer { display:flex; align-items:center; justify-content:space-between; flex-wrap:wrap; gap:0.75rem; padding:0.75rem 1rem; border-top:1px solid ${colors.border}; color:${colors.textSecondary}; }
        .rd-pagination { display:flex; align-items:center; flex-wrap:wrap; gap:0.4375rem; }
        .rd-pagination button,.rd-pagination select { min-height:2.125rem; padding:0 0.625rem; border:1px solid ${colors.border}; border-radius:6px; background:${colors.surface}; color:${colors.textPrimary}; font:inherit; cursor:pointer; }
        .rd-pagination button[aria-current=page] { color:white; background:${colors.primaryBlue}; }
        .rd-pagination button:disabled { opacity:.5; cursor:default; }
        .report-data-page .wh-table { --wh-c1:220px; --wh-c2:210px; }
        .report-data-page .rd-scroll.wh-scroll { max-height:min(43.125rem, max(calc(100vh - 18.75rem), 28rem)); }
        .report-data-page .wh-table th { padding:0.5rem 0.75rem; font-size:0.8125rem; font-weight:600; letter-spacing:0; vertical-align:middle; }
        .report-data-page .wh-table td { padding:0.625rem 0.75rem; font-size:${typography.body2.fontSize}; font-weight:${typography.body2.fontWeight}; line-height:${typography.body2.lineHeight}; vertical-align:middle; }
        .report-data-page .wh-table tbody tr { height:4rem; }
        .report-data-page .wh-table tbody tr:hover td { background:${colors.hover}; }
        .report-data-page .wh-table thead th:nth-child(1), .report-data-page .wh-table td.wh-c1 { position:sticky; left:0; width:var(--wh-c1); min-width:var(--wh-c1); max-width:var(--wh-c1); }
        .report-data-page .wh-table thead th:nth-child(2), .report-data-page .wh-table td.wh-c2 { position:sticky; left:var(--wh-c1); width:var(--wh-c2); min-width:var(--wh-c2); max-width:var(--wh-c2); border-right:1px solid ${colors.border}; box-shadow:none; }
        .report-data-page .wh-table thead th:nth-child(1), .report-data-page .wh-table thead th:nth-child(2) { background:${colors.infoBackground}; }
        .report-data-page .wh-table tbody td.wh-c1, .report-data-page .wh-table tbody td.wh-c2 { background:${colors.surface}; }
        .report-data-page .wh-table tbody tr:hover td.wh-c1, .report-data-page .wh-table tbody tr:hover td.wh-c2 { background:${colors.hover}; }
        .report-data-page .wh-table thead th:nth-child(-n+2) { z-index:4; }
        .report-data-page .wh-table td.wh-c1, .report-data-page .wh-table td.wh-c2 { z-index:1; overflow:hidden; }
        .report-data-page .wh-stack { display:flex; flex-direction:column; min-width:0; }
        .report-data-page .wh-stack > * { display:block; max-width:100%; overflow:hidden; text-overflow:ellipsis; white-space:nowrap; line-height:1.35; }
        .report-data-page .wh-primary { font-size:${typography.subtitle2.fontSize}; font-weight:${typography.subtitle2.fontWeight}; line-height:${typography.subtitle2.lineHeight}; color:${colors.textPrimary}; }
        .report-data-page .rd-log-link.wh-name { text-decoration:none; }
        .report-data-page .rd-log-link.wh-name:hover { text-decoration:underline; text-underline-offset:2px; }
        .report-data-page .wh-sub { margin-top:3px; font-size:${typography.caption.fontSize}; font-weight:${typography.caption.fontWeight}; color:${colors.textSecondary}; line-height:${typography.caption.lineHeight}; font-variant-numeric:tabular-nums; }
        @media(max-width:700px) { .rd-header { align-items:flex-start; flex-direction:column; } .rd-filters { align-items:stretch; flex-direction:column; } .rd-date { justify-content:space-between; } .rd-date input { width:42%; } .rd-select,.rd-input,.rd-search { width:100%; } }
      `}</style>

      <header className="rd-header">
        <h1 className="rd-title">{title}</h1>
        <div className="rd-actions">
          <button className="rd-export" type="button" disabled={loading || Boolean(exporting)} onClick={() => exportReport('xlsx')}><Download size={16} />{exporting === 'xlsx' ? 'Exporting…' : 'Export Excel'}</button>
          <button className="rd-export" type="button" disabled={loading || Boolean(exporting)} onClick={() => exportReport('pdf')}><FileText size={16} />{exporting === 'pdf' ? 'Exporting…' : 'Export PDF'}</button>
        </div>
      </header>

      <section className="rd-card">
        <div className="rd-filters">
          <div className="rd-date"><CalendarDays size={17} /><input type="date" aria-label="From date" value={fromDate} max={toDate} onChange={(event) => setFromDate(event.target.value)} /><span>→</span><input type="date" aria-label="To date" value={toDate} min={fromDate} max={todayIso()} onChange={(event) => setToDate(event.target.value)} /></div>
          <select className="rd-select" aria-label="Choose Branch" value={branch} onChange={(event) => setBranch(event.target.value)} disabled={Boolean(branchError)}>
            <option value="">Choose Branch</option>{branches.map((item) => <option key={item.id} value={item.id}>{item.name}</option>)}
          </select>
          <input className="rd-input" aria-label="Search employee" placeholder="Search employee…" value={search} onChange={(event) => setSearch(event.target.value)} onKeyDown={(event) => { if (event.key === 'Enter') applyFilters() }} />
          <button className="rd-search" type="button" onClick={applyFilters}><Search size={16} />Search</button>
        </div>
      </section>

      {branchError && <div className="rd-message rd-error" role="alert">{branchError}</div>}
      {notice && <div className="rd-message" role="status">{notice}</div>}
      {error && !loading && <div className="rd-message rd-error" role="alert">{error}</div>}
      {report === 'daily-punch' && dailyPunchAttendanceError && <div className="rd-message rd-error" role="alert">{dailyPunchAttendanceError} Showing the report’s available punch summary.</div>}
      <section className="rd-table-card">
        <div className={`rd-scroll${STICKY_REPORTS.includes(report) ? ' wh-scroll' : ''}`}>
          <table className={`rd-table${report === 'shift-wise' ? ' shift-wise-table' : ''} wh-table`}>
            <thead><tr>{columns.map((column) => {
              const filterColumn = report === 'shift-wise' || STICKY_REPORTS.includes(report) ? SHIFT_HEADER_COLUMNS[column.key] : null
              const options = STICKY_REPORTS.includes(report) ? (filterColumn?.filterId === 'employees' ? workingHoursOptions.employees : filterColumn?.filterId === 'roles' ? workingHoursOptions.roles : undefined)
                : filterColumn?.filterId === 'employees' ? employeePageOptions.employees.map(([value, label, sublabel]) => ({ value: String(value), label, sublabel }))
                : filterColumn?.filterId === 'roles' ? employeePageOptions.roles.map(([value, label]) => ({ value: String(value), label }))
                  : filterColumn?.filterId === 'shifts' ? employeePageOptions.shifts.map(([value, label]) => ({ value: String(value), label }))
                    : filterColumn?.filterId === 'date' ? [...employeePageOptions.dates].sort().reverse().map((value) => ({ value, label: showDate(value) })) : undefined
              return filterColumn ? (
                <ColumnHeader key={column.key} component="th" column={filterColumn}
                  sort={{ id: sort.field, dir: sort.descending ? 'desc' : 'asc' }}
                  onSort={toggleShiftSort} onSortTo={setShiftSort}
                  filterId={filterColumn.filterId} filterValue={columnFilters[filterColumn.filterId]} options={options}
                  onFilterChange={(id, value) => { setColumnFilters((current) => { const next = { ...current }; if (value === undefined) delete next[id]; else next[id] = value; return next }); setPage(1) }} />
              ) : <th key={column.key}>{column.sort ? <button className="rd-sort" type="button" onClick={() => toggleSort(column.sort)}>{column.label}{sort.field === column.sort ? sort.descending ? <SortDown size={15} /> : <ChevronUp size={15} /> : <ChevronsUpDown size={15} />}</button> : column.label}</th>
            })}</tr></thead>
            <tbody>
              {loading ? <tr><td colSpan={columns.length} className="rd-empty">Loading report…</td></tr> : rows.length ? rows.map((row, rowIndex) => <tr key={`${row.employee_code ?? row.id ?? row.date}-${row.date ?? rowIndex}`}>{columns.map((column, columnIndex) => <td key={column.key} className={[column.key === 'name' ? 'rd-employee' : '', column.key === 'role' ? 'rd-role' : '', STICKY_REPORTS.includes(report) && columnIndex < 2 ? `wh-c${columnIndex + 1}` : ''].filter(Boolean).join(' ') || undefined}>{attendanceCell(row, column)}</td>)}</tr>) : <tr><td colSpan={columns.length} className="rd-empty">{report === 'leave-taken' ? 'No leave records found.' : 'No records found for this filter.'}</td></tr>}
            </tbody>
          </table>
        </div>
        <footer className="rd-footer">
          <span>Showing {count === 0 ? 0 : (page - 1) * pageSize + 1}–{Math.min(page * pageSize, count)} of {count} Results</span>
          <div className="rd-pagination">
            <label>Rows per page <select value={pageSize} aria-label="Rows per page" onChange={(event) => { setPageSize(Number(event.target.value)); setPage(1) }}>{[10, 25, 50, 100].map((size) => <option key={size} value={size}>{size}</option>)}</select></label>
            <button type="button" disabled={page <= 1 || loading} onClick={() => setPage((current) => current - 1)}>Previous</button>
            {Array.from(new Set([1, page - 1, page, page + 1, totalPages])).filter((number) => number >= 1 && number <= totalPages).sort((a, b) => a - b).map((number) => <button type="button" key={number} aria-current={page === number ? 'page' : undefined} disabled={loading} onClick={() => setPage(number)}>{number}</button>)}
            <button type="button" disabled={page >= totalPages || loading} onClick={() => setPage((current) => current + 1)}>Next</button>
          </div>
        </footer>
      </section>
      <AttendanceLogDrawer open={Boolean(logContext)} context={logContext} onClose={() => setLogContext(null)} onChanged={() => setRefreshKey((value) => value + 1)} />
    </div>
  )
}
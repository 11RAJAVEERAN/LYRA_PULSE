import { useMemo, useState } from 'react'
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import {
  Alert, Box, Button, Card, CardContent, Chip, CircularProgress, Dialog, DialogActions, DialogContent, DialogTitle,
  FormControl, FormControlLabel, Grid, IconButton, InputAdornment, InputLabel, Menu, MenuItem, Popover, Select,
  Pagination, Stack, Switch, Table, TableBody, TableCell, TableContainer, TableHead, TableRow, TextField,
  Tooltip, Typography,
} from '@mui/material'
import {
  ArrowDownward, ArrowUpward, FilterList, InfoOutlined, MoreVert, Tune, VisibilityOutlined,
} from '@mui/icons-material'
import { PageHeader } from '../../../components/common/PageHeader'
import { branchesApi } from '../../branches/api/branchesApi'
import { payrollApi } from '../api/payrollApi'

const unwrapList = (value) => Array.isArray(value) ? value : value?.results ?? []
const formatAmount = (value) => value == null || value === '' ? '—' : Number(value).toLocaleString('en-IN', { maximumFractionDigits: 2 })
const currencyColumns = new Set(['daily_wage', 'gross_wages', 'earned_wages', 'other_earnings', 'overtime', 'extras', 'gross_earnings', 'statutory_compliance', 'tds', 'penalties', 'other_deductions', 'finalized_amount', 'loan_advance', 'round_off', 'to_pay', 'balance_arrears', 'employer_contribution', 'gratuity', 'earned_ctc'])
const formatColumnValue = (key, value) => {
  if (!currencyColumns.has(key)) return formatAmount(value)
  if (value == null || value === '') return '—'
  return Number(value).toLocaleString('en-IN', { style: 'currency', currency: 'INR', maximumFractionDigits: 2 })
}
const warningBlocks = (warning) => typeof warning === 'object' ? Boolean(warning.blocking) : String(warning).startsWith('BLOCKING:')
const warningKey = (warning) => typeof warning === 'object' ? `${warning.code}:${warning.affected_field}:${(warning.dates || []).join(',')}` : warning
const getMonthRange = (date = new Date()) => {
  const year = date.getFullYear()
  const month = String(date.getMonth() + 1).padStart(2, '0')
  const lastDay = new Date(year, date.getMonth() + 1, 0).getDate()
  return { start: `${year}-${month}-01`, end: `${year}-${month}-${String(lastDay).padStart(2, '0')}` }
}
const daysInRange = (start, end) => {
  if (!start || !end) return 0
  return Math.max(0, Math.round((Date.parse(end) - Date.parse(start)) / 86400000) + 1) || 0
}
const errorText = (error) => {
  const data = error?.response?.data
  if (data?.errors) return Object.entries(data.errors).map(([key, value]) => `${key}: ${Array.isArray(value) ? value.join(' ') : value}`).join(' · ')
  if (data && typeof data === 'object') return Object.entries(data).map(([key, value]) => `${key}: ${Array.isArray(value) ? value.join(' ') : value}`).join(' · ')
  return error?.message || 'Request failed.'
}

const payrollColumns = [
  { key: 'full_days', label: 'Full Day', width: 105, value: (r) => r.full_days },
  { key: 'half_days', label: 'Half Day', width: 105, value: (r) => r.half_days },
  { key: 'off_days', label: 'Off Days', width: 105, value: (r) => r.off_days },
  { key: 'paid_leave', label: 'Paid Leaves', width: 115, value: (r) => r.paid_leave },
  { key: 'paid_days', label: 'Paid Days', width: 115, value: (r) => r.paid_days, tone: 'paid' },
  { key: 'unpaid_days', label: 'Unpaid Days', width: 120, value: (r) => r.unpaid_days, tone: 'unpaid' },
  { key: 'daily_wage', label: 'Daily Wage', width: 150, value: (r) => r.daily_wage },
  { key: 'gross_wages', label: 'Gross Wages', width: 155, value: (r) => r.gross_wages },
  { key: 'earned_wages', label: 'Earned Wages', width: 155, value: (r) => r.earned_wages, info: 'Monthly: daily wage × paid days. Hourly: recorded eligible hours × configured hourly rate.' },
  { key: 'other_earnings', label: 'Other Earnings', width: 155, value: (r) => r.other_earnings, adjustment: true },
  { key: 'overtime', label: 'Overtime', width: 135, value: (r) => r.overtime, adjustment: true },
  { key: 'extras', label: 'Extras', width: 125, value: (r) => r.extras, adjustment: true },
  { key: 'gross_earnings', label: 'Gross Earnings', width: 160, value: (r) => r.gross_earnings, info: 'Earned wages + approved other earnings + approved overtime + approved extras.' },
  { key: 'statutory_compliance', label: 'Statutory Compliance', width: 180, value: (r) => r.total_employee_compliance, info: 'Employee PF and ESIC configured for this employee.' },
  { key: 'tds', label: 'TDS', width: 95, value: (r) => r.deductions_breakdown?.tds, adjustment: true },
  { key: 'penalties', label: 'Penalties', width: 105, value: (r) => r.deductions_breakdown?.penalties, adjustment: true },
  { key: 'other_deductions', label: 'Other Deductions', width: 145, value: (r) => r.deductions_breakdown?.other_deductions, adjustment: true, info: 'Approved deduction adjustments not classified as TDS or Penalties.' },
  { key: 'finalized_amount', label: 'Finalized Amount', width: 165, value: (r) => Number(r.gross_earnings || 0) - Number(r.total_deductions || 0), info: 'Gross earnings less employee deductions. Employer contributions are excluded.' },
  { key: 'loan_advance', label: 'Loan & Advance', width: 145, value: (r) => r.loan_advance, adjustment: true },
  { key: 'round_off', label: 'Round Off', width: 115, value: (r) => r.round_off, adjustment: true },
  { key: 'to_pay', label: 'To Pay', width: 120, value: (r) => r.to_pay, info: 'Finalized amount − loan/advance + arrears + approved round off.' },
  { key: 'balance_arrears', label: 'Balance Arrears', width: 145, value: (r) => r.balance_arrears ?? r.arrears },
  { key: 'payment_method', label: 'Payment Method', width: 140, value: (r) => r.payment_method, text: true, info: 'Shows Bank Transfer when employee bank details are available.' },
  { key: 'employer_contribution', label: "Employer's Contribution", width: 190, value: (r) => r.total_employer_compliance, info: 'Employer PF and ESIC. This amount is not deducted from take-home pay.' },
  { key: 'gratuity', label: 'Gratuity', width: 110, value: () => null, info: 'No gratuity formula is configured.' },
  { key: 'earned_ctc', label: 'Earned CTC', width: 125, value: (r) => r.earned_ctc ?? r.gross_earnings },
]

const defaultVisible = payrollColumns.map((column) => column.key)
const readVisibleColumns = () => {
  try {
    const saved = JSON.parse(localStorage.getItem('lyra-pulse-payroll-columns') || 'null')
    return Array.isArray(saved) ? saved.filter((key) => defaultVisible.includes(key)) : defaultVisible
  } catch { return defaultVisible }
}

export function PayrollProcessingPage() {
  const queryClient = useQueryClient()
  const initialRange = getMonthRange()
  const [startDate, setStartDate] = useState(initialRange.start)
  const [endDate, setEndDate] = useState(initialRange.end)
  const [groupId, setGroupId] = useState('')
  const [branchId, setBranchId] = useState('')
  const [runId, setRunId] = useState('')
  const [previewCriteria, setPreviewCriteria] = useState(null)
  const [employee, setEmployee] = useState(null)
  const [page, setPage] = useState(0)
  const [pageSize, setPageSize] = useState(10)
  const [search, setSearch] = useState('')
  const [sort, setSort] = useState({ field: 'employee_name', direction: 'asc' })
  const [filterAnchor, setFilterAnchor] = useState(null)
  const [actionsAnchor, setActionsAnchor] = useState(null)
  const [columnSettings, setColumnSettings] = useState(null)
  const [visibleColumns, setVisibleColumns] = useState(readVisibleColumns)
  const [adjustmentOpen, setAdjustmentOpen] = useState(false)
  const [adjustmentForm, setAdjustmentForm] = useState({ kind: 'EARNING', component_name: '', amount: '', reason: '' })
  const [notice, setNotice] = useState('')

  const periodValid = Boolean(startDate && endDate && startDate >= '2000-01-01' && daysInRange(startDate, endDate) > 0)
  const groupsQuery = useQuery({ queryKey: ['payroll-groups-active'], queryFn: () => payrollApi.groups({ status: 'active', page_size: 100 }) })
  const branchesQuery = useQuery({ queryKey: ['payroll-run-branches'], queryFn: () => branchesApi.list({ status: 'active', page_size: 100 }) })
  const runsQuery = useQuery({ queryKey: ['payroll-runs', startDate, endDate, branchId], queryFn: () => payrollApi.runs({ start_date: startDate, end_date: endDate, ...(branchId ? { branch: branchId } : {}), page_size: 100 }), enabled: periodValid })
  const runQuery = useQuery({ queryKey: ['payroll-run', runId], queryFn: () => payrollApi.run(runId), enabled: Boolean(runId) })
  const eligibleQuery = useQuery({
    queryKey: ['payroll-eligible-employees', previewCriteria],
    queryFn: () => payrollApi.eligibleEmployees(previewCriteria),
    enabled: Boolean(previewCriteria),
  })
  const adjustmentsQuery = useQuery({ queryKey: ['payroll-adjustments', employee?.id], queryFn: () => payrollApi.adjustments(employee.id), enabled: Boolean(employee?.id && !employee?.payroll_preview) })
  const groups = unwrapList(groupsQuery.data)
  const runs = unwrapList(runsQuery.data)
  const run = runQuery.data
  const selectedGroupId = groupId || String(groups.find((item) => item.payroll_type === 'MONTHLY_COMPLIANCE')?.id || '')
  const selectedRecord = run?.records?.find((item) => item.id === employee?.id) || employee
  const eligibleRows = useMemo(() => unwrapList(eligibleQuery.data).map((item) => ({
    id: `eligible-${item.id}`, employee_id: item.id, employee_code: item.employee_code,
    employee_name: item.employee_name || item.display_name, department: item.department_name || item.department,
    designation: item.designation_name || item.designation, warnings: [], payroll_preview: true,
  })), [eligibleQuery.data])
  const records = useMemo(() => {
    const term = search.trim().toLowerCase()
    const source = run?.records?.length ? run.records : (previewCriteria ? eligibleRows : [])
    const filtered = source.filter((item) => !term || `${item.employee_code} ${item.employee_name} ${item.department} ${item.designation}`.toLowerCase().includes(term))
    const multiplier = sort.direction === 'asc' ? 1 : -1
    return [...filtered].sort((a, b) => String(a[sort.field] || '').localeCompare(String(b[sort.field] || ''), undefined, { numeric: true }) * multiplier)
  }, [run, previewCriteria, eligibleRows, search, sort])
  const refresh = async (id = runId) => {
    await queryClient.invalidateQueries({ queryKey: ['payroll-runs'] })
    if (id) await queryClient.invalidateQueries({ queryKey: ['payroll-run', String(id)] })
  }
  const createMutation = useMutation({
    mutationFn: () => payrollApi.createRun({ payroll_group_id: Number(selectedGroupId), start_date: startDate, end_date: endDate, branch_id: branchId ? Number(branchId) : null }),
    onSuccess: async (value) => { setPreviewCriteria(null); setRunId(String(value.id)); setActionsAnchor(null); await refresh(value.id) },
  })
  const calculateMutation = useMutation({ mutationFn: (id) => payrollApi.calculateRun(id), onSuccess: (_, id) => refresh(id) })
  const reviewMutation = useMutation({ mutationFn: (id) => payrollApi.reviewRun(id), onSuccess: (_, id) => refresh(id) })
  const recordMutation = useMutation({ mutationFn: (id) => payrollApi.reviewRecord(id), onSuccess: () => refresh() })
  const finalizeMutation = useMutation({ mutationFn: (id) => payrollApi.finalizeRun(id), onSuccess: (_, id) => refresh(id) })
  const adjustmentMutation = useMutation({
    mutationFn: () => payrollApi.addAdjustment(employee.id, adjustmentForm),
    onSuccess: async () => { setAdjustmentOpen(false); setAdjustmentForm({ kind: 'EARNING', component_name: '', amount: '', reason: '' }); await refresh() },
  })
  const adjustmentReviewMutation = useMutation({ mutationFn: ({ id, status }) => payrollApi.reviewAdjustment(id, status), onSuccess: () => refresh() })
  const busy = createMutation.isPending || calculateMutation.isPending || reviewMutation.isPending || recordMutation.isPending || finalizeMutation.isPending || adjustmentMutation.isPending || adjustmentReviewMutation.isPending
  const error = [groupsQuery.error, branchesQuery.error, runsQuery.error, runQuery.error, adjustmentsQuery.error, createMutation.error, calculateMutation.error, reviewMutation.error, recordMutation.error, finalizeMutation.error, adjustmentMutation.error, adjustmentReviewMutation.error].find(Boolean)
  const selectedRun = runs.find((item) => String(item.id) === String(runId))
  const canCreateRun = Boolean(selectedGroupId && periodValid && !selectedRun && !busy)

  const selectSearchRun = async () => {
    if (!periodValid) { setNotice('Select a valid start and end date.'); return }
    if (!selectedGroupId) { setNotice('Select a payroll group first.'); return }
    createMutation.reset()
    calculateMutation.reset()
    const scopeBranch = branchId || groups.find((item) => String(item.id) === String(selectedGroupId))?.branch
    const matching = runs.find((item) => String(item.payroll_group) === String(selectedGroupId) &&
      String(item.branch || '') === String(scopeBranch || '') && item.start_date === startDate && item.end_date === endDate)
    setPage(0)
    setPreviewCriteria(null)
    setNotice('Loading attendance, salary and payroll values from the backend…')
    try {
      const payrollRun = matching || await createMutation.mutateAsync()
      setRunId(String(payrollRun.id))
      if (!matching || ['DRAFT', 'PROCESSING', 'CALCULATED'].includes(payrollRun.status)) {
        await calculateMutation.mutateAsync(payrollRun.id)
      }
      setNotice('Payroll values are loaded from the backend. Review warnings before continuing.')
    } catch (requestError) {
      setNotice(`Could not load payroll values: ${errorText(requestError)}`)
    }
  }
  const toggleSort = (field) => setSort((current) => ({ field, direction: current.field === field && current.direction === 'asc' ? 'desc' : 'asc' }))
  const saveVisibleColumns = (next) => {
    setVisibleColumns(next)
    localStorage.setItem('lyra-pulse-payroll-columns', JSON.stringify(next))
  }
  const visiblePayrollColumns = payrollColumns.filter((column) => visibleColumns.includes(column.key))
  const action = (mutation, disabled) => (event) => { setActionsAnchor(null); if (!disabled && run) mutation.mutate(run.id); event?.stopPropagation() }

  return <>
    <PageHeader title="Monthly Payroll" subtitle="Review attendance, earnings, deductions and employer contributions for the selected payroll period." />
    {error ? <Alert severity="error" sx={{ mb: 1.5 }}>{errorText(error)}</Alert> : null}
    {notice ? <Alert severity="info" onClose={() => setNotice('')} sx={{ mb: 1.5 }}>{notice}</Alert> : null}

    <Card variant="outlined" sx={{ borderRadius: 1.5, overflow: 'hidden' }}>
      <CardContent sx={{ px: 2, py: 1.5, '&:last-child': { pb: 1.5 } }}>
        <Stack direction="row" justifyContent="space-between" alignItems="center" spacing={2} sx={{ mb: 1.5 }}>
          <Typography fontWeight={600}>Monthly Payroll</Typography>
          <Typography variant="caption" color="text.secondary" sx={{ textAlign: 'right' }}>
            <b>Note:</b> Underlined column titles open their settings. Attendance rules are managed in Attendance Rules.
          </Typography>
        </Stack>
        <Grid container spacing={1.5} alignItems="center">
          <Grid size={{ xs: 12, md: 2.1 }}><FormControl fullWidth size="small"><InputLabel>Payroll Group</InputLabel><Select label="Payroll Group" value={selectedGroupId} onChange={(event) => { setGroupId(event.target.value); setRunId(''); setPreviewCriteria(null) }}>
            {groups.filter((item) => item.payroll_type === 'MONTHLY_COMPLIANCE').map((item) => <MenuItem key={item.id} value={String(item.id)}>{item.name}</MenuItem>)}
            {groups.filter((item) => item.payroll_type !== 'MONTHLY_COMPLIANCE').map((item) => <MenuItem key={item.id} value={String(item.id)}>{item.name}</MenuItem>)}
          </Select></FormControl></Grid>
          <Grid size={{ xs: 12, md: 4.1 }}><Stack direction="row" alignItems="center" spacing={1}>
            <TextField fullWidth size="small" type="date" label="From date" InputLabelProps={{ shrink: true }} value={startDate} onChange={(event) => { setStartDate(event.target.value); setRunId(''); setPreviewCriteria(null) }} />
            <Typography variant="body2">→</Typography>
            <TextField fullWidth size="small" type="date" label="To date" InputLabelProps={{ shrink: true }} value={endDate} onChange={(event) => { setEndDate(event.target.value); setRunId(''); setPreviewCriteria(null) }} />
          </Stack></Grid>
          <Grid size={{ xs: 4, md: 0.7 }}><Typography variant="body2" color="text.secondary" sx={{ whiteSpace: 'nowrap' }}>{daysInRange(startDate, endDate)} Days</Typography></Grid>
          <Grid size={{ xs: 8, md: 1.3 }}><Button fullWidth variant="contained" disabled={!periodValid || !selectedGroupId || busy || runsQuery.isLoading} onClick={selectSearchRun}>Search</Button></Grid>
          <Grid size={{ xs: 12, md: 2 }}><FormControl fullWidth size="small"><InputLabel>Branch</InputLabel><Select label="Branch" value={branchId} onChange={(event) => { setBranchId(event.target.value); setRunId(''); setPreviewCriteria(null) }}><MenuItem value="">All branches</MenuItem>{unwrapList(branchesQuery.data).map((branch) => <MenuItem key={branch.id} value={String(branch.id)}>{branch.name}</MenuItem>)}</Select></FormControl></Grid>
          <Grid size={{ xs: 12, md: 1.8 }} sx={{ textAlign: { md: 'right' } }}>
            <Button variant="outlined" endIcon={<MoreVert />} onClick={(event) => setActionsAnchor(event.currentTarget)}>Actions</Button>
            <Menu anchorEl={actionsAnchor} open={Boolean(actionsAnchor)} onClose={() => setActionsAnchor(null)}>
              {!run ? <MenuItem disabled={!canCreateRun} onClick={() => createMutation.mutate()}>Create payroll run</MenuItem> : null}
              {run ? <MenuItem disabled={busy || run.status === 'FINALIZED'} onClick={action(calculateMutation, busy || run.status === 'FINALIZED')}>{run.revision ? 'Recalculate' : 'Calculate payroll'}</MenuItem> : null}
              {run ? <MenuItem disabled={busy || run.status !== 'CALCULATED'} onClick={action(reviewMutation, busy || run.status !== 'CALCULATED')}>Submit for review</MenuItem> : null}
              {run ? <MenuItem disabled={busy || run.status !== 'UNDER_REVIEW'} onClick={action(finalizeMutation, busy || run.status !== 'UNDER_REVIEW')}>Finalize payroll</MenuItem> : null}
              <MenuItem onClick={() => { saveVisibleColumns(defaultVisible); setActionsAnchor(null) }}>Reset columns</MenuItem>
            </Menu>
          </Grid>
        </Grid>
        <Typography variant="caption" color="text.secondary" sx={{ display: 'block', mt: 1.25 }}>
          <b>Note:</b> Finalized payroll periods cannot be selected again. Corrections require a separate revision workflow.
        </Typography>
      </CardContent>

      {groupsQuery.isLoading || branchesQuery.isLoading || runsQuery.isLoading || (runId && runQuery.isLoading)
        ? <Box sx={{ display: 'grid', placeItems: 'center', p: 5 }}><CircularProgress size={28} /></Box>
        : null}
      {!groupsQuery.isLoading && !groups.length ? <Alert severity="info" sx={{ m: 2 }}>Create and assign a Payroll Group before starting a payroll run.</Alert> : null}
      {run?.records?.some((record) => record.warnings?.length) ? <Alert severity="warning" sx={{ mx: 2, mb: 1 }}>Review each employee's warning details. Blocking items must be resolved before finalization; non-blocking items require review.</Alert> : null}

      {run || previewCriteria ? <>
        <TableContainer sx={{ maxHeight: 470, overflow: 'auto', borderTop: 1, borderColor: 'divider' }}>
          <Table stickyHeader size="small" sx={{ minWidth: 3400, tableLayout: 'fixed', '& .MuiTableCell-root': { borderColor: '#cbd5df', height: 62, py: 1, fontSize: 13, whiteSpace: 'nowrap', overflow: 'visible' }, '& .MuiTableHead-root .MuiTableCell-root': { height: 48, bgcolor: '#edf5fc', whiteSpace: 'nowrap', color: '#0f2c50' } }}>
            <TableHead><TableRow>
              <TableCell sx={{ width: 250, position: 'sticky', left: 0, zIndex: 5, bgcolor: '#edf5fc !important' }}>
                <Stack direction="row" alignItems="center" spacing={0.25}>
                  <Button size="small" onClick={() => toggleSort('employee_name')} sx={{ minWidth: 0, color: 'inherit', textTransform: 'none', p: 0, textDecoration: 'underline' }}>Employee</Button>
                  <IconButton size="small" onClick={() => toggleSort('employee_name')} aria-label="Sort employees">{sort.direction === 'asc' ? <ArrowUpward fontSize="inherit" /> : <ArrowDownward fontSize="inherit" />}</IconButton>
                  <IconButton size="small" onClick={(event) => setFilterAnchor(event.currentTarget)} aria-label="Filter employees"><FilterList fontSize="inherit" /></IconButton>
                </Stack>
              </TableCell>
              <TableCell sx={{ width: 250, position: 'sticky', left: 250, zIndex: 5, bgcolor: '#edf5fc !important' }}>
                <Button size="small" onClick={() => toggleSort('designation')} sx={{ minWidth: 0, color: 'inherit', textTransform: 'none', p: 0, textDecoration: 'underline' }}>Roles</Button>
                <IconButton size="small" onClick={() => toggleSort('designation')} aria-label="Sort roles">{sort.direction === 'asc' ? <ArrowUpward fontSize="inherit" /> : <ArrowDownward fontSize="inherit" />}</IconButton>
                <Tooltip title="Department is shown under the designation"><IconButton size="small" aria-label="Roles column information"><FilterList fontSize="inherit" /></IconButton></Tooltip>
              </TableCell>
              {visiblePayrollColumns.map((column) => <TableCell key={column.key} sx={{ width: column.width }}>
                <Stack direction="row" spacing={0.25} alignItems="center">
                  <Button size="small" onClick={() => setColumnSettings(column)} sx={{ minWidth: 0, color: 'inherit', textTransform: 'none', p: 0, fontWeight: 500, textDecoration: 'underline' }}>{column.label}</Button>
                  {column.info ? <Tooltip title={column.info}><InfoOutlined sx={{ fontSize: 15, color: 'text.secondary' }} /></Tooltip> : null}
                  {column.adjustment ? <Tooltip title="Click a row value to view or request an approved adjustment"><Tune sx={{ fontSize: 14, color: 'text.secondary' }} /></Tooltip> : null}
                </Stack>
              </TableCell>)}
              <TableCell sx={{ width: 80, textAlign: 'center' }}>Preview</TableCell>
            </TableRow></TableHead>
            <TableBody>
              {records.slice(page * pageSize, page * pageSize + pageSize).map((record, index) => <TableRow key={record.id} hover sx={{ bgcolor: index % 2 ? '#fafbfd' : '#fff' }}>
                <TableCell sx={{ width: 250, position: 'sticky', left: 0, zIndex: 2, bgcolor: index % 2 ? '#fafbfd' : '#fff' }}>
                  <Button onClick={() => setEmployee(record)} sx={{ display: 'block', textAlign: 'left', textTransform: 'none', color: 'text.primary', p: 0, minWidth: 0 }}>
                    <Typography fontSize={13} fontWeight={600} noWrap>{record.employee_name}</Typography><Typography variant="caption" color="text.secondary">{record.employee_code}</Typography>
                  </Button>
                  {record.warnings?.length ? <Chip size="small" color={record.warnings.some(warningBlocks) ? 'error' : 'warning'} label={`${record.warnings.length} warnings`} sx={{ height: 20, mt: 0.25 }} /> : null}
                </TableCell>
                <TableCell sx={{ width: 250, position: 'sticky', left: 250, zIndex: 2, bgcolor: index % 2 ? '#fafbfd' : '#fff' }}>
                  <Typography fontSize={13} fontWeight={600} noWrap>{record.designation || '—'}</Typography><Typography variant="caption" color="text.secondary" noWrap>{record.department || '—'}</Typography>
                </TableCell>
                {visiblePayrollColumns.map((column) => {
                  const value = column.value(record)
                  return <TableCell key={column.key} sx={{ bgcolor: column.tone === 'paid' ? '#effaf4' : column.tone === 'unpaid' ? '#fff3f3' : undefined }}>
                    {column.adjustment && run?.status === 'UNDER_REVIEW' ? <Button size="small" onClick={() => setEmployee(record)} sx={{ minWidth: 0, p: 0, textDecoration: 'underline', color: 'inherit', textTransform: 'none' }}>{formatColumnValue(column.key, value)}</Button> : column.text ? (value || '—') : formatColumnValue(column.key, value)}
                  </TableCell>
                })}
                <TableCell align="center"><Tooltip title="Preview payroll breakdown"><IconButton size="small" onClick={() => setEmployee(record)} aria-label={`Preview ${record.employee_name}`}><VisibilityOutlined fontSize="small" /></IconButton></Tooltip></TableCell>
              </TableRow>)}
              {!records.length ? <TableRow><TableCell colSpan={visiblePayrollColumns.length + 3} align="center" sx={{ py: 6, color: 'text.secondary' }}>{eligibleQuery.isLoading ? 'Loading group employees…' : 'No active employees are assigned to this payroll group for the selected branch.'}</TableCell></TableRow> : null}
            </TableBody>
          </Table>
        </TableContainer>
        <Stack direction="row" justifyContent="space-between" alignItems="center" sx={{ px: 2, minHeight: 58, borderTop: 1, borderColor: 'divider' }}>
          <Typography variant="body2" color="text.secondary">Showing {records.length ? `${page * pageSize + 1}–${Math.min((page + 1) * pageSize, records.length)} of ${records.length}` : '0'} Results</Typography>
          <Stack direction="row" alignItems="center" spacing={1}>
            <Typography variant="body2" color="text.secondary" sx={{ whiteSpace: 'nowrap' }}>Rows per page</Typography>
            <FormControl size="small" sx={{ minWidth: 82 }}><Select value={pageSize} onChange={(event) => { setPageSize(Number(event.target.value)); setPage(0) }}>{[10, 25, 50].map((size) => <MenuItem key={size} value={size}>{size}</MenuItem>)}</Select></FormControl>
            <Button size="small" variant="outlined" disabled={page === 0} onClick={() => setPage((value) => Math.max(0, value - 1))}>Previous</Button>
            <Pagination count={Math.max(1, Math.ceil(records.length / pageSize))} page={page + 1} onChange={(_, value) => setPage(value - 1)} size="small" siblingCount={0} boundaryCount={1} hidePrevButton hideNextButton color="primary" />
            <Button size="small" variant="outlined" disabled={(page + 1) * pageSize >= records.length} onClick={() => setPage((value) => value + 1)}>Next</Button>
          </Stack>
        </Stack>
      </> : <Box sx={{ minHeight: 170, display: 'grid', placeItems: 'center', borderTop: 1, borderColor: 'divider' }}><Typography color="text.secondary">Select a group and period, then choose Search.</Typography></Box>}
    </Card>

    <Popover open={Boolean(filterAnchor)} anchorEl={filterAnchor} onClose={() => setFilterAnchor(null)} anchorOrigin={{ vertical: 'bottom', horizontal: 'left' }}>
      <Box sx={{ p: 1.5, width: 280 }}><TextField autoFocus fullWidth size="small" label="Filter employees" placeholder="Name or employee ID" value={search} onChange={(event) => { setSearch(event.target.value); setPage(0) }} InputProps={{ endAdornment: <InputAdornment position="end"><FilterList fontSize="small" /></InputAdornment> }} /></Box>
    </Popover>

    <Dialog open={Boolean(columnSettings)} onClose={() => setColumnSettings(null)} fullWidth maxWidth="xs">
      <DialogTitle>Column settings · {columnSettings?.label}</DialogTitle>
      <DialogContent>
        <Typography variant="body2" color="text.secondary" sx={{ mb: 1.5 }}>{columnSettings?.info || 'Choose whether this payroll field appears in the register.'}</Typography>
        <FormControlLabel control={<Switch checked={visibleColumns.includes(columnSettings?.key)} onChange={(event) => saveVisibleColumns(event.target.checked ? [...new Set([...visibleColumns, columnSettings.key])] : visibleColumns.filter((key) => key !== columnSettings.key))} />} label="Show this column" />
        <Typography variant="caption" color="text.secondary" display="block">Display settings do not change payroll calculations.</Typography>
      </DialogContent><DialogActions><Button onClick={() => setColumnSettings(null)}>Close</Button></DialogActions>
    </Dialog>

    <Dialog open={Boolean(employee)} onClose={() => setEmployee(null)} fullWidth maxWidth="md">
      <DialogTitle sx={{ pb: 1 }}>Preview · {selectedRecord?.employee_name}<Typography variant="body2" color="text.secondary">{selectedRecord?.employee_code} · {selectedRecord?.designation || '—'} · {selectedRecord?.department || '—'}</Typography></DialogTitle>
      <DialogContent dividers>{selectedRecord ? <Stack spacing={2}>
        {selectedRecord.warnings?.length ? <Stack spacing={1}>{selectedRecord.warnings.map((warning) => {
          if (typeof warning !== 'object') return <Alert key={warning} severity={warningBlocks(warning) ? 'error' : 'warning'}>{warning}</Alert>
          return <Alert key={warningKey(warning)} severity={warning.blocking ? 'error' : 'warning'}>
            <Typography fontWeight={700}>{warning.code} · {warning.description}</Typography>
            <Typography variant="body2"><b>Field:</b> {warning.affected_field} · <b>Reason:</b> {warning.reason}</Typography>
            <Typography variant="body2"><b>Resolution:</b> {warning.resolution}{warning.dates?.length ? ` · Dates: ${warning.dates.join(', ')}` : ''}</Typography>
            <Typography variant="caption">{warning.blocking ? 'Blocking' : 'Review required, non-blocking'}</Typography>
          </Alert>
        })}</Stack> : <Alert severity="success">No calculation warnings for this employee.</Alert>}
        <Grid container spacing={1.5}>
          {[
            ['Full Day', selectedRecord.full_days], ['Half Day', selectedRecord.half_days], ['Off Days', selectedRecord.off_days], ['Paid Leaves', selectedRecord.paid_leave], ['Paid Days', selectedRecord.paid_days], ['Unpaid Days', selectedRecord.unpaid_days],
            ['Daily Wage', selectedRecord.daily_wage], ['Gross Wages', selectedRecord.gross_wages], ['Earned Wages', selectedRecord.earned_wages], ['Other Earnings', selectedRecord.other_earnings], ['Overtime', selectedRecord.overtime], ['Extras', selectedRecord.extras], ['Gross Earnings', selectedRecord.gross_earnings],
            ['Statutory Compliance', selectedRecord.total_employee_compliance], ['TDS', selectedRecord.deductions_breakdown?.tds], ['Penalties', selectedRecord.deductions_breakdown?.penalties], ['Other Deductions', selectedRecord.deductions_breakdown?.other_deductions], ['Finalized Amount', Number(selectedRecord.gross_earnings || 0) - Number(selectedRecord.total_deductions || 0)],
            ['Loan & Advance', selectedRecord.loan_advance], ['Round Off', selectedRecord.round_off], ['To Pay', selectedRecord.to_pay], ['Balance Arrears', selectedRecord.balance_arrears ?? selectedRecord.arrears], ['Payment Method', selectedRecord.payment_method || '—'], ["Employer's Contribution", selectedRecord.total_employer_compliance], ['Gratuity', null], ['Earned CTC', selectedRecord.earned_ctc ?? selectedRecord.gross_earnings],
          ].map(([label, value]) => <Grid size={{ xs: 6, sm: 4 }} key={label}><Box sx={{ p: 1.25, border: 1, borderColor: 'divider', borderRadius: 1 }}><Typography variant="caption" color="text.secondary">{label}</Typography><Typography fontWeight={600}>{typeof value === 'string' && value !== '' ? value : formatAmount(value)}</Typography></Box></Grid>)}
        </Grid>
        <Box sx={{ maxHeight: 180, overflow: 'auto', border: 1, borderColor: 'divider', borderRadius: 1, p: 1.25 }}><Typography variant="caption" color="text.secondary">Attendance day-by-day breakdown</Typography>{(selectedRecord.attendance_breakdown?.days || []).map((day) => <Typography variant="caption" key={day.date} sx={{ display: 'block' }}>{day.date} · {day.status} · {day.hours} hrs{day.missing_punch ? ' · Missing punch' : ''}</Typography>)}</Box>
        {run?.status === 'UNDER_REVIEW' && !selectedRecord.payroll_preview ? <>
          <Stack direction="row" alignItems="center" justifyContent="space-between"><Typography fontWeight={700}>Adjustments</Typography><Button size="small" onClick={() => setAdjustmentOpen(true)}>Add adjustment</Button></Stack>
          {(adjustmentsQuery.data || []).map((item) => <Stack key={item.id} direction="row" spacing={1} alignItems="center"><Typography variant="body2" sx={{ flex: 1 }}>{item.kind} · {item.component_name || '—'} · {formatAmount(item.amount)} · {item.reason}</Typography><Chip size="small" label={item.status} />{item.status === 'PENDING' ? <><Button size="small" onClick={() => adjustmentReviewMutation.mutate({ id: item.id, status: 'APPROVED' })}>Approve</Button><Button size="small" color="error" onClick={() => adjustmentReviewMutation.mutate({ id: item.id, status: 'REJECTED' })}>Reject</Button></> : null}</Stack>)}
          {run && !selectedRecord.payroll_preview ? <Button variant="outlined" disabled={selectedRecord.reviewed || busy || selectedRecord.warnings?.some(warningBlocks)} onClick={() => recordMutation.mutate(selectedRecord.id)}>{selectedRecord.reviewed ? 'Reviewed' : 'Mark employee reviewed'}</Button> : null}
        </> : null}
      </Stack> : null}</DialogContent>
      <DialogActions><Button onClick={() => setEmployee(null)}>Close</Button></DialogActions>
    </Dialog>

    <Dialog open={adjustmentOpen} onClose={() => setAdjustmentOpen(false)} fullWidth maxWidth="sm"><DialogTitle>Add payroll adjustment</DialogTitle><DialogContent><Stack spacing={2} sx={{ pt: 1 }}>
      <FormControl fullWidth><InputLabel>Type</InputLabel><Select label="Type" value={adjustmentForm.kind} onChange={(event) => setAdjustmentForm((current) => ({ ...current, kind: event.target.value }))}>{[['EARNING', 'Earning'], ['DEDUCTION', 'Deduction'], ['LOAN_ADVANCE', 'Loan / Advance'], ['ARREARS', 'Arrears'], ['ROUND_OFF', 'Round Off']].map(([value, label]) => <MenuItem key={value} value={value}>{label}</MenuItem>)}</Select></FormControl>
      <TextField label="Component name" value={adjustmentForm.component_name} onChange={(event) => setAdjustmentForm((current) => ({ ...current, component_name: event.target.value }))} helperText="Use Overtime, Extras, TDS, or Penalties to classify these columns." />
      <TextField required type="number" label="Amount" inputProps={{ min: 0, step: '0.01' }} value={adjustmentForm.amount} onChange={(event) => setAdjustmentForm((current) => ({ ...current, amount: event.target.value }))} />
      <TextField required multiline minRows={2} label="Reason" value={adjustmentForm.reason} onChange={(event) => setAdjustmentForm((current) => ({ ...current, reason: event.target.value }))} />
    </Stack><Alert severity="info" sx={{ mt: 2 }}>The adjustment needs approval. Recalculate after approval so it is included in the payroll totals.</Alert></DialogContent><DialogActions><Button onClick={() => setAdjustmentOpen(false)}>Cancel</Button><Button variant="contained" disabled={!adjustmentForm.amount || !adjustmentForm.reason.trim() || busy} onClick={() => adjustmentMutation.mutate()}>Submit for approval</Button></DialogActions></Dialog>
  </>
}

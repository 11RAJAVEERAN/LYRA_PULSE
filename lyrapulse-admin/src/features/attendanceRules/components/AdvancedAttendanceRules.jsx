import { useState } from 'react'
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import {
  Alert, Box, Button, Card, CardContent, CircularProgress, Divider, MenuItem,
  Stack, Table, TableBody, TableCell, TableHead, TableRow, TextField, Typography,
} from '@mui/material'
import { attendanceRulesApi } from '../api/attendanceRulesApi'

const today = new Date().toISOString().slice(0, 10)
const currentUser = () => {
  try { return JSON.parse(localStorage.getItem('lyrapulse_admin_user') || sessionStorage.getItem('lyrapulse_admin_user') || 'null') ?? {} } catch { return {} }
}
const message = (error) => error?.response?.data?.errors ? Object.values(error.response.data.errors).flat().join(' ') : error?.response?.data?.message || error?.message || 'Request failed.'

export function AdvancedAttendanceRules() {
  const user = currentUser()
  const userOrgId = user.organization_id ?? user.organization?.id
  const [organizationId, setOrganizationId] = useState(userOrgId ? String(userOrgId) : '')
  const queryClient = useQueryClient()
  const [notice, setNotice] = useState('')
  const [failure, setFailure] = useState('')
  const [holiday, setHoliday] = useState({ holiday_date: today, name: '', kind: 'PUBLIC', branch_id: '', work_allowed: true, overtime_eligible: false, comp_off_eligible: false, comp_off_expiry_days: 90 })
  const [recalc, setRecalc] = useState({ start_date: today, end_date: today, branch_id: '', employee_id: '', reason: '' })
  const [preview, setPreview] = useState(null)
  const [selectedHolidayId, setSelectedHolidayId] = useState(null)
  const holidays = useQuery({ queryKey: ['attendance-holidays'], queryFn: ({ signal }) => attendanceRulesApi.holidays(signal) })
  const options = useQuery({ queryKey: ['attendance-policy-options', organizationId], queryFn: ({ signal }) => attendanceRulesApi.options(organizationId, signal) })
  const history = useQuery({ queryKey: ['attendance-recalculation-history'], queryFn: ({ signal }) => attendanceRulesApi.recalculationHistory(signal) })
  const compOff = useQuery({ queryKey: ['holiday-comp-off', selectedHolidayId], queryFn: ({ signal }) => attendanceRulesApi.compOffCredits(selectedHolidayId, signal), enabled: Boolean(selectedHolidayId) })
  const canReview = user.role === 'SUPERADMIN' || user.permissions?.includes('*') || user.permissions?.includes('attendance.publish_attendancepolicy')
  const addHoliday = useMutation({
    mutationFn: () => attendanceRulesApi.createHoliday({ ...holiday, organization_id: organizationId, branch_id: holiday.branch_id || null }),
    onSuccess: async () => { setHoliday((old) => ({ ...old, name: '' })); setNotice('Holiday saved.'); setFailure(''); await queryClient.invalidateQueries({ queryKey: ['attendance-holidays'] }) },
    onError: (error) => setFailure(message(error)),
  })
  const createPreview = useMutation({
    mutationFn: () => attendanceRulesApi.recalculationPreview({ ...recalc, organization_id: organizationId }),
    onSuccess: async (result) => { setPreview(result); setFailure(''); setNotice('Preview saved. Applying it is disabled until payroll lock checks are available.'); await queryClient.invalidateQueries({ queryKey: ['attendance-recalculation-history'] }) },
    onError: (error) => setFailure(message(error)),
  })
  const reviewCompOff = useMutation({
    mutationFn: ({ credit_id, status }) => attendanceRulesApi.reviewCompOff(selectedHolidayId, { credit_id, status }),
    onSuccess: async () => { setNotice('Comp-Off request updated.'); await queryClient.invalidateQueries({ queryKey: ['holiday-comp-off', selectedHolidayId] }) },
    onError: (error) => setFailure(message(error)),
  })
  const approveRecalculation = useMutation({
    mutationFn: (id) => attendanceRulesApi.approveRecalculation(id),
    onSuccess: async () => { setNotice('Recalculation preview approved. Apply remains blocked pending payroll lock integration.'); await queryClient.invalidateQueries({ queryKey: ['attendance-recalculation-history'] }) },
    onError: (error) => setFailure(message(error)),
  })
  return (
    <Stack spacing={2}>
      {failure ? <Alert severity="error">{failure}</Alert> : null}
      {notice ? <Alert severity="info" onClose={() => setNotice('')}>{notice}</Alert> : null}
      <Card variant="outlined"><CardContent>
        <Typography variant="h6" fontWeight={700}>Holiday Calendar</Typography>
        <Typography variant="body2" color="text.secondary" sx={{ mb: 2 }}>Organization and branch calendars, holiday work, overtime eligibility, and approved Comp-Off requests.</Typography>
        {!userOrgId ? <TextField select sx={{ mb: 1.5, minWidth: 260 }} label="Organization" value={organizationId} onChange={(e) => setOrganizationId(e.target.value)}>{(options.data?.organizations ?? []).map((item) => <MenuItem key={item.id} value={String(item.id)}>{item.name}</MenuItem>)}</TextField> : null}
        <Box sx={{ display: 'grid', gridTemplateColumns: { xs: '1fr', md: 'repeat(4, 1fr)' }, gap: 1.5 }}>
          <TextField label="Date" type="date" value={holiday.holiday_date} onChange={(e) => setHoliday({ ...holiday, holiday_date: e.target.value })} InputLabelProps={{ shrink: true }} />
          <TextField label="Holiday name" value={holiday.name} onChange={(e) => setHoliday({ ...holiday, name: e.target.value })} />
          <TextField select label="Category" value={holiday.kind} onChange={(e) => setHoliday({ ...holiday, kind: e.target.value })}>{[['PUBLIC', 'Public'], ['FESTIVAL', 'Festival'], ['OPTIONAL', 'Optional']].map(([value, label]) => <MenuItem key={value} value={value}>{label}</MenuItem>)}</TextField>
          <TextField select label="Calendar scope" value={holiday.branch_id} onChange={(e) => setHoliday({ ...holiday, branch_id: e.target.value })}><MenuItem value="">Organization</MenuItem>{(options.data?.branches ?? []).map((branch) => <MenuItem key={branch.id} value={branch.id}>{branch.name}</MenuItem>)}</TextField>
          <TextField select label="Work allowed" value={String(holiday.work_allowed)} onChange={(e) => setHoliday({ ...holiday, work_allowed: e.target.value === 'true' })}><MenuItem value="true">Yes</MenuItem><MenuItem value="false">No</MenuItem></TextField>
          <TextField select label="Overtime eligible" value={String(holiday.overtime_eligible)} onChange={(e) => setHoliday({ ...holiday, overtime_eligible: e.target.value === 'true' })}><MenuItem value="true">Yes</MenuItem><MenuItem value="false">No</MenuItem></TextField>
          <TextField select label="Comp-Off eligible" value={String(holiday.comp_off_eligible)} onChange={(e) => setHoliday({ ...holiday, comp_off_eligible: e.target.value === 'true' })}><MenuItem value="true">Yes</MenuItem><MenuItem value="false">No</MenuItem></TextField>
          <TextField label="Comp-Off expiry days" type="number" inputProps={{ min: 1, max: 365 }} value={holiday.comp_off_expiry_days} onChange={(e) => setHoliday({ ...holiday, comp_off_expiry_days: Number(e.target.value) })} />
        </Box>
        <Button sx={{ mt: 1.5 }} variant="contained" disabled={!organizationId || !holiday.name.trim() || addHoliday.isPending} onClick={() => addHoliday.mutate()}>{addHoliday.isPending ? 'Saving…' : 'Add holiday'}</Button>
        <Divider sx={{ my: 2 }} />
        {holidays.isLoading ? <CircularProgress size={22} /> : holidays.isError ? <Alert severity="error">{message(holidays.error)}</Alert> : <Table size="small"><TableHead><TableRow><TableCell>Date</TableCell><TableCell>Name</TableCell><TableCell>Type</TableCell><TableCell>Branch</TableCell><TableCell>Work rules</TableCell><TableCell>Comp-Off requests</TableCell></TableRow></TableHead><TableBody>{(holidays.data?.results ?? []).map((row) => <TableRow key={row.id}><TableCell>{row.holiday_date}</TableCell><TableCell>{row.name}</TableCell><TableCell>{row.kind}</TableCell><TableCell>{row.branch_name || 'Organization'}</TableCell><TableCell>{row.work_allowed ? 'Work allowed' : 'No work'}{row.overtime_eligible ? ' · Overtime' : ''}{row.comp_off_eligible ? ' · Comp-Off' : ''}</TableCell><TableCell><Button size="small" onClick={() => setSelectedHolidayId(row.id)}>View</Button></TableCell></TableRow>)}{!holidays.data?.results?.length ? <TableRow><TableCell colSpan={6}>No holidays configured.</TableCell></TableRow> : null}</TableBody></Table>}
        {selectedHolidayId ? <Box sx={{ mt: 2 }}><Typography variant="subtitle2" gutterBottom>Comp-Off approval · Holiday #{selectedHolidayId}</Typography>{compOff.isLoading ? <CircularProgress size={20} /> : compOff.isError ? <Alert severity="error">{message(compOff.error)}</Alert> : <Table size="small"><TableHead><TableRow><TableCell>Employee</TableCell><TableCell>Worked date</TableCell><TableCell>Expires</TableCell><TableCell>Status</TableCell><TableCell>Review</TableCell></TableRow></TableHead><TableBody>{(compOff.data?.results ?? []).map((row) => <TableRow key={row.id}><TableCell>{row.employee_code} · {row.employee_name}</TableCell><TableCell>{row.worked_date}</TableCell><TableCell>{row.expires_on}</TableCell><TableCell>{row.status}</TableCell><TableCell>{canReview && row.status === 'PENDING' ? <Stack direction="row"><Button size="small" onClick={() => reviewCompOff.mutate({ credit_id: row.id, status: 'APPROVED' })}>Approve</Button><Button size="small" color="error" onClick={() => reviewCompOff.mutate({ credit_id: row.id, status: 'REJECTED' })}>Reject</Button></Stack> : '—'}</TableCell></TableRow>)}{!compOff.data?.results?.length ? <TableRow><TableCell colSpan={5}>No Comp-Off requests yet.</TableCell></TableRow> : null}</TableBody></Table>}</Box> : null}
      </CardContent></Card>
      <Card variant="outlined"><CardContent>
        <Typography variant="h6" fontWeight={700}>Historical Recalculation Preview</Typography>
        <Alert severity="warning" sx={{ my: 1.5 }}>Payroll lock/finalization service is not present in this project. You can preview and approve a request; applying attendance changes is blocked until an existing payroll lock check is connected.</Alert>
        <Box sx={{ display: 'grid', gridTemplateColumns: { xs: '1fr', md: 'repeat(3, 1fr)' }, gap: 1.5 }}>
          <TextField label="From" type="date" value={recalc.start_date} onChange={(e) => setRecalc({ ...recalc, start_date: e.target.value })} InputLabelProps={{ shrink: true }} />
          <TextField label="To" type="date" value={recalc.end_date} onChange={(e) => setRecalc({ ...recalc, end_date: e.target.value })} InputLabelProps={{ shrink: true }} />
          <TextField select label="Branch scope" value={recalc.branch_id} onChange={(e) => setRecalc({ ...recalc, branch_id: e.target.value, employee_id: '' })}><MenuItem value="">All accessible branches</MenuItem>{(options.data?.branches ?? []).map((branch) => <MenuItem key={branch.id} value={branch.id}>{branch.name}</MenuItem>)}</TextField>
          <TextField select label="Employee scope" value={recalc.employee_id} onChange={(e) => setRecalc({ ...recalc, employee_id: e.target.value })}><MenuItem value="">All employees in scope</MenuItem>{(options.data?.employees ?? []).filter((employee) => !recalc.branch_id || String(employee.branch_id) === String(recalc.branch_id)).map((employee) => <MenuItem key={employee.id} value={employee.id}>{employee.employee_code} · {employee.name}</MenuItem>)}</TextField>
          <TextField label="Reason" value={recalc.reason} onChange={(e) => setRecalc({ ...recalc, reason: e.target.value })} inputProps={{ maxLength: 500 }} />
        </Box>
        <Button sx={{ mt: 1.5 }} variant="contained" disabled={!organizationId || recalc.reason.trim().length < 10 || createPreview.isPending} onClick={() => createPreview.mutate()}>{createPreview.isPending ? 'Building preview…' : 'Create preview'}</Button>
        {preview?.data?.results?.length ? <Box sx={{ mt: 2 }}><Typography variant="subtitle2" gutterBottom>{preview.data.results.length} employee/date results · Preview #{preview.data.id}</Typography><Table size="small"><TableHead><TableRow><TableCell>Employee</TableCell><TableCell>Date</TableCell><TableCell>Saved override</TableCell><TableCell>Proposed status</TableCell><TableCell>Leave</TableCell><TableCell>Holiday</TableCell></TableRow></TableHead><TableBody>{preview.data.results.slice(0, 100).map((row) => <TableRow key={`${row.employee_id}-${row.date}`}><TableCell>{row.employee_code}</TableCell><TableCell>{row.date}</TableCell><TableCell>{row.old_status}</TableCell><TableCell>{row.proposed_status}</TableCell><TableCell>{row.attendance.leave_status || '—'}</TableCell><TableCell>{row.attendance.holiday_name || '—'}</TableCell></TableRow>)}</TableBody></Table>{preview.data.results.length > 100 ? <Typography variant="caption">Showing the first 100 of {preview.data.results.length} rows.</Typography> : null}</Box> : null}
      </CardContent></Card>
      <Card variant="outlined"><CardContent><Typography variant="h6" fontWeight={700}>Recalculation History</Typography>{history.isLoading ? <CircularProgress size={22} /> : history.isError ? <Alert severity="error">{message(history.error)}</Alert> : <Table size="small"><TableHead><TableRow><TableCell>Created</TableCell><TableCell>Period</TableCell><TableCell>Rows</TableCell><TableCell>Status</TableCell><TableCell>Reason</TableCell><TableCell>Approval</TableCell></TableRow></TableHead><TableBody>{(history.data?.results ?? []).map((row) => <TableRow key={row.id}><TableCell>{new Date(row.created_at).toLocaleString()}</TableCell><TableCell>{row.start_date} – {row.end_date}</TableCell><TableCell>{row.row_count}</TableCell><TableCell>{row.status}</TableCell><TableCell>{row.reason}</TableCell><TableCell>{canReview && row.status === 'PREVIEWED' ? <Button size="small" onClick={() => approveRecalculation.mutate(row.id)} disabled={approveRecalculation.isPending}>Approve</Button> : '—'}</TableCell></TableRow>)}{!history.data?.results?.length ? <TableRow><TableCell colSpan={6}>No recalculation requests yet.</TableCell></TableRow> : null}</TableBody></Table>}</CardContent></Card>
    </Stack>
  )
}

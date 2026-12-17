import { useMemo, useState } from 'react'
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import {
  Alert, Box, Button, Card, CardContent, Chip, Dialog, DialogActions, DialogContent, DialogTitle,
  FormControl, FormControlLabel, Grid, InputLabel, MenuItem, Paper, Select, Stack, Switch,
  Table, TableBody, TableCell, TableContainer, TableHead, TablePagination, TableRow, TextField, Typography,
} from '@mui/material'
import { Add, EditOutlined, GroupsOutlined, Search, VisibilityOutlined } from '@mui/icons-material'
import { PageHeader } from '../../../components/common/PageHeader'
import { StatusChip } from '../../../components/common/StatusChip'
import { authService } from '../../../services/authService'
import { employeesApi } from '../../employees/api/employeesApi'
import { branchesApi } from '../../branches/api/branchesApi'
import { companiesApi } from '../../companies/api/companiesApi'
import { payrollApi } from '../api/payrollApi'

const initialForm = {
  name: '', code: '', description: '', organization: '', branch: '', payroll_type: 'MONTHLY_NO_COMPLIANCE',
  attendance_based_salary: true, pf_applicable: false, esic_applicable: false,
  pf_employee_rate: '', pf_employer_rate: '', esic_employee_rate: '', esic_employer_rate: '',
  pf_wage_basis: '', esic_wage_basis: '',
  hourly_rate: '', overtime_enabled: false, overtime_multiplier: '', is_active: true,
}
const typeLabels = {
  MONTHLY_COMPLIANCE: 'Monthly · With Compliance',
  MONTHLY_NO_COMPLIANCE: 'Monthly · No Compliance',
  HOURLY: 'Hourly',
}
const unwrapList = (value) => Array.isArray(value) ? value : value?.results ?? []
const messageFrom = (error) => {
  const data = error?.response?.data
  if (data?.detail) return data.detail
  if (data?.errors) return Object.entries(data.errors).map(([key, value]) => `${key}: ${Array.isArray(value) ? value.join(' ') : value}`).join(' · ')
  if (data?.message) return data.message
  if (data && typeof data === 'object') return Object.entries(data).map(([key, value]) => `${key}: ${Array.isArray(value) ? value.join(' ') : value}`).join(' · ')
  return error?.message || 'The request could not be completed.'
}

export function PayrollGroupsPage() {
  const user = authService.getCurrentUser()
  const queryClient = useQueryClient()
  const [search, setSearch] = useState('')
  const [status, setStatus] = useState('all')
  const [type, setType] = useState('all')
  const [branchFilter, setBranchFilter] = useState('')
  const [page, setPage] = useState(0)
  const [pageSize, setPageSize] = useState(15)
  const [formOpen, setFormOpen] = useState(false)
  const [editing, setEditing] = useState(null)
  const [form, setForm] = useState(initialForm)
  const [formError, setFormError] = useState('')
  const [employeeGroup, setEmployeeGroup] = useState(null)
  const [employeeId, setEmployeeId] = useState('')
  const [selectedEmployee, setSelectedEmployee] = useState(null)
  const [historyEmployee, setHistoryEmployee] = useState(null)
  const [notice, setNotice] = useState('')

  const params = useMemo(() => ({ page: page + 1, page_size: pageSize, search: search.trim(), status, payroll_type: type, ...(branchFilter ? { branch: branchFilter } : {}) }), [page, pageSize, search, status, type, branchFilter])
  const groupsQuery = useQuery({ queryKey: ['payroll-groups', params], queryFn: () => payrollApi.groups(params) })
  const groupsData = groupsQuery.data || { results: [], count: 0 }
  const groups = unwrapList(groupsData)
  const branchesQuery = useQuery({ queryKey: ['payroll-group-branches'], queryFn: () => branchesApi.list({ status: 'active' }) })
  const branches = unwrapList(branchesQuery.data)
  const companyScoped = !user?.is_global && user?.organization?.id
  const companiesQuery = useQuery({ queryKey: ['payroll-group-organizations'], queryFn: () => companiesApi.list({ status: 'active' }), enabled: Boolean(user?.is_global) })
  const companies = unwrapList(companiesQuery.data)
  const employeesQuery = useQuery({
    queryKey: ['payroll-group-assignable-employees', employeeGroup?.id, employeeGroup?.branch],
    queryFn: () => employeesApi.list({ status: 'active', ...(employeeGroup?.branch ? { branch: employeeGroup.branch } : {}) }),
    enabled: Boolean(employeeGroup),
  })
  const assignedQuery = useQuery({
    queryKey: ['payroll-group-employees', selectedEmployee?.id],
    queryFn: () => payrollApi.groupEmployees(selectedEmployee.id, { page: 1, page_size: 100 }),
    enabled: Boolean(selectedEmployee),
  })
  const historyQuery = useQuery({
    queryKey: ['payroll-employee-history', historyEmployee?.id],
    queryFn: () => payrollApi.employeeHistory(historyEmployee.id),
    enabled: Boolean(historyEmployee),
  })

  const closeForm = () => { setFormOpen(false); setEditing(null); setFormError('') }
  const openCreate = () => {
    setEditing(null)
    setForm({ ...initialForm, organization: companyScoped ? String(user.organization.id) : '' })
    setFormError('')
    setFormOpen(true)
  }
  const openEdit = (group) => {
    setEditing(group)
    setForm({ ...initialForm, ...group, organization: group.organization ? String(group.organization) : '', branch: group.branch ? String(group.branch) : '', pf_employee_rate: group.pf_employee_rate ?? '', pf_employer_rate: group.pf_employer_rate ?? '', esic_employee_rate: group.esic_employee_rate ?? '', esic_employer_rate: group.esic_employer_rate ?? '', hourly_rate: group.hourly_rate ?? '', overtime_multiplier: group.overtime_multiplier ?? '' })
    setFormError('')
    setFormOpen(true)
  }
  const patchForm = (key, value) => setForm((current) => ({ ...current, [key]: value }))
  const saveMutation = useMutation({
    mutationFn: () => {
      const payload = {
        ...form,
        organization: Number(form.organization),
        branch: form.branch ? Number(form.branch) : null,
        ...['pf_employee_rate', 'pf_employer_rate', 'esic_employee_rate', 'esic_employer_rate', 'hourly_rate', 'overtime_multiplier'].reduce((acc, key) => ({ ...acc, [key]: form[key] === '' ? null : form[key] }), {}),
      }
      return editing ? payrollApi.updateGroup(editing.id, payload) : payrollApi.createGroup(payload)
    },
    onSuccess: () => { queryClient.invalidateQueries({ queryKey: ['payroll-groups'] }); closeForm(); setNotice(editing ? 'Payroll group updated.' : 'Payroll group created.') },
    onError: (error) => setFormError(messageFrom(error)),
  })
  const statusMutation = useMutation({ mutationFn: ({ id, active }) => payrollApi.updateGroupStatus(id, active), onSuccess: () => queryClient.invalidateQueries({ queryKey: ['payroll-groups'] }), onError: (error) => setNotice(messageFrom(error)) })
  const assignMutation = useMutation({
    mutationFn: () => payrollApi.assignEmployee(Number(employeeId), employeeGroup.id),
    onSuccess: () => { queryClient.invalidateQueries({ queryKey: ['payroll-group-employees'] }); queryClient.invalidateQueries({ queryKey: ['payroll-groups'] }); queryClient.invalidateQueries({ queryKey: ['payroll-employee-history'] }); setEmployeeGroup(null); setEmployeeId(''); setNotice('Employee assignment updated.') },
    onError: (error) => setNotice(messageFrom(error)),
  })
  const groupEmployees = unwrapList(assignedQuery.data)
  const history = unwrapList(historyQuery.data)
  const assignableEmployees = unwrapList(employeesQuery.data).filter((employee) => !employee.payroll_group || Number(employee.payroll_group) === employeeGroup?.id)
  const isHourly = form.payroll_type === 'HOURLY'
  const hasCompliance = form.payroll_type === 'MONTHLY_COMPLIANCE'

  return <>
    <PageHeader title="Payroll Groups" subtitle="Organize employees by payroll cycle and configuration." action={<Button variant="contained" startIcon={<Add />} onClick={openCreate}>Create Payroll Group</Button>} />
    <Alert severity="info" sx={{ mb: 2 }}>A “No Compliance” group only describes this payroll configuration. It does not establish legal exemption from PF, ESIC or other statutory requirements; validate eligibility independently during payroll processing.</Alert>
    {notice ? <Alert severity="success" onClose={() => setNotice('')} sx={{ mb: 2 }}>{notice}</Alert> : null}

    <Card variant="outlined" sx={{ mb: 2, borderColor: 'divider' }}><CardContent sx={{ py: 1.5, '&:last-child': { pb: 1.5 } }}>
      <Stack direction={{ xs: 'column', md: 'row' }} spacing={1.5}>
        <TextField size="small" label="Search groups" value={search} onChange={(event) => { setSearch(event.target.value); setPage(0) }} InputProps={{ startAdornment: <Search fontSize="small" sx={{ mr: 1, color: 'text.secondary' }} /> }} sx={{ minWidth: 220 }} />
        <FormControl size="small" sx={{ minWidth: 170 }}><InputLabel>Status</InputLabel><Select label="Status" value={status} onChange={(event) => { setStatus(event.target.value); setPage(0) }}><MenuItem value="all">All statuses</MenuItem><MenuItem value="active">Active</MenuItem><MenuItem value="inactive">Inactive</MenuItem></Select></FormControl>
        <FormControl size="small" sx={{ minWidth: 220 }}><InputLabel>Payroll type</InputLabel><Select label="Payroll type" value={type} onChange={(event) => { setType(event.target.value); setPage(0) }}><MenuItem value="all">All types</MenuItem>{Object.entries(typeLabels).map(([value, label]) => <MenuItem key={value} value={value}>{label}</MenuItem>)}</Select></FormControl>
        <FormControl size="small" sx={{ minWidth: 180 }}><InputLabel>Branch</InputLabel><Select label="Branch" value={branchFilter} onChange={(event) => { setBranchFilter(event.target.value); setPage(0) }}><MenuItem value="">All branches</MenuItem>{branches.map((branch) => <MenuItem key={branch.id} value={branch.id}>{branch.name}</MenuItem>)}</Select></FormControl>
      </Stack>
    </CardContent></Card>

    <Paper variant="outlined" sx={{ overflow: 'hidden', borderColor: 'divider' }}>
      {groupsQuery.isError ? <Alert severity="error" sx={{ m: 2 }}>{messageFrom(groupsQuery.error)}</Alert> : null}
      <TableContainer sx={{ maxHeight: 'calc(100vh - 360px)' }}><Table stickyHeader size="small" aria-label="Payroll groups">
        <TableHead><TableRow>{['Group', 'Payroll Type', 'Scope', 'Compliance', 'Employees', 'Status', 'Actions'].map((label) => <TableCell key={label} sx={{ fontWeight: 700, bgcolor: 'background.default', whiteSpace: 'nowrap' }}>{label}</TableCell>)}</TableRow></TableHead>
        <TableBody>{groups.map((group) => <TableRow hover key={group.id}>
          <TableCell><Typography fontWeight={600}>{group.name}</Typography><Typography variant="caption" color="text.secondary">{group.code}</Typography></TableCell>
          <TableCell>{typeLabels[group.payroll_type] || group.payroll_type}</TableCell>
          <TableCell>{group.organization_name || 'Legacy (unscoped)'}{group.branch_name ? ` · ${group.branch_name}` : group.organization_name ? ' · All branches' : ''}</TableCell>
          <TableCell>{group.payroll_type === 'MONTHLY_COMPLIANCE' ? <Stack direction="row" spacing={0.5}>{group.pf_applicable ? <Chip size="small" label="PF" color="primary" variant="outlined" /> : null}{group.esic_applicable ? <Chip size="small" label="ESIC" color="primary" variant="outlined" /> : null}{!group.pf_applicable && !group.esic_applicable ? 'Not configured' : null}</Stack> : group.payroll_type === 'HOURLY' ? '—' : <Typography variant="caption" color="text.secondary">No group config</Typography>}</TableCell>
          <TableCell>{group.assigned_employee_count}</TableCell>
          <TableCell><FormControlLabel sx={{ m: 0 }} control={<Switch size="small" checked={group.is_active} onChange={(event) => statusMutation.mutate({ id: group.id, active: event.target.checked })} />} label={<StatusChip label={group.is_active ? 'Active' : 'Inactive'} />} /></TableCell>
          <TableCell><Stack direction="row" spacing={0.5}>
            <Button size="small" startIcon={<EditOutlined />} onClick={() => openEdit(group)}>Edit</Button>
            <Button size="small" startIcon={<VisibilityOutlined />} onClick={() => setSelectedEmployee(group)}>Employees</Button>
            <Button size="small" startIcon={<GroupsOutlined />} disabled={!group.is_active} onClick={() => { setEmployeeGroup(group); setEmployeeId('') }}>Assign</Button>
          </Stack></TableCell>
        </TableRow>)}</TableBody>
      </Table></TableContainer>
      {!groups.length && !groupsQuery.isLoading ? <Box sx={{ p: 4, textAlign: 'center' }}><Typography color="text.secondary">No payroll groups match these filters.</Typography></Box> : null}
      <TablePagination component="div" count={groupsData.count || 0} page={page} onPageChange={(_, next) => setPage(next)} rowsPerPage={pageSize} onRowsPerPageChange={(event) => { setPageSize(Number(event.target.value)); setPage(0) }} rowsPerPageOptions={[10, 15, 25, 50]} />
    </Paper>

    <Dialog open={formOpen} onClose={closeForm} maxWidth="md" fullWidth>
      <DialogTitle>{editing ? 'Edit Payroll Group' : 'Create Payroll Group'}</DialogTitle>
      <DialogContent dividers>
        {formError ? <Alert severity="error" sx={{ mb: 2 }}>{formError}</Alert> : null}
        <Grid container spacing={2} sx={{ pt: 0.5 }}>
          <Grid size={{ xs: 12, sm: 6 }}><TextField fullWidth required label="Group name" value={form.name} onChange={(event) => patchForm('name', event.target.value)} /></Grid>
          <Grid size={{ xs: 12, sm: 6 }}><TextField fullWidth required label="Group code" value={form.code} onChange={(event) => patchForm('code', event.target.value.toUpperCase())} /></Grid>
          {user?.is_global ? <Grid size={{ xs: 12, sm: 6 }}><FormControl fullWidth required><InputLabel>Organization</InputLabel><Select label="Organization" value={form.organization} onChange={(event) => { patchForm('organization', event.target.value); patchForm('branch', '') }}>{companies.map((company) => <MenuItem key={company.id} value={String(company.id)}>{company.name}</MenuItem>)}</Select></FormControl></Grid> : null}
          <Grid size={{ xs: 12, sm: 6 }}><FormControl fullWidth><InputLabel>Branch scope</InputLabel><Select label="Branch scope" value={form.branch} onChange={(event) => patchForm('branch', event.target.value)}><MenuItem value="">All branches in organization</MenuItem>{branches.filter((branch) => !form.organization || String(branch.organization_id ?? branch.organization) === String(form.organization)).map((branch) => <MenuItem key={branch.id} value={String(branch.id)}>{branch.name}</MenuItem>)}</Select></FormControl></Grid>
          <Grid size={{ xs: 12, sm: 6 }}><FormControl fullWidth required><InputLabel>Payroll type</InputLabel><Select label="Payroll type" value={form.payroll_type} onChange={(event) => patchForm('payroll_type', event.target.value)}>{Object.entries(typeLabels).map(([value, label]) => <MenuItem key={value} value={value}>{label}</MenuItem>)}</Select></FormControl></Grid>
          <Grid size={12}><TextField fullWidth multiline minRows={2} label="Description" value={form.description} onChange={(event) => patchForm('description', event.target.value)} /></Grid>
          {!isHourly ? <Grid size={12}><FormControlLabel control={<Switch checked={form.attendance_based_salary} onChange={(event) => patchForm('attendance_based_salary', event.target.checked)} />} label="Attendance-based salary processing" /></Grid> : null}
          {hasCompliance ? <>
            <Grid size={12}><Typography fontWeight={700}>Statutory configuration</Typography><Typography variant="caption" color="text.secondary">Group settings do not decide whether an employee is legally covered.</Typography></Grid>
            <Grid size={{ xs: 12, sm: 6 }}><FormControlLabel control={<Switch checked={form.pf_applicable} onChange={(event) => patchForm('pf_applicable', event.target.checked)} />} label="Configure PF for this group" /></Grid>
            <Grid size={{ xs: 12, sm: 6 }}><FormControlLabel control={<Switch checked={form.esic_applicable} onChange={(event) => patchForm('esic_applicable', event.target.checked)} />} label="Configure ESIC for this group" /></Grid>
            {form.pf_applicable ? <><Grid size={{ xs: 12, sm: 6 }}><TextField fullWidth select label="PF wage basis" value={form.pf_wage_basis} onChange={(event) => patchForm('pf_wage_basis', event.target.value)}><MenuItem value="MONTHLY_SALARY">Monthly salary</MenuItem><MenuItem value="BASIC_SALARY">Basic salary (requires salary structure)</MenuItem></TextField></Grid><Grid size={{ xs: 12, sm: 6 }}><TextField fullWidth type="number" label="PF employee rate (%)" value={form.pf_employee_rate} onChange={(event) => patchForm('pf_employee_rate', event.target.value)} /></Grid><Grid size={{ xs: 12, sm: 6 }}><TextField fullWidth type="number" label="PF employer rate (%)" value={form.pf_employer_rate} onChange={(event) => patchForm('pf_employer_rate', event.target.value)} /></Grid></> : null}
            {form.esic_applicable ? <><Grid size={{ xs: 12, sm: 6 }}><TextField fullWidth select label="ESIC wage basis" value={form.esic_wage_basis} onChange={(event) => patchForm('esic_wage_basis', event.target.value)}><MenuItem value="MONTHLY_SALARY">Monthly salary</MenuItem><MenuItem value="BASIC_SALARY">Basic salary (requires salary structure)</MenuItem></TextField></Grid><Grid size={{ xs: 12, sm: 6 }}><TextField fullWidth type="number" label="ESIC employee rate (%)" value={form.esic_employee_rate} onChange={(event) => patchForm('esic_employee_rate', event.target.value)} /></Grid><Grid size={{ xs: 12, sm: 6 }}><TextField fullWidth type="number" label="ESIC employer rate (%)" value={form.esic_employer_rate} onChange={(event) => patchForm('esic_employer_rate', event.target.value)} /></Grid></> : null}
          </> : null}
          {isHourly ? <><Grid size={{ xs: 12, sm: 6 }}><TextField fullWidth required type="number" label="Hourly wage" value={form.hourly_rate} onChange={(event) => patchForm('hourly_rate', event.target.value)} /></Grid><Grid size={{ xs: 12, sm: 6 }}><FormControlLabel control={<Switch checked={form.overtime_enabled} onChange={(event) => patchForm('overtime_enabled', event.target.checked)} />} label="Overtime enabled" /></Grid>{form.overtime_enabled ? <Grid size={{ xs: 12, sm: 6 }}><TextField fullWidth type="number" label="Overtime multiplier" value={form.overtime_multiplier} onChange={(event) => patchForm('overtime_multiplier', event.target.value)} /></Grid> : null}</> : null}
        </Grid>
      </DialogContent>
      <DialogActions><Button onClick={closeForm}>Cancel</Button><Button variant="contained" disabled={saveMutation.isPending} onClick={() => saveMutation.mutate()}>{saveMutation.isPending ? 'Saving…' : 'Save Group'}</Button></DialogActions>
    </Dialog>

    <Dialog open={Boolean(employeeGroup)} onClose={() => setEmployeeGroup(null)} maxWidth="sm" fullWidth>
      <DialogTitle>Assign employee · {employeeGroup?.name}</DialogTitle><DialogContent dividers>
        {employeeGroup?.payroll_type === 'MONTHLY_NO_COMPLIANCE' ? <Alert severity="info" sx={{ mb: 2 }}>This group’s configuration does not decide statutory eligibility.</Alert> : null}
        <FormControl fullWidth sx={{ mt: 1 }}><InputLabel>Active employee</InputLabel><Select label="Active employee" value={employeeId} onChange={(event) => setEmployeeId(event.target.value)}>{assignableEmployees.map((employee) => <MenuItem key={employee.id} value={String(employee.id)}>{employee.employee_code} · {employee.display_name || employee.name || employee.employee_name || `Employee ${employee.id}`}</MenuItem>)}</Select></FormControl>
        <Typography variant="caption" color="text.secondary" sx={{ display: 'block', mt: 1 }}>An existing group assignment will be ended and kept in the employee’s history.</Typography>
      </DialogContent><DialogActions><Button onClick={() => setEmployeeGroup(null)}>Cancel</Button><Button variant="contained" disabled={!employeeId || assignMutation.isPending} onClick={() => assignMutation.mutate()}>Assign</Button></DialogActions>
    </Dialog>

    <Dialog open={Boolean(selectedEmployee)} onClose={() => setSelectedEmployee(null)} maxWidth="md" fullWidth>
      <DialogTitle>Employees · {selectedEmployee?.name}</DialogTitle><DialogContent dividers>
        {groupEmployees.length ? <Table size="small"><TableHead><TableRow>{['Employee', 'Branch', 'Department', 'Designation', 'Status', 'History'].map((item) => <TableCell key={item}>{item}</TableCell>)}</TableRow></TableHead><TableBody>{groupEmployees.map((employee) => <TableRow key={employee.id}><TableCell>{employee.employee_name}<Typography display="block" variant="caption" color="text.secondary">{employee.employee_code}</Typography></TableCell><TableCell>{employee.branch_name || '—'}</TableCell><TableCell>{employee.department_name || '—'}</TableCell><TableCell>{employee.designation_name || '—'}</TableCell><TableCell>{employee.is_active ? 'Active' : 'Inactive'}</TableCell><TableCell><Button size="small" onClick={() => setHistoryEmployee(employee)}>View history</Button></TableCell></TableRow>)}</TableBody></Table> : <Typography color="text.secondary">No employees are assigned to this group.</Typography>}
      </DialogContent><DialogActions><Button onClick={() => setSelectedEmployee(null)}>Close</Button></DialogActions>
    </Dialog>

    <Dialog open={Boolean(historyEmployee)} onClose={() => setHistoryEmployee(null)} maxWidth="sm" fullWidth>
      <DialogTitle>Payroll Group History · {historyEmployee?.employee_name}</DialogTitle><DialogContent dividers>
        {history.map((assignment) => <Card key={assignment.id} variant="outlined" sx={{ mb: 1, p: 1.5 }}><Typography fontWeight={600}>{assignment.payroll_group_name} ({assignment.payroll_group_code})</Typography><Typography variant="body2" color="text.secondary">Started {new Date(assignment.assigned_at).toLocaleString()} · {assignment.ended_at ? `Ended ${new Date(assignment.ended_at).toLocaleString()}` : 'Current assignment'}</Typography></Card>)}
        {!history.length ? <Typography color="text.secondary">No assignment history is available.</Typography> : null}
      </DialogContent><DialogActions><Button onClick={() => setHistoryEmployee(null)}>Close</Button></DialogActions>
    </Dialog>
  </>
}

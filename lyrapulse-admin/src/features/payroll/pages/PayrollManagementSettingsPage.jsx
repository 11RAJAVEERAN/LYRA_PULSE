import { useState } from 'react'
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { Alert, Button, Card, CardContent, CircularProgress, FormControl, Grid, InputLabel, MenuItem, Select, Stack, TextField, Typography } from '@mui/material'
import { PageHeader } from '../../../components/common/PageHeader'
import { authService } from '../../../services/authService'
import { companiesApi } from '../../companies/api/companiesApi'
import { payrollApi } from '../api/payrollApi'

const unwrapList = (value) => Array.isArray(value) ? value : value?.results ?? []
export function PayrollManagementSettingsPage() {
  const user = authService.getCurrentUser()
  const queryClient = useQueryClient()
  const [organization, setOrganization] = useState(user?.organization?.id ? String(user.organization.id) : '')
  const [draft, setDraft] = useState(null)
  const [leaveMappingText, setLeaveMappingText] = useState(null)
  const [formError, setFormError] = useState('')
  const companiesQuery = useQuery({ queryKey: ['payroll-settings-orgs'], queryFn: () => companiesApi.list({ status: 'active' }), enabled: Boolean(user?.is_global) })
  const settingsQuery = useQuery({ queryKey: ['payroll-settings', organization], queryFn: () => payrollApi.payrollSettings(organization ? { organization } : {}), enabled: Boolean(organization || !user?.is_global) })
  const settings = draft ?? settingsQuery.data ?? { payable_days_basis: 'FIXED_30', rounding_precision: 2 }
  const save = useMutation({ mutationFn: () => {
    let leave_type_mappings
    try { leave_type_mappings = JSON.parse(leaveMappingText ?? JSON.stringify(settings.leave_type_mappings || {})) } catch { throw new Error('Leave type mapping must be valid JSON.') }
    if (!leave_type_mappings || Array.isArray(leave_type_mappings) || typeof leave_type_mappings !== 'object') throw new Error('Leave type mapping must be a JSON object.')
    return payrollApi.savePayrollSettings({ ...settings, leave_type_mappings })
  }, onSuccess: () => { setFormError(''); queryClient.invalidateQueries({ queryKey: ['payroll-settings', organization] }) }, onError: (error) => setFormError(error.message) })
  const error = settingsQuery.error || companiesQuery.error || save.error
  return <>
    <PageHeader title="Payroll Management" subtitle="Persist the salary calculation basis used by payroll runs." />
    {error ? <Alert severity="error" sx={{ mb: 2 }}>{error.response?.data?.detail || error.message}</Alert> : null}
    {user?.is_global ? <FormControl sx={{ mb: 2, minWidth: 320 }}><InputLabel>Organization</InputLabel><Select label="Organization" value={organization} onChange={(event) => setOrganization(event.target.value)}>{unwrapList(companiesQuery.data).map((company) => <MenuItem key={company.id} value={String(company.id)}>{company.name}</MenuItem>)}</Select></FormControl> : null}
    {settingsQuery.isLoading || companiesQuery.isLoading ? <CircularProgress /> : <Card variant="outlined" sx={{ maxWidth: 800 }}><CardContent>
      <Typography variant="h6" fontWeight={700} sx={{ mb: 1 }}>Monthly salary proration</Typography>
      <Typography variant="body2" color="text.secondary" sx={{ mb: 2 }}>This saved basis is versioned into each payroll calculation. For a fixed 30-day basis, daily wage is monthly salary ÷ 30. For calendar basis, divide by days in the payroll month. Earned wages use the Attendance paid-day total.</Typography>
      <Grid container spacing={2}>
        <Grid size={{ xs: 12, sm: 7 }}><FormControl fullWidth><InputLabel>Payable days basis</InputLabel><Select label="Payable days basis" value={settings.payable_days_basis} onChange={(event) => setDraft((s) => ({ ...(s || settings), payable_days_basis: event.target.value }))}><MenuItem value="FIXED_30">Fixed 30 days</MenuItem><MenuItem value="CALENDAR">Calendar days in month</MenuItem></Select></FormControl></Grid>
        <Grid size={{ xs: 12, sm: 5 }}><TextField fullWidth type="number" label="Money decimal places" inputProps={{ min: 0, max: 2 }} value={settings.rounding_precision} onChange={(event) => setDraft((s) => ({ ...(s || settings), rounding_precision: Number(event.target.value) }))} /></Grid>
      </Grid>
      <TextField fullWidth multiline minRows={3} sx={{ mt: 2 }} label="Leave type payment mapping (JSON)" helperText={'Map existing LeaveRequest leave type labels to PAID or UNPAID. Example: {"Sick Leave":"PAID","Loss of Pay":"UNPAID"}'} value={leaveMappingText ?? JSON.stringify(settings.leave_type_mappings || {}, null, 2)} onChange={(event) => setLeaveMappingText(event.target.value)} />
      {formError ? <Alert severity="error" sx={{ mt: 2 }}>{formError}</Alert> : null}
      <Alert severity="warning" sx={{ my: 2 }}>This project has no salary structure, paid/unpaid leave mapping, overtime approval, loan ledger, or historical payroll-group effective dates. Payroll records flag unresolved cases and will not invent those amounts.</Alert>
      <Stack direction="row" justifyContent="flex-end"><Button variant="contained" disabled={save.isPending || !organization} onClick={() => save.mutate()}>{save.isPending ? 'Saving…' : 'Save settings'}</Button></Stack>
      {save.isSuccess ? <Alert severity="success" sx={{ mt: 2 }}>Payroll settings saved.</Alert> : null}
    </CardContent></Card>}
  </>
}

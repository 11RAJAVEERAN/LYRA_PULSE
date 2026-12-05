import { useMemo, useState } from 'react'
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import {
  Alert, Box, Button, Card, CardContent, Chip, CircularProgress, Dialog, DialogActions,
  DialogContent, DialogTitle, Divider, FormControl, InputLabel, MenuItem, Select,
  Snackbar, Stack, Table, TableBody, TableCell, TableHead, TableRow, TextField, Typography,
} from '@mui/material'
import { Archive, Clock3, Copy, Eye, History, Plus, ShieldCheck, UsersRound } from 'lucide-react'
import { PageHeader } from '../../../components/common/PageHeader'
import { attendanceRulesApi } from '../api/attendanceRulesApi'
import { AdvancedAttendanceRules } from '../components/AdvancedAttendanceRules'

const today = () => {
  const date = new Date()
  return `${date.getFullYear()}-${String(date.getMonth() + 1).padStart(2, '0')}-${String(date.getDate()).padStart(2, '0')}`
}

const nextDay = () => {
  const date = new Date()
  date.setDate(date.getDate() + 1)
  return `${date.getFullYear()}-${String(date.getMonth() + 1).padStart(2, '0')}-${String(date.getDate()).padStart(2, '0')}`
}

function currentUser() {
  try {
    const user = JSON.parse(localStorage.getItem('lyrapulse_admin_user') || sessionStorage.getItem('lyrapulse_admin_user') || 'null') ?? {}
    return { ...user, organization_id: user.organization_id ?? user.organization?.id }
  } catch {
    return {}
  }
}

const ruleGroups = [
  {
    title: 'Phase 1 · Policy foundation',
    description: 'Available now: whole-policy replacement, scoped hierarchy, version dates, and role-scoped access.',
    rules: [
      ['Rule 1 · Employee policy replacement', 'A more specific employee policy replaces the complete parent policy. Clone a parent policy to start a separate policy at a narrower scope.'],
      ['Rule 2 · Policy hierarchy', 'Resolution priority is Employee → Shift → Branch → Organization. Published overlaps at the same scope and date are rejected.'],
      ['Rule 10 · Versioning and effective dates', 'Draft and published versions are kept separately. Published versions cannot be edited; create a new version for later changes.'],
      ['Rule 11 · Role-based permissions', 'Policy view, edit, publish, and assignment permissions use Django permissions plus existing organization and branch scope.'],
    ],
    ready: true,
  },
  {
    title: 'Phase 2 · Working time rules',
    description: 'Versioned working-time thresholds, late grace, scheduled paid/unpaid breaks, and a shared calculation service.',
    rules: [
      ['Rule 3 · Full day / half day', 'Thresholds based on scheduled net working time, in hours or as a percentage.'],
      ['Rule 4 · Grace period / late', 'Grace period, late flag, and actual late duration. Grace does not reduce worked time.'],
      ['Rule 5 · Paid / unpaid break', 'Paid and unpaid break treatment with no double deduction.'],
      ['Rule 6 · Multiple breaks', 'Named scheduled breaks separated from actual break intervals.'],
    ],
    ready: true,
  },
  {
    title: 'Phase 3 · Advanced attendance rules',
    description: 'Leave context and holiday rules feed the shared attendance result. Overnight shifts use an explicit next-day schedule setting; recalculation apply awaits payroll lock integration.',
    rules: [
      ['Rule 7 · Leave + attendance', 'Partial leave, work during leave, and review conflicts for leave with punches.'],
      ['Rule 8 · Holiday calendar', 'Organization and branch calendars, holiday categories, and holiday work treatment.'],
      ['Rule 9 · Night shift / cross-midnight', 'Next-day shift end, work-date attribution, and overnight breaks.'],
      ['Rule 12 · Historical recalculation', 'Permissioned preview, reason, confirmation, audit, and payroll-lock protection.'],
    ],
    ready: true,
    statusLabel: 'Rules enabled · Recalculation apply blocked',
  },
]

const initialForm = (user, extra = {}) => ({
  organization_id: user.organization_id ? String(user.organization_id) : '',
  name: '', description: '', scope: 'ORGANIZATION', target_id: '',
  effective_from: today(), effective_to: '', automatic_classification_enabled: false,
  full_day_threshold_type: '', full_day_threshold_value: '', half_day_threshold_type: '', half_day_threshold_value: '',
  below_half_day_status: 'REVIEW', minimum_working_minutes: '', grace_period_enabled: false,
  grace_period_minutes: '', late_calculation_method: 'SHIFT_START_TO_FIRST_CHECK_IN',
  late_duration_display: 'MINUTES', breaks: [], ...extra,
})

function errorText(error) {
  const data = error?.response?.data
  const errors = data?.errors
  if (errors && typeof errors === 'object') {
    const flatten = (value, path = '') => {
      if (Array.isArray(value)) return value.flatMap((item) => flatten(item, path))
      if (value && typeof value === 'object') {
        return Object.entries(value).flatMap(([key, item]) => flatten(item, path ? `${path}.${key}` : key))
      }
      return [path ? `${path}: ${value}` : String(value)]
    }
    return flatten(errors).join(' ')
  }
  return data?.message || data?.detail || error?.message || 'The request could not be completed.'
}

function StatusChip({ status }) {
  const color = status === 'PUBLISHED' ? 'success' : status === 'ARCHIVED' ? 'default' : 'warning'
  const label = status === 'PUBLISHED' ? 'Active' : status?.[0] + status?.slice(1).toLowerCase()
  return <Chip size="small" color={color} label={label} />
}

function PolicyDialog({ state, user, onClose, onSaved }) {
  const [form, setForm] = useState(() => state?.form ?? initialForm(user))
  const [serverError, setServerError] = useState('')
  const queryClient = useQueryClient()
  const globalAdmin = user.role === 'SUPERADMIN' && user.is_global === true
  const canPublish = user.role === 'SUPERADMIN' || user.permissions?.includes('*') || user.permissions?.includes('attendance.publish_attendancepolicy')
  const organizationOptions = useQuery({
    queryKey: ['attendance-policy-options', 'organizations'],
    queryFn: ({ signal }) => attendanceRulesApi.options('', signal),
  })
  const optionsQuery = useQuery({
    queryKey: ['attendance-policy-options', form.organization_id],
    queryFn: ({ signal }) => attendanceRulesApi.options(form.organization_id, signal),
    enabled: Boolean(form.organization_id),
  })
  const busyMutation = useMutation({
    mutationFn: async ({ publish }) => {
      let result
      if (state.mode === 'create') result = await attendanceRulesApi.create({
        ...payload(), initial_version: initialVersionPayload(), publish,
      })
      else if (state.mode === 'clone') result = await attendanceRulesApi.clone(state.source.id, payload())
      if (state.mode === 'newVersion' || state.mode === 'editVersion') {
        const versionPayload = {
          ...(state.mode === 'editVersion' ? { expected_updated_at: state.version.updated_at } : {}),
          ...versionDataPayload(),
        }
        const saved = state.mode === 'newVersion'
          ? await attendanceRulesApi.createVersion(state.policy.id, versionPayload)
          : await attendanceRulesApi.updateVersion(state.policy.id, state.version.id, versionPayload)
        const versionId = state.mode === 'newVersion' ? saved.id : state.version.id
        let expectedUpdatedAt = saved.updated_at
        for (const [index, item] of form.breaks.entries()) {
          if (!item.name || !item.start_time || !item.end_time || !item.break_type) continue
          const breakPayload = { ...item, shift_id: item.shift_id ? Number(item.shift_id) : null, expected_updated_at: expectedUpdatedAt }
          const breakResult = state.mode === 'editVersion' && item.id
            ? await attendanceRulesApi.updateBreak(state.policy.id, versionId, breakPayload)
            : state.mode === 'newVersion' && saved.breaks?.[index]?.id
              ? await attendanceRulesApi.updateBreak(state.policy.id, versionId, { ...breakPayload, id: saved.breaks[index].id })
              : await attendanceRulesApi.createBreak(state.policy.id, versionId, breakPayload)
          expectedUpdatedAt = breakResult.version_updated_at
        }
        if (state.mode === 'newVersion') {
          for (const item of (saved.breaks || []).slice(form.breaks.length)) {
            const breakResult = await attendanceRulesApi.updateBreak(state.policy.id, versionId, { id: item.id, is_active: false, expected_updated_at: expectedUpdatedAt })
            expectedUpdatedAt = breakResult.version_updated_at
          }
        }
        if (state.mode === 'editVersion') {
          const currentIds = new Set(form.breaks.map((item) => item.id).filter(Boolean))
          for (const item of state.version.breaks || []) {
            if (item.is_active && !currentIds.has(item.id)) {
              const breakResult = await attendanceRulesApi.updateBreak(state.policy.id, versionId, { id: item.id, is_active: false, expected_updated_at: expectedUpdatedAt })
              expectedUpdatedAt = breakResult.version_updated_at
            }
          }
        }
        result = saved
      } else if (state.mode !== 'create' && state.mode !== 'clone') {
        result = await attendanceRulesApi.update(state.policy.id, { name: form.name.trim(), description: form.description })
      }
      if (publish && state.mode !== 'create') {
        const version = state.mode === 'create' || state.mode === 'clone' ? result?.latest_version : result
        if (!version?.id) throw new Error('The server did not return the saved draft version.')
        await attendanceRulesApi.publish(state.mode === 'create' || state.mode === 'clone' ? result.id : state.policy.id, version.id)
      }
      return { published: publish }
    },
    onSuccess: async ({ published }) => {
      await queryClient.invalidateQueries({ queryKey: ['attendance-policies'] })
      await queryClient.invalidateQueries({ queryKey: ['attendance-policy-versions'] })
      onSaved(published ? 'Policy published.' : 'Draft saved.')
    },
    onError: async (error) => {
      setServerError(errorText(error))
      if (error?.response?.status === 409) {
        await queryClient.invalidateQueries({ queryKey: ['attendance-policies'] })
        await queryClient.invalidateQueries({ queryKey: ['attendance-policy-versions'] })
      }
    },
  })

  const targetOptions = optionsQuery.data ?? { branches: [], shifts: [], employees: [] }
  const orgs = organizationOptions.data?.organizations ?? []
  const scopeItems = form.scope === 'BRANCH' ? targetOptions.branches
    : form.scope === 'SHIFT' ? targetOptions.shifts
      : form.scope === 'EMPLOYEE' ? targetOptions.employees : []

  function setBreak(index, patch) {
    setForm((current) => ({ ...current, breaks: current.breaks.map((item, itemIndex) => itemIndex === index ? { ...item, ...patch } : item) }))
  }

  function rulesPayload() {
    return {
      automatic_classification_enabled: form.automatic_classification_enabled,
      full_day_threshold_type: form.full_day_threshold_type || null,
      full_day_threshold_value: form.full_day_threshold_value || null,
      half_day_threshold_type: form.half_day_threshold_type || null,
      half_day_threshold_value: form.half_day_threshold_value || null,
      below_half_day_status: form.below_half_day_status,
      minimum_working_minutes: form.minimum_working_minutes === '' ? null : Number(form.minimum_working_minutes),
      grace_period_enabled: form.grace_period_enabled,
      grace_period_minutes: form.grace_period_minutes === '' ? null : Number(form.grace_period_minutes),
      late_calculation_method: form.late_calculation_method,
      late_duration_display: form.late_duration_display,
    }
  }

  function initialVersionPayload() {
    return {
      ...rulesPayload(),
      breaks: form.breaks.map((item) => ({
        name: item.name.trim(), break_type: item.break_type,
        start_time: item.start_time, end_time: item.end_time,
        shift_id: item.shift_id ? Number(item.shift_id) : null,
        is_active: item.is_active !== false,
      })),
    }
  }

  function versionDataPayload() {
    return {
      effective_from: form.effective_from, effective_to: form.effective_to || null,
      ...rulesPayload(),
    }
  }

  function payload() {
    return {
      organization_id: Number(form.organization_id), name: form.name.trim(), description: form.description,
      scope: form.scope, target_id: form.scope === 'ORGANIZATION' ? null : Number(form.target_id),
      effective_from: form.effective_from, effective_to: form.effective_to || null,
    }
  }

  const validate = () => {
    if (state.mode === 'create' || state.mode === 'newVersion' || state.mode === 'editVersion') {
      if (!form.effective_from) return 'Effective From is required.'
      if (form.effective_to && form.effective_to < form.effective_from) return 'Effective To must be on or after Effective From.'
      if (form.grace_period_enabled && form.grace_period_minutes === '') return 'Set the grace period in minutes or disable grace.'
      for (const key of ['full_day', 'half_day']) {
        const type = form[key + '_threshold_type']
        const value = form[key + '_threshold_value']
        if (Boolean(type) !== Boolean(value)) return 'Configure both the ' + key.replace('_', '-') + ' threshold type and value.'
        if (type === 'PERCENTAGE' && Number(value) > 100) return 'Threshold percentages must be 100 or less.'
      }
      if (form.full_day_threshold_type && form.full_day_threshold_type === form.half_day_threshold_type &&
          form.full_day_threshold_value !== '' && form.half_day_threshold_value !== '' &&
          Number(form.half_day_threshold_value) > Number(form.full_day_threshold_value)) return 'Half-day threshold cannot exceed full-day threshold.'
      for (const item of form.breaks) {
        if (!item.name || !item.start_time || !item.end_time || item.start_time >= item.end_time) return 'Each scheduled break needs a name and valid start/end times.'
      }
      if (state.mode !== 'create') return ''
    }
    if (!form.organization_id) return 'Select an organization.'
    if (!form.name.trim()) return 'Policy name is required.'
    if (!form.effective_from) return 'Effective From is required.'
    if (form.effective_to && form.effective_to < form.effective_from) return 'Effective To must be on or after Effective From.'
    if (form.scope !== 'ORGANIZATION' && !form.target_id) return `Select a ${form.scope.toLowerCase()} target.`
    return ''
  }

  const submit = (publish = false) => {
    const error = validate()
    if (error) { setServerError(error); return }
    setServerError('')
    busyMutation.mutate({ publish })
  }

  const versionOnly = state.mode === 'newVersion' || state.mode === 'editVersion'
  const readOnlyScope = state.mode === 'newVersion' || state.mode === 'editVersion' || state.mode === 'editPolicy'
  const title = state.mode === 'create' ? 'Create Attendance Policy'
    : state.mode === 'clone' ? 'Copy Policy'
      : state.mode === 'newVersion' ? `Create New Version · ${state.policy.name}`
        : state.mode === 'editVersion' ? `Edit Draft v${state.version.version}`
          : 'Edit Draft Policy'

  return (
    <Dialog open fullWidth maxWidth="md" onClose={busyMutation.isPending ? undefined : onClose}>
      <DialogTitle>{title}</DialogTitle>
      <DialogContent dividers>
        <Stack spacing={2.5} sx={{ pt: 1 }}>
          {serverError ? <Alert severity="error">{serverError}</Alert> : null}
          {busyMutation.isError ? <Alert severity="error">{errorText(busyMutation.error)}</Alert> : null}
          {!versionOnly && state.mode !== 'editPolicy' ? (
            <>
              {state.mode === 'create' ? <Typography variant="h6">Policy details</Typography> : null}
              <FormControl fullWidth disabled={!globalAdmin}>
                <InputLabel>Organization</InputLabel>
                <Select label="Organization" value={form.organization_id} onChange={(event) => setForm({ ...form, organization_id: event.target.value, target_id: '' })}>
                  {orgs.map((item) => <MenuItem key={item.id} value={String(item.id)}>{item.name}</MenuItem>)}
                </Select>
              </FormControl>
              <TextField label="Policy name" value={form.name} onChange={(event) => setForm({ ...form, name: event.target.value })} required fullWidth />
              <TextField label="Description" value={form.description} onChange={(event) => setForm({ ...form, description: event.target.value })} fullWidth multiline minRows={2} />
              <FormControl fullWidth disabled={readOnlyScope}>
                <InputLabel>Policy scope</InputLabel>
                <Select label="Policy scope" value={form.scope} onChange={(event) => setForm({ ...form, scope: event.target.value, target_id: '' })}>
                  {['ORGANIZATION', 'BRANCH', 'SHIFT', 'EMPLOYEE'].map((scope) => <MenuItem key={scope} value={scope}>{scope[0] + scope.slice(1).toLowerCase()}</MenuItem>)}
                </Select>
              </FormControl>
              {form.scope !== 'ORGANIZATION' ? (
                <FormControl fullWidth disabled={readOnlyScope || optionsQuery.isLoading}>
                  <InputLabel>{form.scope[0] + form.scope.slice(1).toLowerCase()}</InputLabel>
                  <Select label={form.scope[0] + form.scope.slice(1).toLowerCase()} value={form.target_id} onChange={(event) => setForm({ ...form, target_id: event.target.value })}>
                    {scopeItems.map((item) => <MenuItem key={item.id} value={String(item.id)}>
                      {form.scope === 'BRANCH' ? item.name : form.scope === 'SHIFT' ? `${item.name} · ${item.branch__name}` : `${item.employee_code} · ${item.name}`}
                    </MenuItem>)}
                  </Select>
                </FormControl>
              ) : null}
            </>
          ) : null}
          {versionOnly || state.mode === 'create' || state.mode === 'clone' ? (
            <Box sx={{ display: 'grid', gridTemplateColumns: { xs: '1fr', sm: '1fr 1fr' }, gap: 2 }}>
              <TextField label="Effective From" type="date" value={form.effective_from} onChange={(event) => setForm({ ...form, effective_from: event.target.value })} InputLabelProps={{ shrink: true }} required />
              <TextField label="Effective To" type="date" value={form.effective_to} onChange={(event) => setForm({ ...form, effective_to: event.target.value })} InputLabelProps={{ shrink: true }} />
            </Box>
          ) : null}
          {versionOnly || state.mode === 'create' ? (
            <Stack spacing={2}>
              <Divider /><Typography variant="h6">Working-time rules</Typography>
              <FormControl fullWidth><InputLabel>Automatic day classification</InputLabel><Select label="Automatic day classification" value={String(form.automatic_classification_enabled)} onChange={(event) => setForm({ ...form, automatic_classification_enabled: event.target.value === 'true' })}><MenuItem value="false">Disabled</MenuItem><MenuItem value="true">Enabled</MenuItem></Select></FormControl>
              <Box sx={{ display: 'grid', gridTemplateColumns: { xs: '1fr', sm: '1fr 1fr' }, gap: 2 }}>
                {['full_day', 'half_day'].map((key) => <Box key={key} sx={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: 1 }}>
                  <FormControl><InputLabel>{key === 'full_day' ? 'Full-day type' : 'Half-day type'}</InputLabel><Select label={key === 'full_day' ? 'Full-day type' : 'Half-day type'} value={form[`${key}_threshold_type`] || ''} onChange={(event) => setForm({ ...form, [`${key}_threshold_type`]: event.target.value })}><MenuItem value="">Not configured</MenuItem><MenuItem value="FIXED_HOURS">Fixed hours</MenuItem><MenuItem value="PERCENTAGE">Percentage</MenuItem></Select></FormControl>
                  <TextField label={key === 'full_day' ? 'Full-day minimum' : 'Half-day minimum'} type="number" inputProps={{ min: 0, step: 0.01 }} value={form[`${key}_threshold_value`] ?? ''} onChange={(event) => setForm({ ...form, [`${key}_threshold_value`]: event.target.value })} helperText={form[`${key}_threshold_type`] === 'PERCENTAGE' ? 'Percent of scheduled net hours' : 'Hours'} />
                </Box>)}
              </Box>
              <Box sx={{ display: 'grid', gridTemplateColumns: { xs: '1fr', sm: '1fr 1fr' }, gap: 2 }}>
                <FormControl><InputLabel>Below half-day</InputLabel><Select label="Below half-day" value={form.below_half_day_status} onChange={(event) => setForm({ ...form, below_half_day_status: event.target.value })}><MenuItem value="REVIEW">Review</MenuItem><MenuItem value="ABSENT">Absent</MenuItem></Select></FormControl>
                <TextField label="Minimum working minutes (optional)" type="number" inputProps={{ min: 0, step: 1 }} value={form.minimum_working_minutes} onChange={(event) => setForm({ ...form, minimum_working_minutes: event.target.value })} />
              </Box>
              <FormControl fullWidth><InputLabel>Grace period</InputLabel><Select label="Grace period" value={String(form.grace_period_enabled)} onChange={(event) => setForm({ ...form, grace_period_enabled: event.target.value === 'true' })}><MenuItem value="false">Disabled</MenuItem><MenuItem value="true">Enabled</MenuItem></Select></FormControl>
              {form.grace_period_enabled ? <TextField label="Grace duration (minutes)" type="number" inputProps={{ min: 0, step: 1 }} value={form.grace_period_minutes} onChange={(event) => setForm({ ...form, grace_period_minutes: event.target.value })} /> : null}
              <FormControl><InputLabel>Late duration display</InputLabel><Select label="Late duration display" value={form.late_duration_display} onChange={(event) => setForm({ ...form, late_duration_display: event.target.value })}><MenuItem value="MINUTES">Minutes</MenuItem><MenuItem value="HOURS_MINUTES">Hours and minutes</MenuItem></Select></FormControl>
              <FormControl><InputLabel>Late calculation method</InputLabel><Select label="Late calculation method" value={form.late_calculation_method} onChange={(event) => setForm({ ...form, late_calculation_method: event.target.value })}><MenuItem value="SHIFT_START_TO_FIRST_CHECK_IN">Shift start to first check-in</MenuItem></Select></FormControl>
              <Divider /><Stack direction="row" justifyContent="space-between" alignItems="center"><Typography variant="h6">Scheduled breaks</Typography><Button onClick={() => setForm({ ...form, breaks: [...form.breaks, { name: '', break_type: 'UNPAID', start_time: '', end_time: '', shift_id: '', is_active: true }] })}>Add break</Button></Stack>
              {form.breaks.map((item, index) => <Box key={item.id || `new-${index}`} sx={{ display: 'grid', gridTemplateColumns: { xs: '1fr', md: '1.2fr 1fr 1fr 1fr 1fr 1fr' }, gap: 1, alignItems: 'center' }}>
                <TextField label="Break name" value={item.name} onChange={(event) => setBreak(index, { name: event.target.value })} />
                <FormControl><InputLabel>Type</InputLabel><Select label="Type" value={item.break_type} onChange={(event) => setBreak(index, { break_type: event.target.value })}><MenuItem value="PAID">Paid</MenuItem><MenuItem value="UNPAID">Unpaid</MenuItem></Select></FormControl>
                <TextField label="Start" type="time" value={item.start_time} onChange={(event) => setBreak(index, { start_time: event.target.value })} InputLabelProps={{ shrink: true }} />
                <TextField label="End" type="time" value={item.end_time} onChange={(event) => setBreak(index, { end_time: event.target.value })} InputLabelProps={{ shrink: true }} />
                <FormControl><InputLabel>Shift</InputLabel><Select label="Shift" value={String(item.shift_id || '')} onChange={(event) => setBreak(index, { shift_id: event.target.value })}><MenuItem value="">All shifts</MenuItem>{(targetOptions.shifts || []).map((shift) => <MenuItem key={shift.id} value={String(shift.id)}>{shift.name}</MenuItem>)}</Select></FormControl>
                <Button color="error" onClick={() => setForm({ ...form, breaks: form.breaks.filter((_, i) => i !== index) })}>Remove</Button>
              </Box>)}
              <Alert severity="info">Punch sessions already exclude time between sessions. Scheduled breaks define scheduled net hours only; actual paid/unpaid breaks remain unavailable until real break events are supported.</Alert>
            </Stack>
          ) : null}
          {state.mode === 'editPolicy' ? (
            <>
              <TextField label="Policy name" value={form.name} onChange={(event) => setForm({ ...form, name: event.target.value })} required fullWidth />
              <TextField label="Description" value={form.description} onChange={(event) => setForm({ ...form, description: event.target.value })} fullWidth multiline minRows={2} />
            </>
          ) : null}
          {state.source ? <Alert severity="info">This is a separate policy. The server records which parent policy and version were copied.</Alert> : null}
          {optionsQuery.isError ? <Alert severity="error">{errorText(optionsQuery.error)}</Alert> : null}
          {optionsQuery.isLoading && form.organization_id ? <Stack direction="row" spacing={1} alignItems="center"><CircularProgress size={18} /><Typography variant="body2">Loading organization scope options…</Typography></Stack> : null}
          {!versionOnly && state.mode !== 'create' ? <Alert severity="info">Policy identity, scope, version dates, and audit history are stored by the backend. Working-time rules are configured in each version.</Alert> : null}
        </Stack>
      </DialogContent>
      <DialogActions sx={{ px: 3, py: 2 }}>
        <Button onClick={onClose} disabled={busyMutation.isPending}>Cancel</Button>
        {state.mode === 'create' || state.mode === 'clone' ? (
          <>
            <Button variant="outlined" onClick={() => submit(false)} disabled={busyMutation.isPending}>Save Draft</Button>
            {canPublish ? <Button variant="contained" onClick={() => submit(true)} disabled={busyMutation.isPending}>Publish Policy</Button> : null}
          </>
        ) : versionOnly ? (
          <>
            <Button variant="outlined" onClick={() => submit(false)} disabled={busyMutation.isPending}>Save Draft</Button>
            {canPublish ? <Button variant="contained" onClick={() => submit(true)} disabled={busyMutation.isPending}>Save &amp; Publish Version</Button> : null}
          </>
        ) : (
          <Button variant="contained" onClick={() => submit(false)} disabled={busyMutation.isPending}>Save Draft</Button>
        )}
      </DialogActions>
    </Dialog>
  )
}

function HistoryDialog({ state, onClose }) {
  const versions = useQuery({
    queryKey: ['attendance-policy-versions', state.policy.id],
    queryFn: ({ signal }) => attendanceRulesApi.versions(state.policy.id, signal),
    enabled: state.kind === 'versions',
  })
  const audit = useQuery({
    queryKey: ['attendance-policy-audit', state.policy.id],
    queryFn: ({ signal }) => attendanceRulesApi.audit(state.policy.id, signal),
    enabled: state.kind === 'audit',
  })
  const rows = state.kind === 'versions' ? versions.data?.results ?? [] : audit.data?.results ?? []
  const query = state.kind === 'versions' ? versions : audit
  return (
    <Dialog open fullWidth maxWidth="md" onClose={onClose}>
      <DialogTitle>{state.kind === 'versions' ? `View Versions · ${state.policy.name}` : `Change History · ${state.policy.name}`}</DialogTitle>
      <DialogContent dividers>
        {query.isLoading ? <CircularProgress size={24} /> : query.isError ? <Alert severity="error">{errorText(query.error)}</Alert> : rows.length ? (
          <Table size="small">
            <TableHead><TableRow>{state.kind === 'versions' ? <><TableCell>Version</TableCell><TableCell>Status</TableCell><TableCell>Effective From</TableCell><TableCell>Effective To</TableCell><TableCell>Published By</TableCell></> : <><TableCell>When</TableCell><TableCell>Action</TableCell><TableCell>Actor</TableCell><TableCell>Details</TableCell></>}</TableRow></TableHead>
            <TableBody>{rows.map((row) => state.kind === 'versions' ? (
              <TableRow key={row.id}><TableCell>v{row.version}</TableCell><TableCell><StatusChip status={row.status} /></TableCell><TableCell>{row.effective_from}</TableCell><TableCell>{row.effective_to || 'No End Date'}</TableCell><TableCell>{row.published_by || '—'}</TableCell></TableRow>
            ) : (
              <TableRow key={row.id}><TableCell>{new Date(row.changed_at).toLocaleString()}</TableCell><TableCell>{row.action}</TableCell><TableCell>{row.actor}</TableCell><TableCell sx={{ maxWidth: 280, whiteSpace: 'normal' }}>{row.reason || JSON.stringify(row.after)}</TableCell></TableRow>
            ))}</TableBody>
          </Table>
        ) : <Alert severity="info">No history is available for this policy yet.</Alert>}
      </DialogContent>
      <DialogActions><Button onClick={onClose}>Close</Button></DialogActions>
    </Dialog>
  )
}

export function AttendanceRulesPage() {
  const user = currentUser()
  const hasPermission = (permission) => user.role === 'SUPERADMIN' || user.permissions?.includes('*') || user.permissions?.includes(permission)
  const canManage = hasPermission('attendance.manage_attendancepolicy')
  const canAssign = hasPermission('attendance.assign_attendancepolicy')
  const canPublish = hasPermission('attendance.publish_attendancepolicy')
  const queryClient = useQueryClient()
  const [dialog, setDialog] = useState(null)
  const [history, setHistory] = useState(null)
  const [search, setSearch] = useState('')
  const [pageSize, setPageSize] = useState(9)
  const [page, setPage] = useState(0)
  const [feedback, setFeedback] = useState('')
  const [error, setError] = useState('')
  const policies = useQuery({ queryKey: ['attendance-policies'], queryFn: ({ signal }) => attendanceRulesApi.list(signal) })
  const publish = useMutation({
    mutationFn: ({ policy, version }) => attendanceRulesApi.publish(policy.id, version.id),
    onSuccess: async () => { await queryClient.invalidateQueries({ queryKey: ['attendance-policies'] }); setFeedback('Policy version published.') },
    onError: (failure) => setError(errorText(failure)),
  })
  const archive = useMutation({
    mutationFn: (policy) => attendanceRulesApi.archive(policy.id),
    onSuccess: async () => { await queryClient.invalidateQueries({ queryKey: ['attendance-policies'] }); setFeedback('Policy archived.') },
    onError: (failure) => setError(errorText(failure)),
  })
  const allPolicies = policies.data?.results ?? []
  const filtered = useMemo(() => allPolicies.filter((item) => `${item.name} ${item.scope_display} ${item.target_name}`.toLowerCase().includes(search.toLowerCase())), [allPolicies, search])
  const totalPages = Math.max(1, Math.ceil(filtered.length / pageSize))
  const visible = filtered.slice(page * pageSize, (page + 1) * pageSize)
  const publishedCount = allPolicies.filter((item) => item.status === 'PUBLISHED').length
  const draftCount = allPolicies.filter((item) => item.status === 'DRAFT').length
  const archivedCount = allPolicies.filter((item) => item.status === 'ARCHIVED').length

  const openNew = () => setDialog({ mode: 'create', form: initialForm(user) })
  const openClone = (policy) => setDialog({
    mode: 'clone', source: policy,
    form: initialForm(user, {
      organization_id: String(policy.organization_id), name: `Copy of ${policy.name}`,
      description: policy.description, scope: policy.scope, target_id: policy.target_id ? String(policy.target_id) : '',
      effective_from: nextDay(),
    }),
  })

  const actionForPolicy = (policy) => {
    if (policy.latest_version?.status === 'DRAFT') {
      setDialog({ mode: 'editVersion', policy, version: policy.latest_version, form: initialForm(user, {
        organization_id: String(policy.organization_id),
        effective_from: policy.latest_version.effective_from, effective_to: policy.latest_version.effective_to || '',
        ...policy.latest_version, breaks: policy.latest_version.breaks || [],
      }) })
    } else if (policy.status === 'PUBLISHED') {
      const previous = policy.latest_version || {}
      setDialog({ mode: 'newVersion', policy, form: initialForm(user, {
        ...previous, organization_id: String(policy.organization_id), effective_from: nextDay(), effective_to: '',
        breaks: (previous.breaks || []).map(({ id, ...item }) => item),
      }) })
    } else {
      setDialog({ mode: 'editPolicy', policy, form: initialForm(user, { name: policy.name, description: policy.description }) })
    }
  }

  return (
    <Box>
      <PageHeader title="Attendance Rules" action={canManage && canAssign ? <Button variant="contained" startIcon={<Plus size={18} />} onClick={openNew}>Add Attendance Policy</Button> : null} />
      <Typography color="text.secondary" sx={{ mt: -1.5, mb: 2.5 }}>Manage policy scope, versioned working-time rules, scheduled breaks, and access.</Typography>

      <Box sx={{ display: 'grid', gridTemplateColumns: { xs: '1fr 1fr', md: 'repeat(4, 1fr)' }, gap: 2, mb: 2.5 }}>
        {[["Total Policies", allPolicies.length, <ShieldCheck size={20} />], ["Active", publishedCount, <Eye size={20} />], ["Draft", draftCount, <Clock3 size={20} />], ["Archived", archivedCount, <Archive size={20} />]].map(([label, value, icon]) => (
          <Card key={label} variant="outlined"><CardContent sx={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', py: '16px !important' }}><Box><Typography variant="body2" color="text.secondary">{label}</Typography><Typography variant="h5" fontWeight={700}>{value}</Typography></Box><Box sx={{ p: 1, borderRadius: 1.5, color: 'primary.main', bgcolor: 'action.hover', display: 'flex' }}>{icon}</Box></CardContent></Card>
        ))}
      </Box>

      <Card variant="outlined" sx={{ mb: 2.5 }}><CardContent sx={{ display: 'flex', gap: 1.5, flexWrap: 'wrap', alignItems: 'center' }}>
        <TextField size="small" label="Search policies" value={search} onChange={(event) => { setSearch(event.target.value); setPage(0) }} sx={{ minWidth: 260, flex: 1 }} />
        <FormControl size="small" sx={{ minWidth: 120 }}><InputLabel>Per page</InputLabel><Select label="Per page" value={pageSize} onChange={(event) => { setPageSize(Number(event.target.value)); setPage(0) }}>{[9, 18, 36].map((size) => <MenuItem key={size} value={size}>{size}</MenuItem>)}</Select></FormControl>
      </CardContent></Card>

      {policies.isLoading ? <Box sx={{ display: 'grid', placeItems: 'center', py: 8 }}><CircularProgress /></Box> : policies.isError ? <Alert severity="error">{errorText(policies.error)}</Alert> : visible.length ? (
        <Box sx={{ display: 'grid', gridTemplateColumns: { xs: '1fr', lg: 'repeat(2, 1fr)' }, gap: 2 }}>
          {visible.map((policy) => (
            <Card key={policy.id} variant="outlined" sx={{ height: '100%' }}>
              <CardContent>
                <Stack spacing={1.8}>
                  <Stack direction="row" alignItems="flex-start" justifyContent="space-between" gap={1}>
                    <Box><Typography variant="h6" fontWeight={700}>{policy.name}</Typography><Typography variant="body2" color="text.secondary">{policy.organization_name} · {policy.scope_display}: {policy.target_name}</Typography></Box><Stack alignItems="flex-end" spacing={0.5}><StatusChip status={policy.status} />{policy.latest_version && policy.latest_version.status !== policy.status ? <StatusChip status={policy.latest_version.status} /> : null}</Stack>
                  </Stack>
                  <Stack direction="row" spacing={1} flexWrap="wrap" useFlexGap>
                    <Chip size="small" variant="outlined" icon={<History size={15} />} label={policy.latest_version ? `v${policy.latest_version.version}` : 'No version'} />
                    {policy.latest_version ? <Chip size="small" variant="outlined" label={`${policy.latest_version.effective_from} → ${policy.latest_version.effective_to || 'No End Date'}`} /> : null}
                    <Chip size="small" variant="outlined" icon={<UsersRound size={15} />} label={`${policy.version_count} Version${policy.version_count === 1 ? '' : 's'}`} />
                  </Stack>
                  {policy.description ? <Typography variant="body2" color="text.secondary">{policy.description}</Typography> : null}
                  <Divider />
                  <Stack direction="row" spacing={1} flexWrap="wrap" useFlexGap>
                    <Button size="small" startIcon={<History size={16} />} onClick={() => setHistory({ kind: 'versions', policy })}>View Versions</Button>
                    <Button size="small" onClick={() => setHistory({ kind: 'audit', policy })}>Change History</Button>
                    {canManage && canAssign ? <Button size="small" startIcon={<Copy size={16} />} onClick={() => openClone(policy)}>Copy Policy</Button> : null}
                    {canManage && (policy.status !== 'ARCHIVED' || policy.latest_version?.status === 'DRAFT') ? <Button size="small" onClick={() => actionForPolicy(policy)}>{policy.latest_version?.status === 'DRAFT' ? 'Edit Draft' : policy.status === 'PUBLISHED' ? 'Create New Version' : 'Edit Policy'}</Button> : null}
                    {canPublish && policy.latest_version?.status === 'DRAFT' ? <Button size="small" variant="contained" onClick={() => publish.mutate({ policy, version: policy.latest_version })} disabled={publish.isPending}>Publish Policy</Button> : null}
                    {canPublish && policy.status === 'PUBLISHED' ? <Button size="small" color="warning" onClick={() => archive.mutate(policy)} disabled={archive.isPending}>Archive Policy</Button> : null}
                  </Stack>
                </Stack>
              </CardContent>
            </Card>
          ))}
        </Box>
      ) : <Alert severity="info">No attendance policies match this search.</Alert>}

      <Card variant="outlined" sx={{ mt: 2.5 }}><CardContent sx={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', gap: 2, flexWrap: 'wrap' }}>
        <Typography variant="body2" color="text.secondary">Showing {filtered.length ? page * pageSize + 1 : 0}–{Math.min((page + 1) * pageSize, filtered.length)} of {filtered.length} policies</Typography>
        <Stack direction="row" spacing={1} alignItems="center"><Button disabled={page === 0} onClick={() => setPage((value) => value - 1)}>Previous</Button><Chip label={page + 1} color="primary" /><Button disabled={page + 1 >= totalPages} onClick={() => setPage((value) => value + 1)}>Next</Button></Stack>
      </CardContent></Card>

      <Stack spacing={2.5} sx={{ mt: 4 }}>
        <Typography variant="h5" fontWeight={700}>Attendance Rule Configuration</Typography>
        {ruleGroups.map((group) => (
          <Box key={group.title}>
            <Stack direction="row" alignItems="center" justifyContent="space-between" sx={{ mb: 1 }}>
              <Box><Typography variant="h6" fontWeight={700}>{group.title}</Typography><Typography variant="body2" color="text.secondary">{group.description}</Typography></Box>
              <Chip size="small" color={group.statusLabel ? 'warning' : group.ready ? 'success' : 'default'} label={group.statusLabel || (group.ready ? 'Foundation enabled' : 'Not implemented')} />
            </Stack>
            <Box sx={{ display: 'grid', gridTemplateColumns: { xs: '1fr', md: 'repeat(2, 1fr)' }, gap: 1.5 }}>
              {group.rules.map(([title, description]) => <Card key={title} variant="outlined"><CardContent sx={{ py: '14px !important' }}><Typography fontWeight={700} gutterBottom>{title}</Typography><Typography variant="body2" color="text.secondary">{description}</Typography>{!group.ready ? <Chip sx={{ mt: 1.5 }} size="small" variant="outlined" label="Configuration unavailable in this phase" /> : null}</CardContent></Card>)}
            </Box>
          </Box>
        ))}
      </Stack>

      <Box sx={{ mt: 3 }}><AdvancedAttendanceRules /></Box>

      {dialog ? <PolicyDialog state={dialog} user={user} onClose={() => setDialog(null)} onSaved={(message) => { setDialog(null); setFeedback(message) }} /> : null}
      {history ? <HistoryDialog state={history} onClose={() => setHistory(null)} /> : null}
      <Snackbar open={Boolean(feedback)} autoHideDuration={5000} onClose={() => setFeedback('')} message={feedback} />
      <Snackbar open={Boolean(error)} autoHideDuration={7000} onClose={() => setError('')} message={error} />
    </Box>
  )
}

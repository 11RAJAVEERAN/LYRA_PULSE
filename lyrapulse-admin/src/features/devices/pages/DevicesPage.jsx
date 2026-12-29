import { useEffect, useRef, useState } from 'react'
import { Alert, Box, Button, CircularProgress, Dialog, DialogActions, DialogContent, DialogTitle, InputAdornment, MenuItem, Paper, Stack, Switch, Table, TableBody, TableCell, TableContainer, TableHead, TableRow, TextField, Typography } from '@mui/material'
import { alpha } from '@mui/material/styles'
import apiClient, { BRANCH_CONTEXT_EVENT } from '../../../services/apiClient'
import { EmptyState } from '../../../components/common/EmptyState'
import { LoadingState } from '../../../components/common/LoadingState'
import { PageHeader } from '../../../components/common/PageHeader'
import { headCellSx } from '../../employees/components/ColumnHeader'

const unwrap = (response) => response.data?.data ?? response.data
const readOneTimeToken = (data, field) => {
  const value = data?.[field]
  if (typeof value !== 'string' || value.trim() === '') {
    throw new Error(`The backend response did not include ${field}. The token may have rotated; rotate it again and copy the new token.`)
  }
  return value
}

// Same button styles as the "Enable…" / "Disable…" buttons on the Attendance Permission page.
const baseActionButtonSx = (theme) => ({
  height: '1.875rem', px: 1.5, fontSize: theme.typography.caption.fontSize, borderRadius: '8px', textTransform: 'none', fontWeight: 500,
})
const containedActionButtonSx = (theme) => ({
  ...baseActionButtonSx(theme),
  bgcolor: theme.palette.primary.light, boxShadow: 'none', '&:hover': { bgcolor: theme.palette.info.dark, boxShadow: 'none' },
})
const outlinedActionButtonSx = (theme) => ({
  ...baseActionButtonSx(theme),
  color: theme.palette.primary.light, borderColor: alpha(theme.palette.primary.light, 0.32),
  '&:hover': { borderColor: theme.palette.primary.light, bgcolor: theme.palette.action.selected },
})

// Same toggle as the switches on the Attendance Permission page (34x20, 14px thumb).
const switchSx = (theme) => ({
  width: 34,
  height: '1.25rem',
  p: 0,
  display: 'flex',
  '& .MuiSwitch-switchBase': {
    p: '3px',
    transitionDuration: '150ms',
    '&.Mui-checked': {
      transform: 'translateX(14px)',
      color: theme.palette.background.paper,
      '& + .MuiSwitch-track': { backgroundColor: theme.palette.primary.light, opacity: 1, border: 0 },
    },
    '&.Mui-disabled': { opacity: 0.55 },
  },
  '& .MuiSwitch-thumb': {
    width: 14,
    height: 14,
    boxSizing: 'border-box',
    backgroundColor: theme.palette.background.paper,
    boxShadow: theme.shadows[1],
  },
  '& .MuiSwitch-track': {
    borderRadius: 10,
    backgroundColor: theme.palette.action.disabled,
    opacity: 1,
    transition: 'background-color 150ms ease',
  },
  '&:hover .MuiSwitch-track': { filter: 'brightness(0.97)' },
})

// Same two-line cell pattern as the Employees table: primary text + secondary caption.
function Primary({ children }) {
  return <Typography variant="body2" sx={{ fontWeight: 600, color: 'text.primary', lineHeight: 1.35 }} noWrap>{children}</Typography>
}
function Secondary({ children }) {
  return <Typography variant="caption" color="text.secondary" sx={{ display: 'block', lineHeight: 1.3, fontVariantNumeric: 'tabular-nums' }} noWrap>{children}</Typography>
}

export function DevicesPage() {
  const [devices, setDevices] = useState([])
  const [branches, setBranches] = useState([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState('')
  const [form, setForm] = useState({ device_id: '', name: '', branch_id: '', replace_device_id: '' })
  const [token, setToken] = useState('')
  const [tokenInfo, setTokenInfo] = useState(null)
  const [showToken, setShowToken] = useState(true)
  const [copied, setCopied] = useState(false)
  const [rotationTarget, setRotationTarget] = useState(null)
  const [rotatingDeviceId, setRotatingDeviceId] = useState('')
  const [rotationError, setRotationError] = useState('')
  const [provisioning, setProvisioning] = useState(false)
  const [notice, setNotice] = useState('')
  const [diagnosticDevice, setDiagnosticDevice] = useState(null)
  const [diagnostics, setDiagnostics] = useState([])
  const [diagnosticsLoading, setDiagnosticsLoading] = useState(false)
  const provisionLock = useRef(false)
  const rotationLock = useRef(false)

  const reload = async (silent = false) => {
    if (!silent) setLoading(true)
    setError('')
    try {
      const [deviceRes, branchRes] = await Promise.all([
        apiClient.get('/devices/'), apiClient.get('/branches/'),
      ])
      setDevices(unwrap(deviceRes) || [])
      setBranches(unwrap(branchRes) || [])
    } catch (e) { setError(e?.response?.data?.message || 'Unable to load devices. Check your role and branch access.') }
    finally { if (!silent) setLoading(false) }
  }
  useEffect(() => {
    void reload()
    const timer = setInterval(() => { void reload(true) }, 15000)
    return () => clearInterval(timer)
  }, [])
  useEffect(() => {
    window.addEventListener(BRANCH_CONTEXT_EVENT, reload)
    return () => window.removeEventListener(BRANCH_CONTEXT_EVENT, reload)
  }, [])

  const provision = async (event) => {
    event.preventDefault()
    if (provisionLock.current) return
    provisionLock.current = true
    setProvisioning(true); setError(''); setNotice('')
    try {
      const selectedBranchDevice = devices.find(d => String(d.branch_id) === String(form.branch_id) && d.is_active)
      if (selectedBranchDevice && form.replace_device_id !== selectedBranchDevice.device_id) {
        throw new Error('Select the current active device to confirm replacement.')
      }
      const payload = { ...form }
      if (!payload.replace_device_id) delete payload.replace_device_id
      const response = await apiClient.post('/devices/', payload)
      const data = unwrap(response)
      setToken(readOneTimeToken(data, 'provisioning_token'))
      setTokenInfo({ kind: 'provision', device_id: data.device_id || form.device_id, name: data.name || form.name })
      setShowToken(true)
      setCopied(false)
      setForm({ device_id: '', name: '', branch_id: '', replace_device_id: '' })
      setNotice('Device provisioned. Copy the one-time token into secure device configuration.')
      await reload()
    } catch (e) { setError(e?.response?.data?.message || e?.message || 'Device provisioning failed.') }
    finally { provisionLock.current = false; setProvisioning(false) }
  }
  const toggle = async (device) => {
    try {
      await apiClient.patch('/devices/', { device_id: device.device_id, is_active: !device.is_active })
      await reload()
    } catch (e) { setError(e?.response?.data?.message || 'Device update failed.') }
  }
  const rotateToken = async () => {
    if (!rotationTarget || rotationLock.current) return
    const device = rotationTarget
    rotationLock.current = true
    setError(''); setRotationError(''); setNotice(''); setRotatingDeviceId(device.device_id)
    try {
      const response = await apiClient.post(`/devices/${encodeURIComponent(device.device_id)}/rotate-token/`)
      const data = unwrap(response)
      const rotatedToken = readOneTimeToken(data, 'rotated_token')
      setToken(rotatedToken)
      setTokenInfo({ kind: 'rotation', device_id: data.device_id || device.device_id, name: data.name || device.name })
      setShowToken(true)
      setCopied(false)
      setRotationTarget(null)
      setNotice('Device token rotated. The previous token is no longer valid.')
      void reload()
    } catch (e) {
      const message = e?.response?.data?.message || e?.message || 'Device token rotation failed.'
      setRotationError(message)
      setError(message)
    }
    finally { rotationLock.current = false; setRotatingDeviceId('') }
  }
  const closeToken = () => {
    setToken('')
    setTokenInfo(null)
    setShowToken(true)
    setCopied(false)
  }
  const copyToken = async () => {
    if (!token) return
    try {
      await navigator.clipboard.writeText(token)
      setCopied(true)
    } catch {
      setError('Unable to copy the token. Select and copy it manually before closing this dialog.')
    }
  }
  const viewDiagnostics = async (device) => {
    setDiagnosticDevice(device); setDiagnostics([]); setDiagnosticsLoading(true)
    try {
      const response = await apiClient.get(`/devices/${encodeURIComponent(device.device_id)}/diagnostics/?limit=50`)
      setDiagnostics(unwrap(response) || [])
    } catch (e) { setError(e?.response?.data?.message || 'Unable to load device diagnostics.') }
    finally { setDiagnosticsLoading(false) }
  }

  return <Box sx={{ minWidth: 0, maxWidth: '100%' }}>
    <PageHeader title="Device Management" subtitle="Provision devices, manage branch association, and monitor registered fingerprint devices." />
    {error ? <Alert severity="error" sx={{ mb: 2 }}>{error}</Alert> : null}{notice ? <Alert severity="info" sx={{ mb: 2 }}>{notice}</Alert> : null}
    <Paper component="form" onSubmit={provision} sx={{ p: { xs: 1.75, md: 2.25 }, border: '1px solid', borderColor: 'divider', borderRadius: 2, minWidth: 0, mb: 2 }}>
      <Typography variant="h6" sx={{ mb: 1.5, fontWeight: 700 }}>Provision Device</Typography>
      <Stack direction={{ xs: 'column', md: 'row' }} gap={1.25} alignItems="stretch">
        <TextField label="Device ID" required fullWidth disabled={provisioning} value={form.device_id} onChange={e => setForm({ ...form, device_id: e.target.value })} />
        <TextField label="Name" fullWidth disabled={provisioning} value={form.name} onChange={e => setForm({ ...form, name: e.target.value })} />
        <TextField select label="Branch" required fullWidth disabled={provisioning} value={form.branch_id} onChange={e => setForm({ ...form, branch_id: e.target.value, replace_device_id: '' })} sx={{ minWidth: { md: 155 } }}>
          {branches.map(b => <MenuItem key={b.id} value={b.id}>{b.name}</MenuItem>)}
        </TextField>
        {devices.some(d => String(d.branch_id) === String(form.branch_id) && d.is_active) ? <TextField select label="Replace active device" required fullWidth disabled={provisioning} value={form.replace_device_id} onChange={e => setForm({ ...form, replace_device_id: e.target.value })} sx={{ minWidth: { md: 180 } }}>
          <MenuItem value="">Select current device</MenuItem>
          {devices.filter(d => String(d.branch_id) === String(form.branch_id) && d.is_active).map(d => <MenuItem key={d.device_id} value={d.device_id}>{d.name || d.device_id}</MenuItem>)}
        </TextField> : null}
        <Button type="submit" variant="contained" disabled={provisioning} sx={{ minWidth: 118, minHeight: '3.5rem', whiteSpace: 'nowrap' }}>{provisioning ? <CircularProgress size={18} color="inherit" /> : 'Provision'}</Button>
      </Stack>
    </Paper>
    <Paper variant="outlined" sx={{ overflow: 'hidden', minWidth: 0, maxWidth: '100%' }}>
      <Box sx={{ px: 2, py: 1.5 }}>
        <Typography variant="h6" component="h2">Registered devices</Typography>
      </Box>
      {loading ? <LoadingState label="Loading devices…" /> : devices.length === 0 ? <EmptyState compact title="No devices registered" description="Provision a device above to see it here." /> : <TableContainer sx={{ border: 0, borderTop: '1px solid', borderColor: 'divider', borderRadius: 0, maxHeight: 'min(690px, max(calc(100vh - 300px), 448px))', '& .MuiTableHead-root .MuiTableCell-head': { position: 'sticky', top: 0, zIndex: 2 } }}>
        <Table aria-label="Registered devices" size="small" sx={{ minWidth: 960 }}>
          <TableHead>
            <TableRow>
              {['Device', 'Branch', 'Active', 'Connection', 'Health', 'Queue / Heap', 'Last seen'].map((title) => <TableCell key={title} sx={headCellSx}>{title}</TableCell>)}
              <TableCell align="right" sx={headCellSx}>Actions</TableCell>
            </TableRow>
          </TableHead>
          <TableBody>
            {devices.map(d => <TableRow key={d.device_id} hover sx={{ height: '4rem', '& td': { py: 1.25, px: 1.5, fontSize: '0.875rem', verticalAlign: 'middle', whiteSpace: 'nowrap' } }}>
              <TableCell><Primary>{d.name || d.device_id}</Primary><Secondary>{d.device_id}</Secondary></TableCell>
              <TableCell>{d.branch_name}</TableCell>
              <TableCell>{d.is_active ? 'Yes' : 'No'}</TableCell>
              <TableCell>{d.status || 'Offline'}</TableCell>
              <TableCell>{d.health_status || 'UNKNOWN'}{d.health_details?.sensor_ready === false ? ' · Sensor unavailable' : d.health_details?.sensor_ready === true ? ' · Sensor ready' : ''}</TableCell>
              <TableCell>{d.health_details?.pending_events ?? '—'} pending · {d.health_details?.free_heap != null ? `${Math.round(d.health_details.free_heap / 1024)} KB` : '—'}</TableCell>
              <TableCell>{d.last_seen ? new Date(d.last_seen).toLocaleString() : 'Never'}</TableCell>
              <TableCell align="right"><Stack direction="row" sx={{ alignItems: 'center', justifyContent: 'flex-end', gap: 1 }}><Switch size="small" checked={d.is_active} onChange={() => toggle(d)} inputProps={{ 'aria-label': `Activate ${d.device_id}` }} sx={switchSx} /><Button variant="contained" onClick={() => viewDiagnostics(d)} sx={containedActionButtonSx}>Logs</Button><Button variant="outlined" disabled={Boolean(rotatingDeviceId)} onClick={() => setRotationTarget(d)} sx={outlinedActionButtonSx}>{rotatingDeviceId === d.device_id ? <CircularProgress size={18} /> : 'Rotate token'}</Button></Stack></TableCell>
            </TableRow>)}
          </TableBody>
        </Table>
      </TableContainer>}
    </Paper>
    <Dialog open={Boolean(diagnosticDevice)} onClose={() => setDiagnosticDevice(null)} fullWidth maxWidth="md">
      <DialogTitle>Device diagnostics · {diagnosticDevice?.name || diagnosticDevice?.device_id}</DialogTitle>
      <DialogContent dividers>
        {diagnosticsLoading ? <CircularProgress size={24} /> : diagnostics.length ? <Stack spacing={1}>{diagnostics.map(item => <Alert key={item.id} severity={item.severity === 'ERROR' ? 'error' : item.severity === 'WARNING' ? 'warning' : 'info'}>
          <strong>{item.code}</strong> · {item.subsystem} · {new Date(item.created_at).toLocaleString()}<br />{item.message || 'No additional detail'}{item.resolved_at ? ` · Resolved ${new Date(item.resolved_at).toLocaleString()}` : ' · Unresolved'}
        </Alert>)}</Stack> : <Typography color="text.secondary">No device diagnostics have been reported.</Typography>}
      </DialogContent>
      <DialogActions><Button onClick={() => viewDiagnostics(diagnosticDevice)} disabled={!diagnosticDevice || diagnosticsLoading}>Refresh</Button><Button onClick={() => setDiagnosticDevice(null)}>Close</Button></DialogActions>
    </Dialog>
    <Dialog open={Boolean(rotationTarget)} onClose={() => rotatingDeviceId ? null : setRotationTarget(null)} fullWidth maxWidth="sm">
      <DialogTitle>Rotate Device Token?</DialogTitle>
      <DialogContent>
        {rotationError ? <Alert severity="error" sx={{ mb: 2 }}>{rotationError}</Alert> : null}
        <Typography>Rotating this device token will immediately invalidate the current credential.</Typography>
        <Typography sx={{ mt: 1 }}>Update the ESP32 device&apos;s local <code>config_local.py</code> with the new token. Until that is done, the device cannot authenticate with the backend.</Typography>
      </DialogContent>
      <DialogActions>
        <Button disabled={Boolean(rotatingDeviceId)} onClick={() => { setRotationError(''); setRotationTarget(null) }}>Cancel</Button>
        <Button variant="contained" disabled={Boolean(rotatingDeviceId)} onClick={rotateToken}>{rotatingDeviceId ? <CircularProgress size={18} /> : 'Confirm Rotation'}</Button>
      </DialogActions>
    </Dialog>
    <Dialog open={Boolean(token)} onClose={() => {}} fullWidth maxWidth="sm" scroll="paper">
      <DialogTitle>{tokenInfo?.kind === 'rotation' ? 'New Device Token Generated' : 'Device Token Generated'}</DialogTitle>
      <DialogContent>
        <Typography sx={{ mb: 2 }}>
          {tokenInfo?.kind === 'rotation'
            ? 'Your new device authentication token has been generated successfully.'
            : 'Your device authentication token has been generated successfully. Copy and securely store it before closing this window. The original token cannot be retrieved again after this dialog is closed.'}
        </Typography>
        <Stack spacing={1.5} sx={{ mb: 2 }}>
          <TextField label="Device Name" fullWidth value={tokenInfo?.name || '—'} inputProps={{ readOnly: true }} />
          <TextField label="Device ID" fullWidth value={tokenInfo?.device_id || ''} inputProps={{ readOnly: true }} />
          <TextField
            label={tokenInfo?.kind === 'rotation' ? 'New Token' : 'Generated Token'}
            fullWidth multiline minRows={3} maxRows={8}
            value={showToken ? token : '•'.repeat(token.length)}
            inputProps={{ readOnly: true, 'aria-label': 'Device authentication token', style: { overflowWrap: 'anywhere', wordBreak: 'break-all', fontFamily: 'ui-monospace, SFMono-Regular, Menlo, Monaco, Consolas, monospace' } }}
            InputProps={{ endAdornment: <InputAdornment position="end"><Button onClick={() => setShowToken(value => !value)}>{showToken ? 'Hide' : 'Show'}</Button></InputAdornment> }}
          />
        </Stack>
        <Alert severity="warning">
          {tokenInfo?.kind === 'rotation'
            ? 'The previous token is no longer valid. Update the ESP32 config_local.py with this new token.'
            : 'Copy this token and add it to the ESP32 config_local.py. The original token is shown only once.'}
        </Alert>
        {copied ? <Alert severity="success" sx={{ mt: 2 }}>Token copied successfully.</Alert> : null}
      </DialogContent>
      <DialogActions>
        <Button variant="contained" onClick={copyToken}>Copy Token</Button>
        <Button onClick={closeToken}>Close</Button>
      </DialogActions>
    </Dialog>
  </Box>
}

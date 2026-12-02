import { Fragment, useEffect, useState } from 'react'
import {
  Alert, Box, Button, Chip, CircularProgress, Dialog, DialogActions, DialogContent,
  DialogTitle, IconButton, MenuItem, Paper, Snackbar, Stack, Tab, Tabs, Table,
  TableBody, TableCell, TableContainer, TableHead, TableRow, TextField, Typography,
} from '@mui/material'
import { Check, ChevronDown, ChevronUp, X } from 'lucide-react'
import { leaveApprovalApi } from '../api/leaveApprovalApi'

const tabs = [
  { label: 'Pending', value: 'PENDING', color: 'warning' },
  { label: 'Approved', value: 'APPROVED', color: 'success' },
  { label: 'Rejected', value: 'REJECTED', color: 'error' },
]
const formatDate = (date) => date ? new Date(`${date}T00:00:00`).toLocaleDateString(undefined, { weekday: 'short', day: '2-digit', month: 'short', year: 'numeric' }) : '—'

export function ApprovalRequestsPage() {
  const [tab, setTab] = useState('PENDING')
  const [filters, setFilters] = useState({ applied_from: '', applied_to: '', leave_type: '', search: '' })
  const [query, setQuery] = useState(filters)
  const [page, setPage] = useState(1)
  const [result, setResult] = useState({ results: [], count: 0, counts: {} })
  const [loading, setLoading] = useState(true)
  const [expanded, setExpanded] = useState({})
  const [decision, setDecision] = useState(null)
  const [busy, setBusy] = useState(false)
  const [notice, setNotice] = useState('')

  const load = async () => {
    setLoading(true)
    try {
      const data = await leaveApprovalApi.list({ ...query, status: tab, page, page_size: 10 })
      setResult(data)
    } catch (error) {
      setNotice(error.response?.data?.message || 'Unable to load approval requests.')
    } finally {
      setLoading(false)
    }
  }

  useEffect(() => { load() }, [tab, page, query])

  const updateFilter = (key, value) => setFilters((current) => ({ ...current, [key]: value }))
  const search = () => { setPage(1); setQuery({ ...filters }) }
  const clear = () => {
    const empty = { applied_from: '', applied_to: '', leave_type: '', search: '' }
    setFilters(empty); setPage(1); setQuery(empty)
  }

  const confirmDecision = async () => {
    if (!decision) return
    setBusy(true)
    try {
      await leaveApprovalApi.decide(decision.id, decision.action)
      setNotice(decision.action === 'approve' ? 'Leave request approved.' : 'Leave request rejected.')
      setDecision(null)
      await load()
    } catch (error) {
      setNotice(error.response?.data?.message || 'This request could not be updated.')
    } finally {
      setBusy(false)
    }
  }

  return (
    <Box sx={{ p: { xs: 2, md: 3 }, minWidth: 0 }}>
      <Paper variant="outlined" sx={{ overflow: 'hidden', borderRadius: 2 }}>
        <Box sx={{ px: 2.5, pt: 2.25 }}>
          <Typography variant="h6" fontWeight={650}>Approval Requests</Typography>
          <Typography color="text.secondary" variant="body2" sx={{ mt: 0.5 }}>View requests based on their submission date, regardless of the actual leave dates</Typography>
          <Stack direction={{ xs: 'column', lg: 'row' }} spacing={1.5} alignItems={{ lg: 'center' }} sx={{ mt: 2.25 }}>
            <Tabs value={tab} onChange={(_, value) => { setTab(value); setPage(1) }} sx={{ minHeight: 44, flexShrink: 0 }}>
              {tabs.map((item) => <Tab key={item.value} value={item.value} label={<Stack direction="row" spacing={0.75} alignItems="center"><span>{item.label}</span>{result.counts?.[item.value] > 0 && <Chip size="small" label={result.counts[item.value]} />}</Stack>} sx={{ minHeight: 44, textTransform: 'none', px: 1.5 }} />)}
            </Tabs>
            <Stack direction={{ xs: 'column', sm: 'row' }} spacing={1} sx={{ flex: 1, minWidth: 0 }}>
              <TextField size="small" type="date" label="Submitted from" value={filters.applied_from} onChange={(e) => updateFilter('applied_from', e.target.value)} InputLabelProps={{ shrink: true }} />
              <TextField size="small" type="date" label="Submitted to" value={filters.applied_to} onChange={(e) => updateFilter('applied_to', e.target.value)} InputLabelProps={{ shrink: true }} />
              <TextField select size="small" label="Leave type" value={filters.leave_type} onChange={(e) => updateFilter('leave_type', e.target.value)} sx={{ minWidth: 140 }}>
                <MenuItem value="">All types</MenuItem>{(result.leave_types || []).map((type) => <MenuItem key={type} value={type}>{type}</MenuItem>)}
              </TextField>
              <TextField size="small" placeholder="Write Employee Name" value={filters.search} onChange={(e) => updateFilter('search', e.target.value)} onKeyDown={(e) => e.key === 'Enter' && search()} sx={{ minWidth: 180, flex: 1 }} />
              <Button variant="contained" onClick={search}>Search</Button>
              <Button variant="outlined" onClick={clear}>Clear</Button>
            </Stack>
          </Stack>
        </Box>
        <TableContainer sx={{ mt: 1.5, minHeight: 360 }}>
          <Table sx={{ minWidth: 1050 }}>
            <TableHead><TableRow sx={{ bgcolor: 'action.hover' }}>
              {['Type', 'Requested by', 'Details', 'Mode', 'L1 Approval', 'L2 Approval', 'Status', 'Actions'].map((title) => <TableCell key={title} sx={{ fontWeight: 650, whiteSpace: 'nowrap' }}>{title}</TableCell>)}
            </TableRow></TableHead>
            <TableBody>
              {loading && <TableRow><TableCell colSpan={8} align="center" sx={{ py: 8 }}><CircularProgress size={28} /></TableCell></TableRow>}
              {!loading && result.results?.length === 0 && <TableRow><TableCell colSpan={8} align="center" sx={{ py: 8, color: 'text.secondary' }}>No {tab.toLowerCase()} leave requests found.</TableCell></TableRow>}
              {!loading && result.results?.map((leave) => <Fragment key={leave.id}>
                <TableRow key={leave.id} hover>
                  <TableCell><Typography fontWeight={600}>Leave</Typography><Typography variant="caption" color="text.secondary">{leave.leave_type}</Typography></TableCell>
                  <TableCell><Typography fontWeight={600}>{leave.employee_code} - {leave.employee_name}</Typography><Typography variant="caption" color="text.secondary">{leave.department_name || leave.designation_name || leave.branch_name}</Typography></TableCell>
                  <TableCell sx={{ minWidth: 230 }}><Typography variant="caption" color="text.secondary">From　　　　　　　　　To</Typography><Typography variant="body2" fontWeight={600}>{formatDate(leave.start_date)}　→　{formatDate(leave.end_date)}</Typography><Typography variant="caption">{leave.total_days} Day(s)</Typography></TableCell>
                  <TableCell><Chip size="small" variant="outlined" label="None" /></TableCell><TableCell>—</TableCell><TableCell>—</TableCell>
                  <TableCell><Chip size="small" variant="outlined" color={tabs.find((item) => item.value === leave.status)?.color || 'default'} label={leave.status[0] + leave.status.slice(1).toLowerCase()} /></TableCell>
                  <TableCell><Stack direction="row" spacing={0.5} alignItems="center"><Button size="small" variant="outlined" endIcon={expanded[leave.id] ? <ChevronUp size={15} /> : <ChevronDown size={15} />} onClick={() => setExpanded((old) => ({ ...old, [leave.id]: !old[leave.id] }))}>{expanded[leave.id] ? 'View Less' : 'View More'}</Button>
                    {tab === 'PENDING' && <><IconButton aria-label="Reject leave" color="error" size="small" onClick={() => setDecision({ id: leave.id, action: 'reject' })}><X size={19} /></IconButton><IconButton aria-label="Approve leave" color="success" size="small" onClick={() => setDecision({ id: leave.id, action: 'approve' })}><Check size={19} /></IconButton></>}
                  </Stack></TableCell>
                </TableRow>
                {expanded[leave.id] && <TableRow key={`${leave.id}-details`}><TableCell colSpan={8} sx={{ bgcolor: 'action.hover' }}><Stack direction={{ xs: 'column', sm: 'row' }} spacing={5}><Box><Typography variant="caption" color="text.secondary">Days</Typography><Typography>{leave.total_days}</Typography></Box><Box><Typography variant="caption" color="text.secondary">Employee&apos;s Reason</Typography><Typography>{leave.reason}</Typography></Box><Box><Typography variant="caption" color="text.secondary">Applied on</Typography><Typography>{new Date(leave.applied_at).toLocaleString()}</Typography></Box></Stack></TableCell></TableRow>}
              </Fragment>)}
            </TableBody>
          </Table>
        </TableContainer>
        <Stack direction="row" justifyContent="space-between" alignItems="center" sx={{ px: 2, py: 1.5, borderTop: 1, borderColor: 'divider' }}>
          <Typography variant="body2" color="text.secondary">Showing {result.count ? (page - 1) * 10 + 1 : 0} to {Math.min(page * 10, result.count || 0)} of {result.count || 0} Results</Typography>
          <Stack direction="row" spacing={1} alignItems="center"><Button disabled={page <= 1 || loading} onClick={() => setPage(page - 1)}>Previous</Button><Chip label={page} color="primary" /><Button disabled={page * 10 >= (result.count || 0) || loading} onClick={() => setPage(page + 1)}>Next</Button></Stack>
        </Stack>
      </Paper>

      <Dialog open={Boolean(decision)} onClose={() => !busy && setDecision(null)} maxWidth="sm" fullWidth>
        <DialogTitle>{decision?.action === 'approve' ? 'Accept Leave Request?' : 'Reject Leave Request?'}</DialogTitle>
        <DialogContent dividers><Typography color="text.secondary">{decision?.action === 'approve' ? 'By accepting this request, the employee will be granted leave for the specified duration.' : 'This leave request will be marked as rejected.'}</Typography></DialogContent>
        <DialogActions sx={{ p: 2 }}><Button disabled={busy} onClick={() => setDecision(null)}>No</Button><Button variant="contained" color={decision?.action === 'approve' ? 'primary' : 'error'} disabled={busy} onClick={confirmDecision}>{busy ? 'Saving…' : 'Yes'}</Button></DialogActions>
      </Dialog>
      <Snackbar open={Boolean(notice)} autoHideDuration={4500} onClose={() => setNotice('')} anchorOrigin={{ vertical: 'bottom', horizontal: 'center' }}><Alert severity={notice.includes('Unable') || notice.includes('could not') ? 'error' : 'success'} onClose={() => setNotice('')}>{notice}</Alert></Snackbar>
    </Box>
  )
}

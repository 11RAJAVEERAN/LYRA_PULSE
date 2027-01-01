import { Fragment, useEffect, useState } from 'react'
import {
  Alert, Box, Button, Card, Chip, Dialog, DialogActions, DialogContent, DialogTitle, IconButton,
  InputAdornment, MenuItem, Paper, Snackbar, Stack, Tab, Tabs, Table, TableBody, TableCell,
  TableContainer, TableHead, TableRow, TablePagination, TextField, Tooltip, Typography,
} from '@mui/material'
import { alpha } from '@mui/material/styles'
import { Check, ChevronDown, ChevronUp, X } from 'lucide-react'
import { EmptyState } from '../../../components/common/EmptyState'
import { LoadingState } from '../../../components/common/LoadingState'
import { PageHeader } from '../../../components/common/PageHeader'
import { SearchInput } from '../../../components/common/SearchInput'
import { StatusChip } from '../../../components/common/StatusChip'
import { headCellSx } from '../../employees/components/ColumnHeader'
import { leaveApprovalApi } from '../api/leaveApprovalApi'

const PAGE_SIZE = 10
const dash = '—'

const tabs = [
  { label: 'Pending', value: 'PENDING', color: 'warning' },
  { label: 'Approved', value: 'APPROVED', color: 'success' },
  { label: 'Rejected', value: 'REJECTED', color: 'error' },
]

// Same date format as the Employees table (e.g. 03 Dec 2026).
const formatDate = (date) => {
  if (!date) return dash
  const parsed = new Date(`${date}T00:00:00`)
  return Number.isNaN(parsed.getTime()) ? dash : parsed.toLocaleDateString('en-GB', { day: '2-digit', month: 'short', year: 'numeric' })
}

// Same two-line cell pattern as the Employees table: primary text + secondary caption.
function Primary({ children, title }) {
  return <Typography variant="body2" title={title} sx={{ fontWeight: 600, color: 'text.primary', lineHeight: 1.35 }} noWrap>{children}</Typography>
}
function Secondary({ children, title }) {
  return <Typography variant="caption" title={title} color="text.secondary" sx={{ display: 'block', lineHeight: 1.3, fontVariantNumeric: 'tabular-nums' }} noWrap>{children}</Typography>
}

// Label sits above the control so it can never overlap the value.
function FilterField({ label, sx, children }) {
  return (
    <Box sx={{ display: 'flex', flexDirection: 'column', gap: 0.5, minWidth: 0, ...sx }}>
      <Typography variant="caption" color="text.secondary" sx={{ fontWeight: 600, lineHeight: 1.2 }}>{label || '\u00A0'}</Typography>
      {children}
    </Box>
  )
}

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
      const data = await leaveApprovalApi.list({ ...query, status: tab, page, page_size: PAGE_SIZE })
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

  const isError = notice.includes('Unable') || notice.includes('could not')
  const rows = result.results || []

  return (
    <Box sx={{ minWidth: 0, maxWidth: '100%' }}>
      <PageHeader
        title="Approval Requests"
        // subtitle="View requests based on their submission date, regardless of the actual leave dates"
      />

      {/* Toolbar card: same Card + padding as the Employees page */}
      <Card sx={{ mb: 2 }}>
        <Box sx={{ p: { xs: 1.5, sm: 2 } }}>
          <Stack sx={{ gap: 2 }}>
            <Tabs
              value={tab}
              onChange={(_, value) => { setTab(value); setPage(1) }}
              variant="scrollable"
              scrollButtons={false}
              sx={(theme) => ({
                alignSelf: 'flex-start', maxWidth: '100%', minHeight: '2.5rem', p: 0.5,
                border: `1px solid ${theme.palette.divider}`, borderRadius: 1, backgroundColor: 'background.paper',
                '& .MuiTabs-indicator': { display: 'none' },
                '& .MuiTabs-flexContainer': { gap: 0.5 },
              })}
            >
              {tabs.map((item) => (
                <Tab
                  key={item.value}
                  value={item.value}
                  disableRipple
                  label={(
                    <Stack direction="row" sx={{ gap: 0.75, alignItems: 'center' }}>
                      <span>{item.label}</span>
                      {result.counts?.[item.value] > 0 && (
                        <Chip
                          size="small"
                          label={result.counts[item.value]}
                          sx={(theme) => ({
                            height: '1.25rem', fontSize: '0.75rem', fontWeight: 600,
                            ...(tab === item.value
                              ? { backgroundColor: alpha(theme.palette.common.white, 0.9), color: 'primary.main' }
                              : { backgroundColor: 'action.selected', color: 'text.secondary' }),
                          })}
                        />
                      )}
                    </Stack>
                  )}
                  sx={(theme) => ({
                    minHeight: '2rem', minWidth: 0, px: 1.75, py: 0.5, borderRadius: 1,
                    color: 'text.primary',
                    '&.Mui-selected': { color: 'primary.contrastText', background: theme.palette.lyra.primaryGradient },
                    '&.Mui-selected:hover': { boxShadow: 'inset 0 0 0 100vmax rgba(0, 0, 0, 0.22)' },
                  })}
                />
              ))}
            </Tabs>

            <Box sx={{ display: 'flex', flexWrap: 'wrap', alignItems: 'flex-end', gap: 1.5 }}>
              <FilterField label="Submitted from" sx={{ flex: { xs: '1 1 100%', sm: '1 1 150px' }, maxWidth: { sm: 190 } }}>
                <TextField size="small" type="date" fullWidth value={filters.applied_from}
                  onChange={(e) => updateFilter('applied_from', e.target.value)}
                  slotProps={{ htmlInput: { 'aria-label': 'Submitted from' } }} />
              </FilterField>

              <FilterField label="Submitted to" sx={{ flex: { xs: '1 1 100%', sm: '1 1 150px' }, maxWidth: { sm: 190 } }}>
                <TextField size="small" type="date" fullWidth value={filters.applied_to}
                  onChange={(e) => updateFilter('applied_to', e.target.value)}
                  slotProps={{ htmlInput: { 'aria-label': 'Submitted to' } }} />
              </FilterField>

              <FilterField label="Leave type" sx={{ flex: { xs: '1 1 100%', sm: '1 1 150px' }, maxWidth: { sm: 190 } }}>
                <TextField select size="small" fullWidth value={filters.leave_type}
                  onChange={(e) => updateFilter('leave_type', e.target.value)}
                  slotProps={{ select: { displayEmpty: true }, htmlInput: { 'aria-label': 'Leave type' } }}>
                  <MenuItem value="">All types</MenuItem>
                  {(result.leave_types || []).map((type) => <MenuItem key={type} value={type}>{type}</MenuItem>)}
                </TextField>
              </FilterField>

              <FilterField label="Employee name" sx={{ flex: { xs: '1 1 100%', sm: '2 1 220px' } }}>
                <Box onKeyDown={(e) => e.key === 'Enter' && search()}>
                  <SearchInput value={filters.search} onChange={(value) => updateFilter('search', value)} label="Employee name" placeholder="Write Employee Name" />
                </Box>
              </FilterField>

              <FilterField label="" sx={{ flex: { xs: '1 1 100%', sm: '0 0 auto' } }}>
                <Stack direction="row" sx={{ gap: 1 }}>
                  <Button variant="contained" onClick={search} sx={{ flex: { xs: 1, sm: 'none' } }}>Search</Button>
                  <Button variant="outlined" onClick={clear} sx={{ flex: { xs: 1, sm: 'none' } }}>Clear</Button>
                </Stack>
              </FilterField>
            </Box>
          </Stack>
        </Box>
      </Card>

      {/* Table: same Paper / TableContainer / sticky header / row height as the Employees table */}
      <Paper variant="outlined" sx={{ overflow: 'hidden', minWidth: 0, maxWidth: '100%' }}>
        {loading && rows.length === 0 ? (
          <LoadingState label="Loading approval requests…" />
        ) : !loading && rows.length === 0 ? (
          <EmptyState
            title={`No ${tab.toLowerCase()} leave requests`}
            description="Try a different date range or clear the filters."
          />
        ) : (
          <>
            <TableContainer sx={{ border: 0, borderRadius: 0, maxHeight: 'min(690px, max(calc(100vh - 300px), 448px))', '& .MuiTableHead-root .MuiTableCell-head': { position: 'sticky', top: 0, zIndex: 2 } }}>
              <Table aria-label="Approval requests" size="small" sx={{ minWidth: 960 }}>
                <TableHead>
                  <TableRow>
                    {['Type', 'Requested by', 'Details', 'Mode', 'L1 Approval', 'L2 Approval', 'Status'].map((title) => (
                      <TableCell key={title} sx={headCellSx}>{title}</TableCell>
                    ))}
                    <TableCell align="right" sx={headCellSx}>Actions</TableCell>
                  </TableRow>
                </TableHead>
                <TableBody sx={{ opacity: loading ? 0.6 : 1, transition: 'opacity 150ms ease' }}>
                  {rows.map((leave) => {
                    const subtitle = leave.department_name || leave.designation_name || leave.branch_name
                    const fullName = `${leave.employee_code} - ${leave.employee_name}`
                    const statusLabel = leave.status[0] + leave.status.slice(1).toLowerCase()
                    return (
                      <Fragment key={leave.id}>
                        <TableRow hover sx={{ height: '4rem', '& td': { py: 1.25, px: 1.5, fontSize: '0.875rem', verticalAlign: 'middle', whiteSpace: 'nowrap' } }}>
                          <TableCell>
                            <Primary>Leave</Primary>
                            <Secondary>{leave.leave_type}</Secondary>
                          </TableCell>
                          <TableCell sx={{ maxWidth: 260 }}>
                            <Primary title={fullName}>{fullName}</Primary>
                            {subtitle ? <Secondary title={subtitle}>{subtitle}</Secondary> : null}
                          </TableCell>
                          <TableCell>
                            <Primary>{formatDate(leave.start_date)} → {formatDate(leave.end_date)}</Primary>
                            <Secondary>{leave.total_days} Day(s)</Secondary>
                          </TableCell>
                          <TableCell><StatusChip label="None" /></TableCell>
                          <TableCell>{dash}</TableCell>
                          <TableCell>{dash}</TableCell>
                          <TableCell><StatusChip label={statusLabel} color={tabs.find((item) => item.value === leave.status)?.color} /></TableCell>
                          <TableCell align="right">
                            <Stack direction="row" sx={{ gap: 0.5, alignItems: 'center', justifyContent: 'flex-end' }}>
                              <Button
                                size="small"
                                endIcon={expanded[leave.id] ? <ChevronUp size={15} aria-hidden="true" /> : <ChevronDown size={15} aria-hidden="true" />}
                                onClick={() => setExpanded((old) => ({ ...old, [leave.id]: !old[leave.id] }))}
                              >
                                {expanded[leave.id] ? 'View Less' : 'View More'}
                              </Button>
                              {tab === 'PENDING' && (
                                <>
                                  <Tooltip title="Reject">
                                    <IconButton aria-label="Reject leave" color="error" size="small" onClick={() => setDecision({ id: leave.id, action: 'reject' })}>
                                      <X size={19} />
                                    </IconButton>
                                  </Tooltip>
                                  <Tooltip title="Approve">
                                    <IconButton aria-label="Approve leave" color="success" size="small" onClick={() => setDecision({ id: leave.id, action: 'approve' })}>
                                      <Check size={19} />
                                    </IconButton>
                                  </Tooltip>
                                </>
                              )}
                            </Stack>
                          </TableCell>
                        </TableRow>

                        {expanded[leave.id] && (
                          <TableRow key={`${leave.id}-details`}>
                            <TableCell colSpan={8} sx={{ backgroundColor: 'action.hover', px: 1.5, py: 1.5 }}>
                              <Stack direction={{ xs: 'column', sm: 'row' }} sx={{ gap: { xs: 1.5, sm: 5 } }}>
                                <Box>
                                  <Typography variant="caption" color="text.secondary">Days</Typography>
                                  <Typography variant="body2" sx={{ fontWeight: 600 }}>{leave.total_days}</Typography>
                                </Box>
                                <Box sx={{ minWidth: 0 }}>
                                  <Typography variant="caption" color="text.secondary">Employee&apos;s Reason</Typography>
                                  <Typography variant="body2" sx={{ fontWeight: 600, wordBreak: 'break-word' }}>{leave.reason}</Typography>
                                </Box>
                                <Box>
                                  <Typography variant="caption" color="text.secondary">Applied on</Typography>
                                  <Typography variant="body2" sx={{ fontWeight: 600 }}>{new Date(leave.applied_at).toLocaleString()}</Typography>
                                </Box>
                              </Stack>
                            </TableCell>
                          </TableRow>
                        )}
                      </Fragment>
                    )
                  })}
                </TableBody>
              </Table>
            </TableContainer>
            <TablePagination
              component="div"
              count={result.count || 0}
              page={Math.max(0, page - 1)}
              onPageChange={(_event, next) => { if (!loading) setPage(next + 1) }}
              rowsPerPage={PAGE_SIZE}
              rowsPerPageOptions={[]}
              sx={{ borderTop: '1px solid', borderColor: 'divider', '& .MuiTablePagination-toolbar': { minHeight: '3.25rem', alignItems: 'center' }, '& .MuiTablePagination-selectLabel, & .MuiTablePagination-displayedRows': { m: 0 } }}
            />
          </>
        )}
      </Paper>

      <Dialog open={Boolean(decision)} onClose={() => !busy && setDecision(null)} maxWidth="sm" fullWidth>
        <DialogTitle>{decision?.action === 'approve' ? 'Accept Leave Request?' : 'Reject Leave Request?'}</DialogTitle>
        <DialogContent dividers><Typography color="text.secondary">{decision?.action === 'approve' ? 'By accepting this request, the employee will be granted leave for the specified duration.' : 'This leave request will be marked as rejected.'}</Typography></DialogContent>
        <DialogActions><Button disabled={busy} onClick={() => setDecision(null)}>No</Button><Button variant="contained" color={decision?.action === 'approve' ? 'primary' : 'error'} disabled={busy} onClick={confirmDecision}>{busy ? 'Saving…' : 'Yes'}</Button></DialogActions>
      </Dialog>
      <Snackbar open={Boolean(notice)} autoHideDuration={4500} onClose={() => setNotice('')} anchorOrigin={{ vertical: 'bottom', horizontal: 'right' }}>
        <Alert severity={isError ? 'error' : 'success'} variant="filled" onClose={() => setNotice('')}>{notice}</Alert>
      </Snackbar>
    </Box>
  )
}
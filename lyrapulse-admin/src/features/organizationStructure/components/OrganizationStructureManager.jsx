import { useEffect, useMemo, useState } from 'react'
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import {
  Alert, Box, Button, Card, Chip, Dialog, DialogActions, DialogContent, DialogTitle,
  MenuItem, Paper, Snackbar, Stack, Switch, Table,
  TableBody, TableCell, TableContainer, TableHead, TablePagination, TableRow, TextField,
  Typography,
} from '@mui/material'
import { alpha } from '@mui/material/styles'
import { ArrowLeft, Plus } from 'lucide-react'


import { PageHeader } from '../../../components/common/PageHeader'
import { EmptyState } from '../../../components/common/EmptyState'
import { ErrorState } from '../../../components/common/ErrorState'
import { LoadingState } from '../../../components/common/LoadingState'
import { SearchInput } from '../../../components/common/SearchInput'
import { StatusChip } from '../../../components/common/StatusChip'
import { authService } from '../../../services/authService'
import { BRANCH_CONTEXT_EVENT, SELECTED_BRANCH_KEY } from '../../../services/apiClient'
import { employeesApi } from '../../employees/api/employeesApi'
import { ColumnHeader, headCellSx } from '../../employees/components/ColumnHeader'
import { DEFAULT_ROWS_PER_PAGE, ROWS_PER_PAGE_OPTIONS, fullName, isFilterActive } from '../../employees/employeeColumns'

// Same row and pagination styling as the Employees table.
const bodyRowSx = { height: '4rem', '& td': { py: 1.25, px: 1.5, fontSize: '0.875rem', verticalAlign: 'middle', whiteSpace: 'nowrap' } }
const paginationSx = { borderTop: '1px solid', borderColor: 'divider', '& .MuiTablePagination-toolbar': { minHeight: '3.25rem', alignItems: 'center' }, '& .MuiTablePagination-selectLabel, & .MuiTablePagination-displayedRows': { m: 0 } }

// Same model as the Reset button on the Attendance Permission page.
const addButtonSx = (theme) => ({
  height: '2rem',
  px: 1.5,
  flexShrink: 0,
  borderRadius: '8px',
  textTransform: 'none',
  fontSize: theme.typography.caption.fontSize,
  fontWeight: 500,
  '& .MuiButton-startIcon': { mr: 0.75, ml: 0 },
  color: theme.palette.primary.light,
  bgcolor: theme.palette.background.paper,
  borderColor: alpha(theme.palette.primary.light, 0.32),
  boxShadow: 'none',
  '&:hover': { borderColor: theme.palette.primary.light, bgcolor: theme.palette.action.selected, boxShadow: 'none' },
})

// Same model as the toggles on the Attendance Permission page.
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

const statusText = (row) => (row.is_active ? 'Active' : 'Inactive')

function Secondary({ children }) {
  return <Typography variant="caption" color="text.secondary" sx={{ display: 'block', lineHeight: 1.3 }}>{children}</Typography>
}

function currentUserCan(permission) {
  const user = authService.getCurrentUser()
  return user?.role === 'SUPERADMIN' || Boolean(user?.permissions?.includes(permission))
}

function requestError(error) {
  const data = error?.response?.data
  const message = data?.detail ?? data?.message
  if (message) return String(message)
  const fieldErrors = Object.values(data ?? {}).flat().filter(Boolean).map(String).join(' ')
  return fieldErrors || error?.message || 'Request failed. Please try again.'
}

export function OrganizationStructureManager({ page, api }) {

  const queryClient = useQueryClient()
  const [search, setSearch] = useState('')
  const [filters, setFilters] = useState({})
  const [sort, setSort] = useState(null)
  const [branchContext, setBranchContext] = useState(() => window.localStorage.getItem(SELECTED_BRANCH_KEY) ?? '')
  const [pageNumber, setPageNumber] = useState(0)
  const [rowsPerPage, setRowsPerPage] = useState(DEFAULT_ROWS_PER_PAGE)
  const [dialogOpen, setDialogOpen] = useState(false)
  const [editing, setEditing] = useState(null)
  const [loadingDetailId, setLoadingDetailId] = useState(null)
  const [deleting, setDeleting] = useState(null)
  const [form, setForm] = useState({ name: '', parentId: '' })
  const [notice, setNotice] = useState(null)
  const [employeeDetailsRow, setEmployeeDetailsRow] = useState(null)
  const canAdd = currentUserCan('employees.add_employee')
  const canChange = currentUserCan('employees.change_employee')
  const params = useMemo(() => ({
    include_inactive: true,
    branch: branchContext || undefined,
  }), [branchContext])

  const rowsQuery = useQuery({
    queryKey: ['org-structure', page.key, params],
    queryFn: () => api.list(params),
  })
  const parentQuery = useQuery({
    queryKey: ['org-structure-parent-options', page.key, branchContext],
    queryFn: () => api.listParents({
      include_inactive: true,
      ...(branchContext ? { branch: branchContext } : {}),
    }),
  })
  const rows = rowsQuery.data ?? []
  const parents = parentQuery.data ?? []
  const employeeParams = employeeDetailsRow ? {
    [page.employeeFilterParam]: employeeDetailsRow.id,
    branch: employeeDetailsRow.branch,
  } : undefined
  const employeeQuery = useQuery({
    queryKey: ['org-structure-employees', page.key, employeeDetailsRow?.id, employeeDetailsRow?.branch],
    queryFn: () => employeesApi.list(employeeParams),
    enabled: Boolean(employeeDetailsRow),
  })
  const invalidateStructureQueries = async () => Promise.all([
    queryClient.invalidateQueries({ queryKey: ['org-structure'] }),
    queryClient.invalidateQueries({ queryKey: ['org-structure-parent-options'] }),
  ])

  useEffect(() => {
    const syncBranch = (event) => {
      const branchId = event.detail?.branchId ?? ''
      setBranchContext(branchId)
      setFilters({})
      setPageNumber(0)
    }
    window.addEventListener(BRANCH_CONTEXT_EVENT, syncBranch)
    return () => window.removeEventListener(BRANCH_CONTEXT_EVENT, syncBranch)
  }, [page.key])

  const columns = [
    { id: 'name', label: `${page.singular} Name`, sort: true, filter: 'text', value: (row) => row.name },
    { id: 'parent', label: page.secondColumn, sort: true, filter: 'select', value: (row) => row[page.secondValue] },
    { id: 'count', label: 'Employee Count', sort: true, value: (row) => row.employee_count },
    { id: 'status', label: 'Status', sort: true, filter: 'select', value: statusText },
  ]
  const textOf = (column, row) => String(column.value(row) ?? '')
  const optionsFor = (column) => [...new Set(rows.map((row) => textOf(column, row)).filter(Boolean))]
    .sort((a, b) => a.localeCompare(b))
    .map((value) => ({ value, label: value }))
  const activeFilters = columns.filter((column) => column.filter && isFilterActive(column, filters[column.id]))
  const needle = search.trim().toLowerCase()
  const hasNarrowing = Boolean(needle) || activeFilters.length > 0
  const filteredRows = rows.filter((row) => (
    `${row.name ?? ''} ${row[page.secondValue] ?? ''}`.toLowerCase().includes(needle)
    && activeFilters.every((column) => (column.filter === 'select'
      ? filters[column.id].includes(textOf(column, row))
      : textOf(column, row).toLowerCase().includes(filters[column.id].trim().toLowerCase())))
  ))
  const sortColumn = columns.find((column) => column.id === sort?.id)
  if (sortColumn) {
    filteredRows.sort((a, b) => textOf(sortColumn, a).localeCompare(textOf(sortColumn, b), undefined, { numeric: true }) * (sort.dir === 'asc' ? 1 : -1))
  }
  const safePage = Math.min(pageNumber, Math.max(0, Math.ceil(filteredRows.length / rowsPerPage) - 1))
  const pageRows = filteredRows.slice(safePage * rowsPerPage, (safePage + 1) * rowsPerPage)
  const activeCount = rows.filter((row) => row.is_active).length

  const changeFilter = (id, value) => {
    setFilters((current) => {
      const next = { ...current }
      if (value === undefined) delete next[id]
      else next[id] = value
      return next
    })
    setPageNumber(0)
  }
  const changeSort = (id) => {
    setSort((current) => (current?.id !== id ? { id, dir: 'asc' } : current.dir === 'asc' ? { id, dir: 'desc' } : null))
    setPageNumber(0)
  }
  const clearAll = () => { setSearch(''); setFilters({}); setPageNumber(0) }

  const saveMutation = useMutation({
    mutationFn: async () => {
      const payload = { name: form.name.trim(), [page.parentField]: Number(form.parentId) }
      if (editing) return api.update(editing.id, payload)
      return api.create(payload)
    },
    onSuccess: async () => {
      setDialogOpen(false)
      setNotice({ severity: 'success', message: page.singular + (editing ? ' updated.' : ' created.') })
      await invalidateStructureQueries()
    },
    onError: (error) => setNotice({ severity: 'error', message: requestError(error) }),
  })
  const statusMutation = useMutation({
    mutationFn: ({ row, is_active }) => api.update(row.id, { is_active }),
    onSuccess: async () => {
      setNotice({ severity: 'success', message: page.singular + ' status updated.' })
      await invalidateStructureQueries()
    },
    onError: (error) => setNotice({ severity: 'error', message: requestError(error) }),
  })
  const deleteMutation = useMutation({
    mutationFn: (row) => api.remove(row.id),
    onSuccess: async () => {
      setDeleting(null)
      setNotice({ severity: 'success', message: page.singular + ' deleted.' })
      await invalidateStructureQueries()
    },
    onError: (error) => setNotice({ severity: 'error', message: requestError(error) }),
  })

  const openCreate = () => {
    saveMutation.reset()
    setEditing(null)
    setForm({ name: '', parentId: parents.find((item) => item.is_active)?.id?.toString() ?? '' })
    setDialogOpen(true)
  }
  const openEdit = async (row) => {
    saveMutation.reset()
    setLoadingDetailId(row.id)
    try {
      const record = { ...row, ...await api.get(row.id) }
      setEditing(record)
      setForm({ name: record.name, parentId: String(record[page.parentValue] ?? '') })
      setDialogOpen(true)
    } catch (error) {
      setNotice({ severity: 'error', message: requestError(error) })
    } finally {
      setLoadingDetailId(null)
    }
  }
  const openEmployeeList = (row) => setEmployeeDetailsRow(row)

  return (
    <Box>
      <PageHeader title={page.title} />

      <Card sx={{ mb: 2 }}>
        <Box sx={{ p: { xs: 1.5, sm: 2 } }}>
          <Stack direction={{ xs: 'column', md: 'row' }} sx={{ gap: 1.5, alignItems: { md: 'center' }, justifyContent: 'space-between' }}>
            <Typography variant="h6" component="h2" sx={{ color: 'text.primary', whiteSpace: 'nowrap' }}>
              <Box component="span" sx={{ color: 'secondary.main', fontVariantNumeric: 'tabular-nums' }}>{rowsQuery.isLoading ? '…' : activeCount}</Box>
              {' '}Active {page.title}
              {hasNarrowing && !rowsQuery.isLoading ? (
                <Typography component="span" variant="body2" color="text.secondary" sx={{ ml: 1, fontWeight: 400 }}>· {filteredRows.length} matching</Typography>
              ) : null}
            </Typography>
            <Stack direction={{ xs: 'column', sm: 'row' }} sx={{ gap: 1, alignItems: { sm: 'center' }, minWidth: 0, maxWidth: '100%' }}>
              <Box sx={{ width: { xs: '100%', sm: 320 }, maxWidth: '100%' }}>
                <SearchInput value={search} onChange={(value) => { setSearch(value); setPageNumber(0) }}
                  label={'Search ' + page.title.toLowerCase()} placeholder={'Search ' + page.title.toLowerCase() + '...'} />
              </Box>
              {canAdd ? (
                <Button variant="outlined" startIcon={<Plus size={15} aria-hidden="true" />} onClick={openCreate} sx={addButtonSx}
                  disabled={parentQuery.isLoading || !parents.some((parent) => parent.is_active)}>
                  Add {page.singular}
                </Button>
              ) : null}
            </Stack>
          </Stack>
          {activeFilters.length > 0 ? (
            <Stack direction="row" sx={{ gap: 1, mt: 1.5, flexWrap: 'wrap', alignItems: 'center' }} aria-label="Active filters">
              {activeFilters.map((column) => (
                <Chip key={column.id} size="small" color="info" variant="outlined"
                  label={`${column.label}: ${[].concat(filters[column.id]).join(', ')}`}
                  onDelete={() => changeFilter(column.id, undefined)} />
              ))}
              <Button size="small" onClick={() => { setFilters({}); setPageNumber(0) }}>Clear filters</Button>
            </Stack>
          ) : null}
        </Box>
      </Card>

      {rowsQuery.isError ? <ErrorState message={requestError(rowsQuery.error)}
        onRetry={() => rowsQuery.refetch()} retrying={rowsQuery.isFetching} /> : null}
      {parentQuery.isError ? (
        <Alert severity="warning" sx={{ mb: 2 }}>
          Could not load {page.parentLabel.toLowerCase()} options.
          <Button size="small" onClick={() => parentQuery.refetch()}>Retry</Button>
        </Alert>
      ) : null}
      {employeeDetailsRow ? (
        <Paper variant="outlined" sx={{ overflow: 'hidden', mb: 2 }}>
          <Stack direction="row" spacing={1.5} alignItems="center" justifyContent="space-between" sx={{ p: 2 }}>
            <Box>
              <Typography variant="h6">Employees in {employeeDetailsRow.name}</Typography>
              <Typography variant="body2" color="text.secondary">
                {employeeQuery.isSuccess ? employeeQuery.data.length + ' employees' : 'Loading matching employees…'}
              </Typography>
            </Box>
            <Button variant="outlined" startIcon={<ArrowLeft size={16} />} onClick={() => setEmployeeDetailsRow(null)}>
              Back to {page.title}
            </Button>
          </Stack>
          {employeeQuery.isLoading ? <LoadingState label="Loading employees…" />
            : employeeQuery.isError ? <ErrorState message={requestError(employeeQuery.error)}
              onRetry={() => employeeQuery.refetch()} retrying={employeeQuery.isFetching} />
              : employeeQuery.data.length === 0 ? (
                <EmptyState title="No employees found" description={'There are no employees assigned to this ' + page.singular.toLowerCase() + '.'} />
              ) : (
                <TableContainer sx={{ overflowX: 'auto' }}>
                  <Table size="small" aria-label={'Employees in ' + employeeDetailsRow.name} >
                    <TableHead><TableRow>
                      <TableCell sx={headCellSx}>Employee ID</TableCell>
                      <TableCell sx={headCellSx}>Employee Name</TableCell>
                      <TableCell sx={headCellSx}>Employee Tag</TableCell>
                    </TableRow></TableHead>
                    <TableBody>{employeeQuery.data.map((employee) => (
                      <TableRow key={employee.id} hover sx={bodyRowSx}>
                        <TableCell>{employee.employee_code || '—'}</TableCell>
                        <TableCell>{fullName(employee) || '—'}</TableCell>
                        <TableCell><StatusChip label={employee.is_active ? 'Active' : 'Inactive'} /></TableCell>
                      </TableRow>
                    ))}</TableBody>
                  </Table>
                </TableContainer>
              )}
        </Paper>
      ) : null}
      <Paper variant="outlined" sx={{ overflow: 'hidden', minWidth: 0, maxWidth: '100%' }}>
        {rowsQuery.isLoading ? <LoadingState label={'Loading ' + page.title.toLowerCase() + '…'} />
          : rowsQuery.isError ? <Box sx={{ minHeight: '6rem' }} />
            : filteredRows.length === 0 ? (
              <EmptyState title={hasNarrowing ? 'No matching ' + page.title.toLowerCase() : 'No ' + page.title.toLowerCase() + ' yet'}
                description={hasNarrowing ? 'Try a different search or clear the filters.' : 'Add a ' + page.singular.toLowerCase() + ' to get started.'}
                actionLabel={hasNarrowing ? 'Clear search and filters' : undefined}
                onAction={hasNarrowing ? clearAll : undefined} />
            ) : (
              <>
                <TableContainer sx={{ border: 0, borderRadius: 0, maxHeight: 'min(690px, max(calc(100vh - 300px), 448px))', '& .MuiTableHead-root .MuiTableCell-head': { position: 'sticky', top: 0, zIndex: 2 } }}>
                  <Table size="small" aria-label={page.title} sx={{ minWidth: 640 }}>
                    <TableHead>
                      <TableRow>
                        {columns.map((column) => (
                          <ColumnHeader key={column.id} column={column} sort={sort} onSort={changeSort}
                            filterValue={filters[column.id]} onFilterChange={changeFilter}
                            options={column.filter === 'select' ? optionsFor(column) : undefined} />
                        ))}
                        <TableCell align="right" sx={headCellSx}>Actions</TableCell>
                      </TableRow>
                    </TableHead>
                    <TableBody>
                      {pageRows.map((row) => (
                        <TableRow key={row.id} hover sx={bodyRowSx}>
                          <TableCell><Typography variant="body2" sx={{ fontWeight: 600, color: 'text.primary', lineHeight: 1.35 }}>{row.name}</Typography></TableCell>
                          <TableCell>
                            {row[page.secondValue] || '—'}
                            {page.showBranchUnderParent && row.branch_name ? <Secondary>{row.branch_name}</Secondary> : null}
                          </TableCell>
                          <TableCell>{row.employee_count}</TableCell>
                          <TableCell><StatusChip label={statusText(row)} /></TableCell>
                          <TableCell align="right">
                            <Button size="small" onClick={() => openEmployeeList(row)} aria-label={'View employees in ' + row.name}>View</Button>
                            {canChange ? (
                              <>
                                <Button size="small" aria-label={'Edit ' + row.name} onClick={() => openEdit(row)} disabled={loadingDetailId === row.id}>Edit</Button>
                                <Box component="span" sx={{ display: 'inline-flex', verticalAlign: 'middle', mx: 1 }}>
                                  <Switch size="small" sx={switchSx} checked={row.is_active}
                                  onChange={(_, value) => statusMutation.mutate({ row, is_active: value })}
                                  disabled={statusMutation.isPending}
                                  slotProps={{ input: { 'aria-label': (row.is_active ? 'Deactivate ' : 'Activate ') + row.name } }} />
                                </Box>
                                <Button size="small" color="error" aria-label={'Delete ' + row.name}
                                  onClick={() => { deleteMutation.reset(); setDeleting(row) }}>Delete</Button>
                              </>
                            ) : null}
                          </TableCell>
                        </TableRow>
                      ))}
                    </TableBody>
                  </Table>
                </TableContainer>
                <TablePagination component="div" count={filteredRows.length} page={safePage}
                  onPageChange={(_, next) => setPageNumber(next)} rowsPerPage={rowsPerPage}
                  onRowsPerPageChange={(event) => { setRowsPerPage(Number(event.target.value)); setPageNumber(0) }}
                  rowsPerPageOptions={ROWS_PER_PAGE_OPTIONS} labelRowsPerPage="Rows" sx={paginationSx}
                  slotProps={{ select: { inputProps: { 'aria-label': 'Rows per page' } } }} />
              </>
            )}
      </Paper>

      <Dialog open={dialogOpen} onClose={() => !saveMutation.isPending && setDialogOpen(false)} fullWidth maxWidth="sm">
        <DialogTitle>{editing ? 'Edit ' + page.singular : 'Add ' + page.singular}</DialogTitle>
        <DialogContent sx={{ display: 'grid', gap: 2, pt: '12px !important' }}>
          <TextField autoFocus required label={page.singular + ' Name'} value={form.name}
            onChange={(event) => setForm((current) => ({ ...current, name: event.target.value }))} inputProps={{ maxLength: 150 }} />
          <TextField select required label={page.parentLabel} value={form.parentId}
            onChange={(event) => setForm((current) => ({ ...current, parentId: event.target.value }))}
            disabled={Boolean(editing && (editing.employee_count > 0 || (page.lockParentWhenRelatedRecords && editing.designation_count > 0)))}>
            {parents.filter((parent) => parent.is_active || String(parent.id) === form.parentId)
              .map((parent) => <MenuItem key={parent.id} value={String(parent.id)}>{parent.name}</MenuItem>)}
          </TextField>
          {editing && (editing.employee_count > 0 || (page.lockParentWhenRelatedRecords && editing.designation_count > 0)) ? (
            <Typography variant="caption" color="text.secondary">
              The {page.parentLabel.toLowerCase()} cannot be changed while employees or designations use this record.
            </Typography>
          ) : null}
          {saveMutation.isError ? <Alert severity="error">{requestError(saveMutation.error)}</Alert> : null}
        </DialogContent>
        <DialogActions>
          <Button onClick={() => setDialogOpen(false)} disabled={saveMutation.isPending}>Cancel</Button>
          <Button variant="contained" onClick={() => saveMutation.mutate()}
            disabled={saveMutation.isPending || !form.name.trim() || !form.parentId}>
            {editing ? 'Save changes' : 'Add ' + page.singular}
          </Button>
        </DialogActions>
      </Dialog>
      <Dialog open={Boolean(deleting)} onClose={() => !deleteMutation.isPending && setDeleting(null)}>
        <DialogTitle>Delete {page.singular.toLowerCase()}?</DialogTitle>
        <DialogContent>
          <Typography>{deleting?.name} will be deleted if no employees or related records use it.</Typography>
          {deleteMutation.isError ? <Alert severity="error" sx={{ mt: 2 }}>{requestError(deleteMutation.error)}</Alert> : null}
        </DialogContent>
        <DialogActions>
          <Button onClick={() => setDeleting(null)} disabled={deleteMutation.isPending}>Cancel</Button>
          <Button color="error" variant="contained" onClick={() => deleteMutation.mutate(deleting)}
            disabled={deleteMutation.isPending}>Delete</Button>
        </DialogActions>
      </Dialog>
      <Snackbar open={Boolean(notice)} autoHideDuration={4000} onClose={() => setNotice(null)}
        anchorOrigin={{ vertical: 'bottom', horizontal: 'right' }}>
        {notice ? <Alert severity={notice.severity} variant="filled" onClose={() => setNotice(null)}>{notice.message}</Alert> : undefined}
      </Snackbar>
    </Box>
  )
}


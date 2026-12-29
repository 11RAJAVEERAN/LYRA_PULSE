import { useMemo, useState } from 'react'
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import {
  Alert, Box, Button, Checkbox, Chip, CircularProgress, Divider, FormControl, InputAdornment,
  Menu, MenuItem, Paper, Select, Snackbar, Stack, Switch, Table, TableBody, TableCell,
  TableContainer, TableHead, TableRow, TextField, Tooltip, Typography, useTheme,
} from '@mui/material'
import { alpha } from '@mui/material/styles'
import {
  Building2, Fingerprint, MoreVertical, RefreshCw, Search,
  Settings, ShieldCheck, Smartphone, UserRound,
} from 'lucide-react'
import { EmptyState } from '../../../components/common/EmptyState'
import { LoadingState } from '../../../components/common/LoadingState'
import { ErrorState } from '../../../components/common/ErrorState'
import { attendancePermissionsApi } from '../api/attendancePermissionsApi'
import { authService } from '../../../services/authService'
import apiClient from '../../../services/apiClient'
import { headCellSx } from '../../employees/components/ColumnHeader'

const PAGE_SIZES = [10, 25, 50, 100]

/* Fields kept exactly as before (API keys unchanged) */
const fields = [
  ['mobile_gps_attendance_enabled', 'Mobile Attendance'],
  ['location_attendance_enabled', 'Location Verification'],
  ['photo_attendance_enabled', 'Photo Attendance'],
  ['biometric_attendance_enabled', 'Fingerprint Attendance'],
  ['auto_punch_out_enabled', 'Auto punch out'],
]

const controlSx = (C) => ({
  '& .MuiOutlinedInput-root': {
    height: '2.125rem',
    borderRadius: '8px',
    bgcolor: C.card,
    color: C.text,
    fontSize: C.caption,
    transition: 'box-shadow 150ms ease',
    '& fieldset': { borderColor: C.border },
    '&:hover fieldset': { borderColor: C.borderStrong },
    '&.Mui-focused fieldset': { borderColor: C.primary, borderWidth: 1.5 },
    '&.Mui-focused': { boxShadow: C.focusShadow },
  },
  '& .MuiOutlinedInput-input': { py: 0, fontSize: C.caption },
  '& .MuiSelect-select.MuiSelect-select': {
    py: 0,
    minHeight: 'unset',
    display: 'flex',
    alignItems: 'center',
  },
  '& .MuiSelect-icon': { color: C.muted, fontSize: '1.125rem' },
  '& .MuiInputAdornment-root': { mr: 0.75 },
})



const switchSx = (C) => ({
  width: 34,
  height: '1.25rem',
  p: 0,
  display: 'flex',
  '& .MuiSwitch-switchBase': {
    p: '3px',
    transitionDuration: '150ms',
    '&.Mui-checked': {
      transform: 'translateX(14px)',
      color: C.card,
      '& + .MuiSwitch-track': { backgroundColor: C.primary, opacity: 1, border: 0 },
    },
    '&.Mui-disabled': { opacity: 0.55 },
  },
  '& .MuiSwitch-thumb': {
    width: 14,
    height: 14,
    boxSizing: 'border-box',
    backgroundColor: C.card,
    boxShadow: C.controlShadow,
  },
  '& .MuiSwitch-track': {
    borderRadius: 10,
    backgroundColor: C.off,
    opacity: 1,
    transition: 'background-color 150ms ease',
  },
  '&:hover .MuiSwitch-track': { filter: 'brightness(0.97)' },
})



/* Table header/body cell styling now comes from the Employee table:
   header = shared headCellSx (imported above), body = row-level `& td` rule in the TableRow below. */

/* Sticky (frozen) columns so Employee and Department stay visible while scrolling horizontally */
const stickyHead = (C, left, extra = {}) => ({ position: 'sticky', left, zIndex: 3, bgcolor: headCellSx.bgcolor ?? C.card, ...extra })
const stickyBody = (C, left, extra = {}) => ({ position: 'sticky', left, zIndex: 2, bgcolor: C.card, ...extra })
const stickyEdge = (C) => ({ borderRight: `1px solid ${C.border}`, boxShadow: 'none' })

const checkboxSx = (C) => ({
  p: '6px',
  color: C.disabled,
  '& .MuiSvgIcon-root': { fontSize: '1.125rem' },
  '&.Mui-checked, &.MuiCheckbox-indeterminate': { color: C.primary },
})



function errorText(error) {
  const data = error?.response?.data
  if (data?.detail) return data.detail

  if (data?.errors) {
    return Object.entries(data.errors)
      .map(([field, messages]) => `${field}: ${Array.isArray(messages) ? messages.join(' ') : messages}`)
      .join(' ')
  }

  if (error?.response?.status === 401) return 'Your session has expired. Sign in again to continue.'
  if (error?.response?.status === 403) return 'You are not authorized to manage these attendance permissions.'
  if (error?.response?.status === 404) return 'The employee is no longer available in your authorized branch scope.'

  return data?.message ?? error?.message ?? 'The request could not be completed.'
}

/* Compact numbered pagination: up to 5 page buttons around the current page */
function pageWindow(page, totalPages) {
  const size = Math.min(5, totalPages)
  const start = Math.max(0, Math.min(page - 2, totalPages - size))
  return Array.from({ length: size }, (_, index) => start + index)
}

const pageButtonSx = (C, active) => ({
  minWidth: 34,
  height: '2.125rem',
  p: 0,
  px: 1,
  borderRadius: '6px',
  fontSize: C.caption,
  fontWeight: 600,
  boxShadow: 'none',
  textTransform: 'none',
  bgcolor: active ? C.primary : C.card,
  color: active ? C.card : C.navy,
  border: `1px solid ${active ? C.primary : C.border}`,
  '&:hover': { bgcolor: active ? C.primaryDark : C.hover, boxShadow: 'none' },
  '&.Mui-disabled': { opacity: 0.5, borderColor: C.border },
})

const pageNavButtonSx = (C) => ({
  minWidth: 76,
  height: '2.125rem',
  px: 1.25,
  borderRadius: '6px',
  fontSize: C.caption,
  color: C.navy,
  borderColor: C.border,
  bgcolor: C.card,
  textTransform: 'none',
  boxShadow: 'none',
  '&:hover': { borderColor: C.primary, bgcolor: C.active, boxShadow: 'none' },
  '&.Mui-disabled': { color: C.disabled, borderColor: C.border, opacity: 0.5 },
})



export function AttendancePermissionsPage() {
  const theme = useTheme()
  const C = {
    primary: theme.palette.primary.light,
    primaryDark: theme.palette.info.dark,
    primaryBorder: alpha(theme.palette.primary.light, 0.32),
    navy: theme.palette.text.primary,
    text: theme.palette.text.primary,
    muted: theme.palette.text.secondary,
    page: theme.palette.background.default,
    card: theme.palette.background.paper,
    border: theme.palette.divider,
    borderStrong: theme.palette.action.disabled,
    active: theme.palette.action.selected,
    off: theme.palette.action.disabled,
    disabled: theme.palette.action.disabled,
    headBg: theme.palette.action.hover,
    hover: theme.palette.action.hover,
    selectedRow: alpha(theme.palette.primary.light, 0.06),
    selectedRowHover: alpha(theme.palette.primary.light, 0.10),
    focusShadow: '0 0 0 3px ' + alpha(theme.palette.primary.light, 0.10),
    controlShadow: theme.shadows[1],
    cardShadow: theme.shadows[1],
    caption: theme.typography.caption.fontSize,
    body1: theme.typography.body1.fontSize,
    body2: theme.typography.body2.fontSize,
    overline: theme.typography.overline.fontSize,
    h5: theme.typography.h5.fontSize,
    h4: theme.typography.h4.fontSize,
  }
  const queryClient = useQueryClient()
  const user = authService.getCurrentUser()

  const [search, setSearch] = useState('')
  const [method, setMethod] = useState('all')
  const [branch, setBranch] = useState('all')
  const [page, setPage] = useState(0)
  const [pageSize, setPageSize] = useState(10)
  const [selected, setSelected] = useState([])
  const [notice, setNotice] = useState(null)
  const [rowMenu, setRowMenu] = useState(null) // { anchor, rowId }
  const [bulkMenu, setBulkMenu] = useState(null) // { anchor, enable }

  const params = useMemo(() => ({
    search: search.trim() || undefined,
    method,
    branch: branch === 'all' ? undefined : branch,
    page: page + 1,
    page_size: pageSize,
  }), [search, method, branch, page, pageSize])

  const query = useQuery({
    queryKey: ['attendance-permissions', user?.id, params],
    queryFn: () => attendancePermissionsApi.list(params),
  })

  const branchQuery = useQuery({
    queryKey: ['attendance-permission-branches', user?.id],
    queryFn: attendancePermissionsApi.branches,
  })

  const directory = useQuery({
    queryKey: ['attendance-permission-employee-directory', user?.id],
    queryFn: async () => {
      const [employeeResponse, departmentResponse, designationResponse] = await Promise.all([
        apiClient.get('/employees/'), apiClient.get('/departments/'), apiClient.get('/designations/'),
      ])
      const list = (response) => {
        const data = response.data?.data ?? response.data
        return Array.isArray(data) ? data : []
      }
      const departments = new Map(list(departmentResponse).map((item) => [String(item.id), item.name]))
      const designations = new Map(list(designationResponse).map((item) => [String(item.id), item.name]))
      return new Map(list(employeeResponse).map((item) => [String(item.id), {
        department: departments.get(String(item.department)) ?? '',
        designation: designations.get(String(item.designation)) ?? '',
      }]))
    },
  })

  const refresh = () =>
    queryClient.invalidateQueries({
      queryKey: ['attendance-permissions', user?.id],
    })

  const save = useMutation({
    mutationFn: ({ employeeId, permissions }) =>
      attendancePermissionsApi.update(employeeId, permissions),

    onSuccess: async () => {
      await refresh()
      setNotice({ severity: 'success', message: 'Attendance permission saved.' })
    },

    onError: (error) =>
      setNotice({ severity: 'error', message: errorText(error) }),
  })

  const bulk = useMutation({
    mutationFn: ({ ids, permissions }) =>
      attendancePermissionsApi.bulkUpdate(ids, permissions),

    onSuccess: async () => {
      const updatedCount = selected.length
      setSelected([])
      await refresh()
      setNotice({
        severity: 'success',
        message: `Permissions updated for ${updatedCount} employees.`,
      })
    },

    onError: (error) =>
      setNotice({ severity: 'error', message: errorText(error) }),
  })

  const rows = query.data?.results ?? []
  const totalCount = query.data?.count ?? 0
  const totalPages = Math.max(1, Math.ceil(totalCount / pageSize))
  const rangeStart = totalCount === 0 ? 0 : page * pageSize + 1
  const rangeEnd = Math.min(totalCount, page * pageSize + rows.length)

  const allOnPage = rows.length > 0 && rows.every((row) => selected.includes(row.id))
  const someOnPage = rows.some((row) => selected.includes(row.id))
  const busy = save.isPending || bulk.isPending

  const menuRow = rowMenu ? rows.find((row) => row.id === rowMenu.rowId) : null

  const toggleSelected = (id) =>
    setSelected((current) =>
      current.includes(id)
        ? current.filter((value) => value !== id)
        : [...current, id]
    )

  const updateOne = (row, field, value) =>
    save.mutate({ employeeId: row.id, permissions: { [field]: value } })

  const runBulk = (field, value) => {
    setBulkMenu(null)
    bulk.mutate({ ids: selected, permissions: { [field]: value } })
  }

  const clearFilters = () => {
    setSearch('')
    setMethod('all')
    setBranch('all')
    setPage(0)
  }

  const changePage = (next) => {
    setPage(next)
    setSelected([])
  }

  return (
    <Box sx={{ width: '100%', minWidth: 0, maxWidth: '100%', fontFamily: theme.typography.fontFamily }}>
      {/* ---------- Simple page header ---------- */}
      <Stack direction="row" spacing={1.75} alignItems="center" sx={{ mb: 2.5 }}>
        <Box
          aria-hidden="true"
          sx={{
            width: '2.75rem',
            height: '2.75rem',
            flex: '0 0 44px',
            display: 'grid',
            placeItems: 'center',
            borderRadius: '12px',
            border: `1px solid ${C.border}`,
            bgcolor: C.card,
            color: C.primary,
          }}
        >
          <UserRound size={22} strokeWidth={1.75} />
        </Box>

        <Box sx={{ minWidth: 0 }}>
          <Typography
            component="h1"
            sx={{
              color: C.navy,
              fontSize: { xs: C.h5, sm: C.h4 },
              fontWeight: 700,
              lineHeight: 1.25,
              letterSpacing: '-0.01em',
            }}
          >
            Attendance Permission
          </Typography>
          {/* <Typography sx={{ color: C.muted, fontSize: C.body1, mt: 0.25 }}>
            Manage employee attendance access and verification settings.
          </Typography> */}
        </Box>
      </Stack>

      {branchQuery.isError ? (
        <Alert severity="error" sx={{ mb: 2 }}>
          {errorText(branchQuery.error)}
        </Alert>
      ) : null}

      {/* ---------- Search & filters (single row on desktop) ---------- */}
      <Paper
        elevation={0}
        sx={{
          p: { xs: 1.25, sm: 1.5 },
          mb: 2,
          borderRadius: '12px',
          border: `1px solid ${C.border}`,
          bgcolor: C.card,
          boxShadow: C.cardShadow,
        }}
      >
        <Stack
          direction={{ xs: 'column', md: 'row' }}
          spacing={1.5}
          alignItems={{ xs: 'stretch', md: 'center' }}
        >
          <TextField
            size="small"
            value={search}
            onChange={(event) => {
              setSearch(event.target.value)
              setPage(0)
            }}
            placeholder="Search employees by name or ID..."
            inputProps={{ 'aria-label': 'Search employees by name or ID' }}
            InputProps={{
              startAdornment: (
                <InputAdornment position="start" sx={{ color: C.navy }}>
                  <Search size={16} aria-hidden="true" />
                </InputAdornment>
              ),
            }}
            sx={{ ...controlSx(C), flex: '1 1 auto', minWidth: 0 }}
          />

          <FormControl size="small" sx={{ ...controlSx(C), flex: { md: '0 0 190px' } }}>
            <Select
              value={method}
              onChange={(event) => {
                setMethod(event.target.value)
                setPage(0)
              }}
              inputProps={{ 'aria-label': 'Attendance method' }}
              startAdornment={
                <InputAdornment position="start" sx={{ color: C.navy }}>
                  <Settings size={16} aria-hidden="true" />
                </InputAdornment>
              }
            >
              <MenuItem value="all">All Methods</MenuItem>
              <MenuItem value="mobile">Mobile</MenuItem>
              <MenuItem value="biometric">Fingerprint</MenuItem>
              <MenuItem value="none">Not enabled</MenuItem>
            </Select>
          </FormControl>

          <Divider
            orientation="vertical"
            flexItem
            sx={{ display: { xs: 'none', md: 'block' }, borderColor: C.border }}
          />

          <FormControl size="small" sx={{ ...controlSx(C), flex: { md: '0 0 190px' } }}>
            <Select
              value={branch}
              onChange={(event) => {
                setBranch(event.target.value)
                setPage(0)
              }}
              inputProps={{ 'aria-label': 'Branch' }}
              startAdornment={
                <InputAdornment position="start" sx={{ color: C.navy }}>
                  <Building2 size={16} aria-hidden="true" />
                </InputAdornment>
              }
            >
              <MenuItem value="all">All Branches</MenuItem>
              {(branchQuery.data ?? []).map((item) => (
                <MenuItem key={item.id} value={String(item.id)}>
                  {item.name}
                </MenuItem>
              ))}
            </Select>
          </FormControl>

          <Button
            variant="outlined"
            startIcon={<RefreshCw size={15} aria-hidden="true" />}
            onClick={clearFilters}
            sx={{
              height: '2rem',
              px: 1.5,
              flexShrink: 0,
              borderRadius: '8px',
              textTransform: 'none',
              fontSize: C.caption,
              fontWeight: 500,
              '& .MuiButton-startIcon': { mr: 0.75, ml: 0 },
              color: C.primary,
              bgcolor: C.card,
              borderColor: C.primaryBorder,
              boxShadow: 'none',
              '&:hover': { borderColor: C.primary, bgcolor: C.active, boxShadow: 'none' },
            }}
          >
            Reset
          </Button>
        </Stack>

        {/* Bulk actions – same capabilities as before, shown only when rows are selected */}
        {selected.length > 0 || busy ? (
          <Stack
            direction="row"
            spacing={1}
            mt={1.5}
            alignItems="center"
            flexWrap="wrap"
            useFlexGap
          >
            {selected.length > 0 ? (
              <>
                <Chip
                  icon={<ShieldCheck size={14} />}
                  label={`${selected.length} selected`}
                  sx={{
                    height: '1.75rem',
                    fontSize: C.caption,
                    fontWeight: 600,
                    color: C.primary,
                    bgcolor: C.active,
                    '& .MuiChip-icon': { color: C.primary },
                  }}
                />
                <Button
                  variant="contained"
                  disabled={bulk.isPending}
                  onClick={(event) => setBulkMenu({ anchor: event.currentTarget, enable: true })}
                  sx={{
                    height: '1.875rem', px: 1.5, fontSize: C.caption, borderRadius: '8px', textTransform: 'none', fontWeight: 500,
                    bgcolor: C.primary, boxShadow: 'none', '&:hover': { bgcolor: C.primaryDark, boxShadow: 'none' },
                  }}
                >
                  Enable…
                </Button>
                <Button
                  variant="outlined"
                  disabled={bulk.isPending}
                  onClick={(event) => setBulkMenu({ anchor: event.currentTarget, enable: false })}
                  sx={{
                    height: '1.875rem', px: 1.5, fontSize: C.caption, borderRadius: '8px', textTransform: 'none', fontWeight: 500,
                    color: C.primary, borderColor: C.primaryBorder, '&:hover': { borderColor: C.primary, bgcolor: C.active },
                  }}
                >
                  Disable…
                </Button>
              </>
            ) : null}

            {busy ? (
              <Chip
                icon={<CircularProgress size={14} />}
                label="Saving permissions"
                variant="outlined"
                sx={{ height: '1.75rem', fontSize: C.caption, borderColor: C.border }}
              />
            ) : null}
          </Stack>
        ) : null}
      </Paper>

      <Menu
        anchorEl={bulkMenu?.anchor}
        open={Boolean(bulkMenu)}
        onClose={() => setBulkMenu(null)}
      >
        {fields.map(([field, label]) => (
          <MenuItem key={field} onClick={() => runBulk(field, bulkMenu?.enable ?? true)}>
            {bulkMenu?.enable ? 'Enable' : 'Disable'} {label}
          </MenuItem>
        ))}
      </Menu>

      {/* ---------- Table ---------- */}
      {query.isLoading ? (
        <LoadingState />
      ) : query.isError ? (
        <ErrorState message={errorText(query.error)} onRetry={() => query.refetch()} />
      ) : rows.length === 0 ? (
        <EmptyState
          title="No employees found"
          description="Try another search or branch filter."
        />
      ) : (
        /* Same wrapper as the Employee page table */
        <Paper variant="outlined" sx={{ overflow: 'hidden', minWidth: 0, maxWidth: '100%' }}>
          <TableContainer sx={{ border: 0, borderRadius: 0, maxHeight: 'max(calc(100vh - 300px), 448px)', '& .MuiTableHead-root .MuiTableCell-head': { position: 'sticky', top: 0, zIndex: 3 }, '& .MuiTableHead-root .MuiTableCell-head:nth-of-type(-n+3)': { zIndex: 4 } }}>
            <Table
              aria-label="Employee attendance permissions"
              size="small"
              sx={{ minWidth: 1910, borderCollapse: 'separate' }}
            >
              <TableHead>
                <TableRow>
                  <TableCell
                    padding="checkbox"
                    sx={{ ...headCellSx, ...stickyHead(C, 0), width: 44, minWidth: 44, pl: 1 }}
                  >
                    <Checkbox
                      checked={allOnPage}
                      indeterminate={!allOnPage && someOnPage}
                      sx={checkboxSx(C)}
                      onChange={(event) =>
                        setSelected((current) =>
                          event.target.checked
                            ? [...new Set([...current, ...rows.map((row) => row.id)])]
                            : current.filter((id) => !rows.some((row) => row.id === id))
                        )
                      }
                      inputProps={{ 'aria-label': 'Select all employees on this page' }}
                    />
                  </TableCell>
                  <TableCell sx={{ ...headCellSx, ...stickyHead(C, 44), width: 230, minWidth: 230, maxWidth: 230 }}>
                    Employee
                  </TableCell>
                  <TableCell sx={{ ...headCellSx, ...stickyHead(C, 274, stickyEdge(C)), width: 220, minWidth: 220, maxWidth: 220 }}>Department / Designation</TableCell>
                  <TableCell sx={{ ...headCellSx, minWidth: 210 }}>Attendance Method</TableCell>
                  {fields.map(([field, label]) => (
                    <TableCell key={field} align="center" sx={{ ...headCellSx, minWidth: 160 }}>
                      {label}
                    </TableCell>
                  ))}
                  <TableCell align="center" sx={{ ...headCellSx, minWidth: 150 }}>
                    Face Verification
                  </TableCell>
                  <TableCell sx={{ ...headCellSx, minWidth: 260 }}>Fingerprint Device</TableCell>
                  <TableCell align="center" sx={{ ...headCellSx, minWidth: 90 }}>
                    Actions
                  </TableCell>
                </TableRow>
              </TableHead>

              <TableBody>
                {rows.map((row) => {
                  const methodLabel = row.attendance_method?.replace('Biometric', 'Fingerprint')
                  const hasFingerprint = methodLabel?.toLowerCase().includes('fingerprint')
                  const hasMobile = methodLabel?.toLowerCase().includes('mobile')
                  const MethodIcon = hasFingerprint ? Fingerprint : hasMobile ? Smartphone : null
                  const isSelected = selected.includes(row.id)

                  return (
                    <TableRow
                      key={row.id}
                      hover
                      selected={isSelected}
                      sx={{
                        /* Employee table row sizing, applied to every data cell (checkbox cell keeps its own compact padding) */
                        height: '4rem',
                        '& td:not(.MuiTableCell-paddingCheckbox)': { py: 1.25, px: 1.5, fontSize: '0.875rem', verticalAlign: 'middle', whiteSpace: 'nowrap' },
                        '&.Mui-selected, &.Mui-selected:hover': { bgcolor: C.selectedRow },
                        '&.Mui-selected > .MuiTableCell-root': { bgcolor: C.selectedRow },
                        '&:hover > .MuiTableCell-root': { bgcolor: C.hover },
                        '&.Mui-selected:hover > .MuiTableCell-root': { bgcolor: C.selectedRowHover },
                      }}
                    >
                      <TableCell
                        padding="checkbox"
                        sx={{ ...stickyBody(C, 0), width: 44, minWidth: 44, pl: 1 }}
                      >
                        <Checkbox
                          checked={isSelected}
                          sx={checkboxSx(C)}
                          onChange={() => toggleSelected(row.id)}
                          inputProps={{ 'aria-label': `Select ${row.name}` }}
                        />
                      </TableCell>

                      <TableCell sx={{ ...stickyBody(C, 44), width: 230, minWidth: 230, maxWidth: 230 }}>
                        <Stack spacing={0.25} sx={{ minWidth: 0 }}>
                          <Typography variant="body2" noWrap sx={{ fontWeight: 600, color: 'text.primary', lineHeight: 1.35 }}>{row.name}</Typography>
                          <Typography variant="caption" noWrap color="text.secondary" sx={{ lineHeight: 1.3 }}>{row.employee_code || '—'}</Typography>
                        </Stack>
                      </TableCell>

                      <TableCell sx={{ ...stickyBody(C, 274, stickyEdge(C)), width: 220, minWidth: 220, maxWidth: 220 }}>
                        <Stack spacing={0.25} sx={{ minWidth: 0 }}>
                          <Typography variant="body2" noWrap sx={{ fontWeight: 600, lineHeight: 1.35 }}>{directory.data?.get(String(row.id))?.department || '—'}</Typography>
                          <Typography variant="caption" noWrap color="text.secondary" sx={{ lineHeight: 1.3 }}>{directory.data?.get(String(row.id))?.designation || row.role || '—'}</Typography>
                        </Stack>
                      </TableCell>

                      <TableCell sx={{ minWidth: 210 }}>
                        <Chip
                          size="small"
                          icon={MethodIcon ? <MethodIcon size={14} aria-hidden="true" /> : undefined}
                          label={methodLabel}
                          sx={{
                            height: '1.625rem',
                            borderRadius: '8px',
                            fontSize: C.overline,
                            fontWeight: 600,
                            bgcolor: hasFingerprint || hasMobile ? C.active : C.hover,
                            color: hasFingerprint || hasMobile ? C.primary : C.muted,
                            '& .MuiChip-icon': { color: 'inherit', ml: 0.75 },
                          }}
                        />
                      </TableCell>

                      {fields.map(([field, label]) => {
                        const message =
                          field === 'auto_punch_out_enabled'
                            ? 'Saved as configuration; automatic execution requires a scheduler.'
                            : `${label} permission`

                        return (
                          <TableCell key={field} align="center" sx={{ minWidth: 160 }}>
                            <Tooltip title={message}>
                              <Box
                                component="span"
                                sx={{ display: 'inline-flex', alignItems: 'center', justifyContent: 'center' }}
                              >
                                <Switch
                                  size="small"
                                  checked={Boolean(row[field])}
                                  disabled={busy}
                                  onChange={(event) => updateOne(row, field, event.target.checked)}
                                  inputProps={{ 'aria-label': `${label} for ${row.name}` }}
                                  sx={switchSx(C)}
                                />
                              </Box>
                            </Tooltip>
                          </TableCell>
                        )
                      })}

                      <TableCell align="center" sx={{ minWidth: 150 }}>
                        <Tooltip title="Secure face matching and liveness verification are not configured. Photo capture is not face verification.">
                          <Chip
                            size="small"
                            variant="outlined"
                            label="Unavailable"
                            sx={{
                              height: '1.5rem',
                              fontSize: C.overline,
                              borderRadius: '8px',
                              color: C.muted,
                              borderColor: C.border,
                              fontWeight: 600,
                            }}
                          />
                        </Tooltip>
                      </TableCell>

                      <TableCell sx={{ minWidth: 260 }}>
                        {row.biometric_devices?.length ? (
                          <Stack direction="row" spacing={0.5} useFlexGap sx={{ flexWrap: 'nowrap' }}>
                            {row.biometric_devices.map((device) => (
                              <Chip
                                key={device.id}
                                size="small"
                                icon={<Fingerprint size={13} aria-hidden="true" />}
                                label={device.name}
                                sx={{
                                  height: '1.625rem',
                                  fontSize: C.overline,
                                  borderRadius: '8px',
                                  fontWeight: 600,
                                  bgcolor: C.active,
                                  color: C.primary,
                                  '& .MuiChip-icon': { color: 'inherit', ml: 0.75 },
                                }}
                              />
                            ))}
                          </Stack>
                        ) : (
                          <Typography variant="body2" color="text.secondary">
                            No assigned fingerprint device
                          </Typography>
                        )}
                      </TableCell>

                      <TableCell align="center" sx={{ minWidth: 90 }}>
                        <Tooltip title="More actions">
                          <span>
                            <Button
                              aria-label={`More actions for ${row.name}`}
                              aria-haspopup="menu"
                              onClick={(event) => setRowMenu({ anchor: event.currentTarget, rowId: row.id })}
                              sx={{
                                minWidth: 28,
                                width: '1.75rem',
                                height: '1.75rem',
                                p: 0,
                                borderRadius: '8px',
                                color: C.navy,
                                '&:hover': { bgcolor: C.active },
                              }}
                            >
                              <MoreVertical size={17} aria-hidden="true" />
                            </Button>
                          </span>
                        </Tooltip>
                      </TableCell>
                    </TableRow>
                  )
                })}
              </TableBody>
            </Table>
          </TableContainer>

          {/* ---------- Pagination ---------- */}
          <Stack
            direction={{ xs: 'column', sm: 'row' }}
            spacing={1.5}
            alignItems={{ xs: 'flex-start', sm: 'center' }}
            justifyContent="space-between"
            sx={{ px: 2, py: 1.25, borderTop: `1px solid ${C.border}` }}
          >
            <Typography sx={{ color: C.navy, fontSize: C.caption }}>
              Showing {rangeStart} – {rangeEnd} of {totalCount} employees
            </Typography>

            <Stack direction="row" spacing={0.75} alignItems="center" flexWrap="wrap" component="nav" aria-label="Pagination">
              <Typography sx={{ color: C.muted, fontSize: C.caption }}>Rows per page</Typography>
              <FormControl size="small" sx={{ minWidth: 78, ...controlSx(C) }}>
                <Select
                  value={pageSize}
                  inputProps={{ 'aria-label': 'Rows per page' }}
                  onChange={(event) => { setPageSize(Number(event.target.value)); setPage(0); setSelected([]) }}
                >
                  {PAGE_SIZES.map((size) => <MenuItem key={size} value={size}>{size}</MenuItem>)}
                </Select>
              </FormControl>
              <Button
                variant="outlined"
                disabled={page === 0}
                onClick={() => changePage(page - 1)}
                sx={pageNavButtonSx(C)}
              >
                Previous
              </Button>

              {pageWindow(page, totalPages).map((index) => (
                <Button
                  key={index}
                  aria-label={`Page ${index + 1}`}
                  aria-current={index === page ? 'page' : undefined}
                  onClick={() => changePage(index)}
                  sx={pageButtonSx(C, index === page)}
                >
                  {index + 1}
                </Button>
              ))}

              <Button
                variant="outlined"
                disabled={page >= totalPages - 1}
                onClick={() => changePage(page + 1)}
                sx={pageNavButtonSx(C)}
              >
                Next
              </Button>
            </Stack>
          </Stack>
        </Paper>
      )}

      {/* ---------- Row actions menu ---------- */}
      <Menu
        anchorEl={rowMenu?.anchor}
        open={Boolean(rowMenu && menuRow)}
        onClose={() => setRowMenu(null)}
        slotProps={{ paper: { sx: { minWidth: 190, borderRadius: '12px', border: `1px solid ${C.border}` } } }}
      >
        {menuRow ? (
          <MenuItem
            onClick={() => {
              toggleSelected(menuRow.id)
              setRowMenu(null)
            }}
          >
            {selected.includes(menuRow.id) ? 'Deselect employee' : 'Select employee'}
          </MenuItem>
        ) : null}
      </Menu>

      <Snackbar
        open={Boolean(notice)}
        autoHideDuration={4500}
        onClose={() => setNotice(null)}
        anchorOrigin={{ vertical: 'bottom', horizontal: 'center' }}
      >
        {notice && (
          <Alert severity={notice.severity} onClose={() => setNotice(null)} variant="filled">
            {notice.message}
          </Alert>
        )}
      </Snackbar>
    </Box>
  )
}

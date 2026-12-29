import { Box, Button, Skeleton, Stack, Table, TableBody, TableCell, TableContainer, TableHead, TableRow, Typography } from '@mui/material'
import { BadgeCheck, MapPinOff } from 'lucide-react'
import { StatusChip } from '../../../components/common/StatusChip'
import { NO_VALUE, formatDate, formatTime } from '../utils/format'
import { ColumnHeader, headCellSx } from '../../employees/components/ColumnHeader'

const cellSx = { py: 1.25 }

function VerifiedNote({ verified }) {
  if (verified === null || verified === undefined) return null
  const Icon = verified ? BadgeCheck : MapPinOff
  return (
    <Stack direction="row" sx={{ alignItems: 'center', gap: 0.5, color: verified ? 'success.main' : 'warning.dark', mt: 0.25 }}>
      <Icon size={12} aria-hidden="true" />
      <Typography variant="caption" sx={{ lineHeight: 1.2 }}>{verified ? 'Verified' : 'Not verified'}</Typography>
    </Stack>
  )
}

function TimeCell({ time, verified }) {
  if (!time) return <Typography variant="body2" color="text.secondary">{NO_VALUE}</Typography>
  return (
    <Box>
      <Typography variant="body2" sx={{ fontWeight: 600 }}>{formatTime(time)}</Typography>
      <VerifiedNote verified={verified} />
    </Box>
  )
}

function SkeletonRows({ columns }) {
  return Array.from({ length: 6 }, (_, row) => (
    <TableRow key={row}>
      {Array.from({ length: columns }, (_cell, cell) => (
        <TableCell key={cell} sx={cellSx}><Skeleton variant="text" width={cell === 0 ? 140 : 70} /></TableCell>
      ))}
    </TableRow>
  ))
}

// `sortKey` is the backend `ordering` value; `filter` names the query filter the column's funnel controls.
const COLUMNS = [
  { id: 'employee', label: 'Employee', sortKey: 'employee_name', filter: 'employee' },
  { id: 'date', label: 'Date', sortKey: 'attendance_date', rangeOnly: true },
  { id: 'branch', label: 'Branch', filter: 'branch' },
  { id: 'department', label: 'Department', filter: 'department' },
  { id: 'designation', label: 'Designation', sortKey: 'designation', filter: 'designation' },
  { id: 'check_in', label: 'Check In', sortKey: 'check_in' },
  { id: 'check_out', label: 'Check Out', sortKey: 'check_out' },
  { id: 'working_hours', label: 'Working Hours' },
  { id: 'status', label: 'Status', filter: 'status' },
]

export function AttendanceTable({ rows, loading, showDate, onOpen, sort, onSort, filters, onFilter, filterOptions }) {
  const columns = COLUMNS.filter((column) => showDate || !column.rangeOnly)

  return (
    <TableContainer sx={{ border: 0, borderRadius: 0, maxHeight: 'min(690px, max(calc(100vh - 300px), 448px))', '& .MuiTableHead-root .MuiTableCell-head': { position: 'sticky', top: 0, zIndex: 2 } }}>
      <Table size="small" sx={{ minWidth: 900, '& .MuiTableBody-root .MuiTableRow-root': { height: '4rem', '& > .MuiTableCell-root': { py: 1.25, px: { xs: 1, xl: 1.5 }, fontSize: '0.875rem', verticalAlign: 'middle', whiteSpace: 'nowrap' } } }} aria-label="Attendance records">
        <TableHead>
          <TableRow>
            {columns.map((column) => {
              const options = column.filter ? filterOptions[column.filter] : undefined
              return (
                <ColumnHeader
                  key={column.id}
                  column={{ id: column.sortKey ?? column.id, label: column.label, sort: Boolean(column.sortKey), filter: options ? 'select' : null, single: column.filter !== 'employee' }}
                  sort={sort}
                  onSort={onSort}
                  filterId={column.filter}
                  filterValue={column.filter === 'employee' ? filters.employee : column.filter && filters[column.filter] ? [filters[column.filter]] : undefined}
                  onFilterChange={(key, value) => onFilter({ [key]: key === 'employee' ? value ?? [] : value?.[0] ?? '' })}
                  options={options}
                />
              )
            })}
            <TableCell align="right" sx={headCellSx}>Actions</TableCell>
          </TableRow>
        </TableHead>
        <TableBody>
          {loading ? <SkeletonRows columns={columns.length + 1} /> : rows.map((row) => {
            const { employee } = row
            return (
              <TableRow
                key={`${employee.id}-${row.attendance_date}`} hover onClick={() => onOpen(row)}
                sx={{ cursor: 'pointer' }}
              >
                <TableCell sx={cellSx}>
                  <Box sx={{ minWidth: 0 }}>
                    <Typography variant="body2" sx={{ fontWeight: 600, color: 'text.primary', lineHeight: 1.35 }} noWrap>{employee.name}</Typography>
                    <Typography variant="caption" color="text.secondary" sx={{ display: 'block', lineHeight: 1.3, fontVariantNumeric: 'tabular-nums' }}>{employee.employee_code}</Typography>
                  </Box>
                </TableCell>
                {showDate ? <TableCell sx={{ ...cellSx, whiteSpace: 'nowrap' }}>{formatDate(row.attendance_date)}</TableCell> : null}
                <TableCell sx={cellSx}>{row.branch?.name ?? NO_VALUE}</TableCell>
                <TableCell sx={cellSx}>{row.department?.name ?? NO_VALUE}</TableCell>
                <TableCell sx={cellSx}>{row.designation?.name ?? NO_VALUE}</TableCell>
                <TableCell sx={cellSx}><TimeCell time={row.check_in_at} verified={row.check_in_location_verified} /></TableCell>
                <TableCell sx={cellSx}><TimeCell time={row.check_out_at} verified={row.has_check_out ? row.check_out_location_verified : null} /></TableCell>
                <TableCell sx={cellSx}>{row.working_hours_display ?? NO_VALUE}</TableCell>
                <TableCell sx={cellSx}><StatusChip label={row.status === 'PRESENT' ? 'Present' : 'Absent'} /></TableCell>
                <TableCell sx={cellSx} align="right">
                  <Button
                    size="small" aria-label={`View attendance details for ${employee.name} on ${formatDate(row.attendance_date)}`}
                    onClick={(event) => { event.stopPropagation(); onOpen(row) }}
                  >
                    View
                  </Button>
                </TableCell>
              </TableRow>
            )
          })}
        </TableBody>
      </Table>
    </TableContainer>
  )
}

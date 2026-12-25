import { Box, Button, Card, Chip, Stack, Typography } from '@mui/material'
import { SearchInput } from '../../../components/common/SearchInput'

const STATUS_OPTIONS = [
  { value: 'present', label: 'Present' },
  { value: 'absent', label: 'Absent' },
]

const FILTER_LABELS = { employee: 'Employee', branch: 'Branch', department: 'Department', designation: 'Designation', status: 'Status' }

const toOptions = (items, parentKey, parents) => {
  const parentNames = new Map((parents ?? []).map((item) => [String(item.id), item.name]))
  return items.map((item) => ({ value: String(item.id), label: item.name, sublabel: parentNames.get(String(item[parentKey])) }))
}

// Choices for the column-header funnels. Departments follow the chosen branch, designations the chosen department.
export function attendanceFilterOptions(filters, options) {
  const departments = filters.branch
    ? options.departments.filter((item) => String(item.branch) === filters.branch)
    : options.departments
  const designations = filters.department
    ? options.designations.filter((item) => String(item.department) === filters.department)
    : options.designations
  // A single branch needs no filter; the backend already scopes results to the user's branches.
  const showBranch = options.branches.length > 1

  return {
    branch: showBranch ? toOptions(options.branches) : undefined,
    department: toOptions(departments, 'branch', showBranch ? options.branches : []),
    designation: toOptions(designations, 'department', options.departments),
    status: STATUS_OPTIONS,
  }
}

// Toolbar card, laid out like the Employees page: record count, search and the active-filter chips.
export function AttendanceFilters({ total, loading, search, onSearch, filters, onFilter, onClear, filterOptions }) {
  const active = Object.keys(FILTER_LABELS).filter((key) => Array.isArray(filters[key]) ? filters[key].length > 0 : Boolean(filters[key]))
  const describe = (key) => {
    if (key === 'employee') {
      const names = filters.employee.map((id) => filterOptions.employee?.find((option) => option.value === id)?.label ?? id)
      return names.length > 2 ? names.slice(0, 2).join(', ') + ' +' + (names.length - 2) : names.join(', ')
    }
    return filterOptions[key]?.find((option) => option.value === filters[key])?.label ?? filters[key]
  }

  return (
    <Card sx={{ mb: 2 }}>
      <Box sx={{ p: { xs: 1.5, sm: 2 } }}>
        <Stack direction={{ xs: 'column', md: 'row' }} sx={{ gap: 1.5, alignItems: { md: 'center' }, justifyContent: 'space-between' }}>
          <Typography variant="h6" component="h2" sx={{ color: 'text.primary', whiteSpace: 'nowrap' }}>
            <Box component="span" sx={{ color: 'secondary.main', fontVariantNumeric: 'tabular-nums' }}>{loading ? '…' : total}</Box>
            {' '}Attendance Records
          </Typography>
          <Box sx={{ width: { xs: '100%', sm: 320 }, maxWidth: '100%' }}>
            <SearchInput value={search} onChange={onSearch} placeholder="Search by employee name or ID..." label="Search attendance by employee name or ID" />
          </Box>
        </Stack>
        {active.length > 0 ? (
          <Stack direction="row" sx={{ gap: 1, mt: 1.5, flexWrap: 'wrap', alignItems: 'center' }} aria-label="Active filters">
            {active.map((key) => (
              <Chip key={key} size="small" color="info" variant="outlined" label={`${FILTER_LABELS[key]}: ${describe(key)}`} onDelete={() => onFilter({ [key]: '' })} />
            ))}
            <Button size="small" onClick={onClear}>Clear filters</Button>
          </Stack>
        ) : null}
      </Box>
    </Card>
  )
}

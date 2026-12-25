import apiClient from '../../../services/apiClient'

const unwrap = (response) => response.data?.data ?? response.data
const asList = (data) => (Array.isArray(data) ? data : [])

export const DEFAULT_PAGE_SIZE = 10
export const PAGE_SIZE_OPTIONS = [10, 25, 50] // backend max_page_size is 100

// Single source of truth for turning UI state into backend query params. The list, summary and export calls all
// use it so an export always matches what the table shows. Empty / "all" values are omitted entirely.
export function buildFilterParams({ range, filters }) {
  const params = range.start === range.end
    ? { date: range.start }
    : { start_date: range.start, end_date: range.end }
  const search = filters.search?.trim()
  if (filters.employee?.length) params.employee = filters.employee.join(',')
  if (filters.branch) params.branch = filters.branch
  if (filters.department) params.department = filters.department
  if (filters.designation) params.designation = filters.designation
  if (filters.status) params.status = filters.status
  if (search) params.search = search
  if (filters.ordering) params.ordering = filters.ordering
  return params
}

// The summary API takes no status filter (it always reports present and absent together).
export function buildSummaryParams(state) {
  const params = buildFilterParams(state)
  delete params.status
  delete params.ordering
  return params
}

export const attendanceApi = {
  list: async (params, signal) => unwrap(await apiClient.get('/attendance/admin/', { params, signal })),
  summary: async (params, signal) => unwrap(await apiClient.get('/attendance/admin/summary/', { params, signal })),
  detail: async (employeeId, date, signal) =>
    unwrap(await apiClient.get(`/attendance/admin/${employeeId}/`, { params: { date }, signal })),
  attendanceLog: async ({ employeeId, branchId, startDate, endDate, selectedDate }, signal) =>
    unwrap(await apiClient.get('/attendance/admin/log/', {
      params: { employee_id: employeeId, branch_id: branchId, start_date: startDate, end_date: endDate, selected_date: selectedDate }, signal, skipBranchContext: true,
    })),
  addAttendancePunch: async (payload) => unwrap(await apiClient.post('/attendance/admin/log/punches/', payload)),
  updateAttendancePunch: async (attendanceId, payload) => unwrap(await apiClient.patch(`/attendance/admin/log/punches/${attendanceId}/`, payload)),
  applyAttendanceAdjustment: async (changes) => unwrap(await apiClient.post('/attendance/admin/bulk-adjustments/save/', { changes })),
  photo: async (url, signal) => {
    const response = await apiClient.get(url, { responseType: 'blob', signal })
    return URL.createObjectURL(response.data)
  },
  // Returns { blob, filename } for the backend-generated CSV (not paginated, same filters as the list).
  exportCsv: async (params) => {
    const response = await apiClient.get('/attendance/admin/export/', { params, responseType: 'blob', timeout: 120000 })
    const disposition = response.headers?.['content-disposition'] ?? ''
    const match = /filename\*?=(?:UTF-8'')?"?([^";]+)"?/i.exec(disposition)
    return { blob: response.data, filename: match ? decodeURIComponent(match[1]) : null }
  },
  // Branch / department / designation options come from the existing scoped dropdown endpoints.
  // Inactive records are included so historical attendance can still be filtered by them.
  filterOptions: async (signal) => {
    const [branches, departments, designations] = await Promise.all(
      ['/branches/', '/departments/', '/designations/'].map((url) =>
        apiClient.get(url, { params: { include_inactive: true }, signal }),
      ),
    )
    return { branches: asList(unwrap(branches)), departments: asList(unwrap(departments)), designations: asList(unwrap(designations)) }
  },
}

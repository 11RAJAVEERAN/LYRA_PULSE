import { keepPreviousData, useMutation, useQuery } from '@tanstack/react-query'
import { attendanceApi, buildFilterParams, buildSummaryParams } from '../api/attendanceApi'
import { employeesApi } from '../../employees/api/employeesApi'
import { columnById, selectOptions } from '../../employees/employeeColumns'

// Silent background polling for the live Attendance screen. The previous data stays on screen while a refetch runs
// (keepPreviousData / cached data), so nothing flashes. staleTime: 0 is needed for refetchOnWindowFocus to actually
// refetch, because the app-wide default staleTime is 5 minutes. TanStack pauses the interval while the tab is hidden.
export const ATTENDANCE_REFRESH_MS = 5000
const LIVE_REFRESH = { refetchInterval: ATTENDANCE_REFRESH_MS, refetchOnWindowFocus: true, staleTime: 0 }

// Query keys contain every parameter that changes the result, so a filter change never shows stale data.
export const attendanceKeys = {
  all: ['attendance'],
  summary: (params) => ['attendance', 'summary', params],
  list: (params) => ['attendance', 'list', params],
  detail: (employeeId, date) => ['attendance', 'detail', employeeId, date],
  options: ['attendance', 'filter-options'],
}

export function useAttendanceSummary(state) {
  const params = buildSummaryParams(state)
  return useQuery({
    queryKey: attendanceKeys.summary(params),
    queryFn: ({ signal }) => attendanceApi.summary(params, signal),
    placeholderData: keepPreviousData,
    ...LIVE_REFRESH,
  })
}

// Dashboard "today" counts. No date is sent, so the server resolves its own today (and the query rolls over to the
// new day at midnight on its own); scoping to the signed-in user's organization/branches is done by the backend.
export function useTodayAttendanceSummary() {
  return useQuery({
    queryKey: attendanceKeys.summary({}),
    queryFn: ({ signal }) => attendanceApi.summary({}, signal),
    ...LIVE_REFRESH,
  })
}

// Keep Present and Absent grouped across the entire paginated result.
async function fetchPresentFirst(params, signal) {
  const { page, page_size: size } = params
  const [present, absent] = await Promise.all([
    attendanceApi.list({ ...params, status: 'present', page: 1 }, signal),
    attendanceApi.list({ ...params, status: 'absent', page: 1 }, signal),
  ])

  async function sliceGroup(status, first, offset, limit) {
    const length = Math.min(limit, Math.max(0, first.count - offset))
    if (!length) return []
    const firstPage = Math.floor(offset / size) + 1
    const lastPage = Math.floor((offset + length - 1) / size) + 1
    const pages = await Promise.all(Array.from({ length: lastPage - firstPage + 1 }, (_, index) => {
      const number = firstPage + index
      return number === 1 ? first : attendanceApi.list({ ...params, status, page: number }, signal)
    }))
    return pages.flatMap((result) => result.results).slice(offset % size, offset % size + length)
  }

  const offset = (page - 1) * size
  const presentRows = await sliceGroup('present', present, offset, size)
  const absentOffset = Math.max(0, offset - present.count)
  const absentRows = await sliceGroup('absent', absent, absentOffset, size - presentRows.length)
  return { ...present, count: present.count + absent.count, results: [...presentRows, ...absentRows], page, page_size: size }
}

export function useAttendanceList(state, page, pageSize) {
  const params = { ...buildFilterParams(state), page, page_size: pageSize }
  return useQuery({
    queryKey: attendanceKeys.list(params),
    queryFn: ({ signal }) => params.status
      ? attendanceApi.list(params, signal)
      : fetchPresentFirst(params, signal),
    placeholderData: keepPreviousData,
    ...LIVE_REFRESH,
  })
}

// Only fetched (and polled) while the drawer is open on a row; closing it stops the polling.
export function useAttendanceDetail(selection, open) {
  return useQuery({
    queryKey: attendanceKeys.detail(selection?.employeeId, selection?.date),
    queryFn: ({ signal }) => attendanceApi.detail(selection.employeeId, selection.date, signal),
    enabled: Boolean(selection) && open,
    retry: false,
    ...LIVE_REFRESH,
  })
}

export function useAttendanceFilterOptions() {
  return useQuery({
    queryKey: attendanceKeys.options,
    queryFn: ({ signal }) => attendanceApi.filterOptions(signal),
  })
}

export function useAttendanceExport() {
  return useMutation({
    mutationFn: (state) => attendanceApi.exportCsv(buildFilterParams(state)),
  })
}

export function downloadBlob(blob, filename) {
  const url = URL.createObjectURL(blob)
  const link = document.createElement('a')
  link.href = url
  link.download = filename
  document.body.appendChild(link)
  link.click()
  link.remove()
  setTimeout(() => URL.revokeObjectURL(url), 1000)
}

// Use the Employees page's name/code options for the Attendance employee filter.
export function useAttendanceEmployeeOptions() {
  return useQuery({
    queryKey: ['attendance', 'employee-filter-options'],
    queryFn: async () => selectOptions(await employeesApi.list(), columnById('employee'), {}),
  })
}

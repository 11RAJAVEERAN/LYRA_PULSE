import apiClient from '../../../services/apiClient'

const unwrap = (response) => response.data?.data ?? response.data

export const attendanceRulesApi = {
  list: async (signal) => unwrap(await apiClient.get('/attendance/policies/', { signal })),
  options: async (organizationId, signal) => unwrap(await apiClient.get('/attendance/policies/options/', {
    params: organizationId ? { organization_id: organizationId } : {}, signal, skipBranchContext: true,
  })),
  create: async (payload) => unwrap(await apiClient.post('/attendance/policies/', payload)),
  update: async (policyId, payload) => unwrap(await apiClient.patch(`/attendance/policies/${policyId}/`, payload)),
  versions: async (policyId, signal) => unwrap(await apiClient.get(`/attendance/policies/${policyId}/versions/`, { signal })),
  createVersion: async (policyId, payload) => unwrap(await apiClient.post(`/attendance/policies/${policyId}/versions/`, payload)),
  updateVersion: async (policyId, versionId, payload) => unwrap(await apiClient.patch(`/attendance/policies/${policyId}/versions/${versionId}/`, payload)),
  createBreak: async (policyId, versionId, payload) => unwrap(await apiClient.post(`/attendance/policies/${policyId}/versions/${versionId}/breaks/`, payload)),
  updateBreak: async (policyId, versionId, payload) => unwrap(await apiClient.patch(`/attendance/policies/${policyId}/versions/${versionId}/breaks/`, payload)),
  publish: async (policyId, versionId) => unwrap(await apiClient.post(`/attendance/policies/${policyId}/versions/${versionId}/publish/`)),
  archive: async (policyId) => unwrap(await apiClient.post(`/attendance/policies/${policyId}/archive/`)),
  clone: async (policyId, payload) => unwrap(await apiClient.post(`/attendance/policies/${policyId}/clone/`, payload)),
  audit: async (policyId, signal) => unwrap(await apiClient.get(`/attendance/policies/${policyId}/audit/`, { signal })),
  holidays: async (signal) => unwrap(await apiClient.get('/attendance/holidays/', { signal })),
  createHoliday: async (payload) => unwrap(await apiClient.post('/attendance/holidays/', payload)),
  compOffCredits: async (holidayId, signal) => unwrap(await apiClient.get(`/attendance/holidays/${holidayId}/comp-off/`, { signal })),
  reviewCompOff: async (holidayId, payload) => unwrap(await apiClient.patch(`/attendance/holidays/${holidayId}/comp-off/`, payload)),
  recalculationPreview: async (payload) => unwrap(await apiClient.post('/attendance/recalculations/preview/', payload)),
  recalculationHistory: async (signal) => unwrap(await apiClient.get('/attendance/recalculations/history/', { signal })),
  approveRecalculation: async (id) => unwrap(await apiClient.post(`/attendance/recalculations/${id}/approve/`)),
}

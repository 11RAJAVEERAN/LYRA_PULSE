import apiClient from '../../../services/apiClient'

const unwrap = (response) => response.data?.data ?? response.data

export const payrollApi = {
  groups: async (params) => unwrap(await apiClient.get('/payroll/groups/', { params })),
  createGroup: async (payload) => unwrap(await apiClient.post('/payroll/groups/', payload)),
  updateGroup: async (id, payload) => unwrap(await apiClient.patch(`/payroll/groups/${id}/`, payload)),
  updateGroupStatus: async (id, is_active) => unwrap(await apiClient.patch(`/payroll/groups/${id}/status/`, { is_active })),
  groupEmployees: async (id, params) => unwrap(await apiClient.get(`/payroll/groups/${id}/employees/`, { params })),
  assignEmployee: async (employee_id, payroll_group_id) => unwrap(await apiClient.post('/payroll/assignments/', { employee_id, payroll_group_id })),
  employeeHistory: async (employeeId) => unwrap(await apiClient.get(`/payroll/employees/${employeeId}/assignments/`)),
  runs: async (params) => unwrap(await apiClient.get('/payroll/runs/', { params })),
  eligibleEmployees: async (params) => unwrap(await apiClient.get('/payroll/eligible-employees/', { params })),
  createRun: async (payload) => unwrap(await apiClient.post('/payroll/runs/', payload)),
  run: async (id) => unwrap(await apiClient.get(`/payroll/runs/${id}/`)),
  calculateRun: async (id) => unwrap(await apiClient.post(`/payroll/runs/${id}/calculate/`)),
  reviewRun: async (id) => unwrap(await apiClient.post(`/payroll/runs/${id}/review/`)),
  reviewRecord: async (id) => unwrap(await apiClient.patch(`/payroll/records/${id}/review/`, { reviewed: true })),
  finalizeRun: async (id) => unwrap(await apiClient.post(`/payroll/runs/${id}/finalize/`)),
  payrollSettings: async (params) => unwrap(await apiClient.get('/payroll/settings/', { params })),
  savePayrollSettings: async (payload) => unwrap(await apiClient.patch('/payroll/settings/', payload)),
  adjustments: async (recordId) => unwrap(await apiClient.get(`/payroll/records/${recordId}/adjustments/`)),
  addAdjustment: async (recordId, payload) => unwrap(await apiClient.post(`/payroll/records/${recordId}/adjustments/`, payload)),
  reviewAdjustment: async (id, status) => unwrap(await apiClient.patch(`/payroll/adjustments/${id}/review/`, { status })),
}

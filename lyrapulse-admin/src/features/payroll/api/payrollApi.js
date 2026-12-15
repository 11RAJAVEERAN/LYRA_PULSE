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
}

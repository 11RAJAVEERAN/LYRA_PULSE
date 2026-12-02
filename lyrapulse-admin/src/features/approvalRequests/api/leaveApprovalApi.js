import apiClient from '../../../services/apiClient'

const unwrap = (response) => response.data?.data ?? response.data

export const leaveApprovalApi = {
  async list(params) {
    return unwrap(await apiClient.get('leaves/approvals/', { params }))
  },
  async decide(id, decision, note = '') {
    return unwrap(await apiClient.post(`leaves/approvals/${id}/${decision}/`, { note }))
  },
}

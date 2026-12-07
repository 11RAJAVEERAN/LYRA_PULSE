export const apiConfig = {
  baseUrl: import.meta.env.VITE_API_BASE_URL ?? 'http://192.168.1.4:8000/api/v1',
  timeout: 15000,
  refreshEnabled: true,
}

// export const apiConfig = {
//   baseUrl: import.meta.env.VITE_API_BASE_URL ?? 'https://cz3hhsxq-8001.inc1.devtunnels.ms/api/v1/',
//   timeout: 15000,
//   refreshEnabled: true,
// }
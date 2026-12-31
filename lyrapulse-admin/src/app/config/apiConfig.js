export const apiConfig = {
  baseUrl: import.meta.env.VITE_API_BASE_URL ?? 'http://192.168.1.100:8000/api/v1',
  timeout: 15000,
  refreshEnabled: true,
}

// export const apiConfig = {
//   baseUrl: import.meta.env.VITE_API_BASE_URL ?? 'https://cz3hhsxq-8001.inc1.devtunnels.ms/api/v1/',
//   timeout: 15000,
//   refreshEnabled: true,
// }

// export const apiConfig = {
//   baseUrl: import.meta.env.VITE_API_BASE_URL ?? 'https://4vflz9vf-8000.inc1.devtunnels.ms/',
//   timeout: 15000,
//   refreshEnabled: true,
// }
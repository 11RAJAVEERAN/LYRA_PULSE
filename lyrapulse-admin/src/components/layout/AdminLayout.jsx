import { Box, Drawer, GlobalStyles, useMediaQuery, useTheme } from '@mui/material'
import { useState } from 'react'
import { Outlet, useLocation } from 'react-router-dom'
import { Sidebar } from './Sidebar'
import { Topbar } from './Topbar'

// Fluid root size for the admin shell: 16px up to 1440px wide, rising to 18px at 1920px and above.
// rem-based text, spacing and controls scale with it. Mounted here so the login page is unaffected.
const adminRootStyles = { html: { fontSize: 'clamp(1rem, 0.625rem + 0.41667vw, 1.125rem)' } }

const pageTitles = {
  '/dashboard': 'Dashboard',
  '/employees': 'Employees',
  '/attendance': 'Attendance',
  '/payroll/bulk-attendance-adjustments': 'Bulk Attendance Adjustments',
  '/payroll/management': 'Payroll Management',
  '/payroll/groups': 'Payroll Groups',
  '/shifts': 'Shifts',
  '/shift-assignments': 'Shift Assignments',
  '/admin-users': 'Admin users',
  '/leaves': 'Leaves',
  '/approval-requests': 'Approval Requests',
  '/permissions': 'Permissions',
  '/branches': 'Branches',
  '/companies': 'Companies',
  '/departments': 'Departments',
  '/designations': 'Designations',
  '/devices': 'Devices',
  '/reports': 'Reports',
  '/settings': 'Settings',
}

export function AdminLayout() {
  const theme = useTheme()
  const location = useLocation()
  const isMobile = useMediaQuery(theme.breakpoints.down('md'))
  const [sidebarOpen, setSidebarOpen] = useState(false)
  const [collapsed, setCollapsed] = useState(false)

  const sidebarContent = (
    <Sidebar
      collapsed={isMobile ? false : collapsed}
      belowHeader={!isMobile}
      onToggle={!isMobile ? () => setCollapsed((value) => !value) : undefined}
      onNavigate={() => setSidebarOpen(false)}
    />
  )

  return (
    <Box sx={{ display: 'flex', flexDirection: 'column', width: '100%', maxWidth: '100%', minHeight: '100vh', overflowX: 'clip', backgroundColor: 'background.default' }}>
      <GlobalStyles styles={adminRootStyles} />
      <Topbar
        title={pageTitles[location.pathname] ?? 'LYRA PULSE'}
        onMenu={() => setSidebarOpen(true)}
        showMenu={isMobile}
        collapsed={collapsed}
        onToggle={!isMobile ? () => setCollapsed((value) => !value) : undefined}
      />

      <Box sx={{ display: 'flex', flex: '1 1 auto', minHeight: 'calc(100vh - 4.25rem)', minWidth: 0, maxWidth: '100%' }}>
        {!isMobile ? (
          <Box sx={{ width: collapsed ? '5rem' : '16.5rem', height: 'calc(100vh - 4.25rem)', flexShrink: 0 }}>{sidebarContent}</Box>
        ) : (
          <Drawer
            variant="temporary"
            open={sidebarOpen}
            onClose={() => setSidebarOpen(false)}
            ModalProps={{ keepMounted: true }}
            slotProps={{ paper: { sx: { width: '17rem' } } }}
          >
            {sidebarContent}
          </Drawer>
        )}

        <Box sx={{ flex: '1 1 0%', minWidth: 0, maxWidth: '100%' }}>
          <Box component="main" sx={{ width: '100%', minWidth: 0, maxWidth: '112.5rem', mx: 'auto', px: { xs: 2, sm: 2.5, lg: 3 }, pt: { xs: 2, sm: 2.5, lg: 3 }, pb: { xs: 3, lg: 4 } }}>
            <Outlet />
          </Box>
        </Box>
      </Box>
    </Box>
  )
}

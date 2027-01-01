import {
  Building2,
  CalendarCheck2,
  ChevronRight,
  ClipboardList,
  ClipboardCheck,
  Fingerprint,
  LayoutDashboard,
  MapPin,
  NotebookPen,
  Banknote,
  UserCog,
  Users,
  Settings2,
} from 'lucide-react'
import { Box, Collapse, List, ListItemButton, ListItemIcon, ListItemText, Tooltip, Typography, useMediaQuery } from '@mui/material'
import { useState } from 'react'
import { NavLink, matchPath, useLocation } from 'react-router-dom'

// Departments and Designations live under the Employees group. Attendance Permission keeps its existing route.
const navItems = [
  { label: 'Dashboard', path: '/dashboard', icon: LayoutDashboard },
  {
    label: 'Employees',
    icon: Users,
    children: [
      { label: 'Employees', path: '/employees' },
      { label: 'Departments', path: '/departments' },
      { label: 'Designations', path: '/designations' },
    ],
  },
  {
    label: 'Attendance', icon: CalendarCheck2,
    children: [
      { label: 'Attendance', path: '/attendance' },
      { label: 'Shifts', path: '/shifts', permission: 'shifts.view_shift' },
      { label: 'Shift Assignments', path: '/shift-assignments', permission: 'shifts.view_shift' },
      { label: 'Attendance Permission', path: '/permissions' },
      { label: 'Attendance Rules', path: '/attendance-rules', permission: 'attendance.view_attendancepolicy' },
    ],
  },
  {
    label: 'Payroll', icon: Banknote,
    children: [
      { label: 'Payroll Processing', path: '/payroll/processing', permission: 'payroll.view_payrollrun' },
      { label: 'Payroll Groups', path: '/payroll/groups', permission: 'payroll.view_payrollgroup' },
      { label: 'Bulk Attendance Adjustments', path: '/payroll/bulk-attendance-adjustments', permission: 'employees.view_employee' },
    ],
  },
  { label: 'Leaves', path: '/leaves', icon: NotebookPen },
  { label: 'Approval Requests', path: '/approval-requests', icon: ClipboardCheck, permission: 'employees.view_employee' },
  { label: 'Companies', path: '/companies', icon: Building2, platformSuperadminOnly: true },
  { label: 'Branches', path: '/branches', icon: MapPin },
  {
    label: 'Biometric ',
    icon: Fingerprint,
    children: [
      { label: 'Device Management', path: '/devices' },
      { label: 'Fingerprint Enrollment', path: '/fingerprint-enrollment' },
    ],
  },
  {
    label: 'Reports',
    icon: ClipboardList,
    children: [
      { label: 'Attendance Master', path: '/reports/attendance-master' },
      { label: 'Daily Punch Report', path: '/reports/daily-punch-report' },
      { label: 'Shift Wise Report', path: '/reports/shift-wise-report' },
      { label: 'Working Hours Report', path: '/reports/working-hours' },
      { label: 'Muster Report', path: '/reports/muster-report' },
      { label: 'Branch Wise Punch Report', path: '/reports/branch-wise-punch' },
      { label: 'Leave Taken Report', path: '/reports/leave-taken' },
    ],
  },
  { label: 'Admin Users', path: '/admin-users', icon: UserCog, superadminOnly: true },
  { label: 'Settings', icon: Settings2, children: [
    { label: 'Payroll & Payslips', children: [
      { label: 'Payroll Management', path: '/payroll/management' },
    ] },
  ] },
]

const isPathActive = (path, pathname) => Boolean(matchPath({ path, end: false }, pathname))

const MOTION_MS = 180

// Brand gradient used by the primary buttons (e.g. Add Employee), with white text and icon.
const filledSx = {
  background: (theme) => theme.palette.lyra.primaryGradient,
  color: 'common.white',
  '& .MuiListItemIcon-root': { color: 'common.white' },
}

// Width of the strip at the right edge of the menu that reveals the scrollbar.
const SCROLLBAR_ZONE_PX = 14

const navButtonSx = (collapsed) => ({
  position: 'relative',
  minHeight: '2.5rem',
  borderRadius: 1,
  mb: 0.5,
  // Identical side padding in both states plus a centered icon in the rail keeps every icon on the same
  // x position when the sidebar is toggled (icon centre = 12px padding + 18px half of the 36px icon box).
  px: 1.5,
  justifyContent: collapsed ? 'center' : 'flex-start',
  color: 'text.secondary',
  transition: 'background-color 150ms ease, color 150ms ease, box-shadow 150ms ease',
  '& .MuiListItemIcon-root': { color: 'text.secondary', transition: 'color 150ms ease' },
  '& .MuiListItemText-root': { ml: 0.5 },
  '& .MuiListItemText-primary': { fontSize: '0.875rem', fontWeight: 500, lineHeight: 1.4286, letterSpacing: 0 },
  // Selected item: filled with the brand gradient. Hovered item: light highlight.
  '&.active': { ...filledSx, '& .MuiListItemText-primary': { fontWeight: 600 } },
  '&:hover': { bgcolor: 'action.hover', color: 'text.primary', '& .MuiListItemIcon-root': { color: 'text.primary' } },
  '&.active:hover': { ...filledSx, boxShadow: 'inset 0 0 0 100vmax rgba(0, 0, 0, 0.22)' },
  '&.active:hover .MuiListItemIcon-root': { color: 'common.white' },
  '&:active:not(.active)': { bgcolor: 'action.selected' },
  '&:focus-visible': { outline: '2px solid', outlineColor: 'info.main', outlineOffset: -2 },
})

// Sub-menu rows: the selected page is shown with brand-blue text only, because its parent group carries the fill.
const childButtonSx = {
  ...navButtonSx(false),
  minHeight: '2.25rem',
  mb: 0,
  px: 1.5,
  '& .MuiListItemText-root': { ml: 0 },
  '& .MuiListItemText-primary': { fontSize: '0.8125rem', fontWeight: 500 },
  '&.active': { background: 'transparent', color: 'info.main' },
  '&.active:hover': { bgcolor: 'action.hover', color: 'info.main' },
  '&.active .MuiListItemText-primary': { fontWeight: 600 },
  '&.active:before': { display: 'none' },
}

// Vertical tree connector for the sub-menu: each row draws its share of the trunk plus a short horizontal branch,
// and the last row stops the trunk at its branch so the tree ends in an elbow.
const treeRowSx = (isLast) => ({
  position: 'relative',
  pl: 2.25,
  py: 0.25,
  '&:before': { content: '""', position: 'absolute', left: 0, top: 0, bottom: isLast ? '50%' : 0, width: 0, borderLeft: '1px solid', borderColor: 'divider' },
  '&:after': { content: '""', position: 'absolute', left: 0, top: '50%', width: 12, height: 0, borderTop: '1px solid', borderColor: 'divider', transition: 'border-color 150ms ease' },
  '&:has(.active):after': { borderColor: 'info.main' },
})

export function Sidebar({ collapsed, onToggle, onNavigate, belowHeader = false }) {
  const { pathname } = useLocation()
  const reduceMotion = useMediaQuery('(prefers-reduced-motion: reduce)')
  const motionMs = reduceMotion ? 0 : MOTION_MS
  let user = null
  try {
    user = JSON.parse(localStorage.getItem('lyrapulse_admin_user') || sessionStorage.getItem('lyrapulse_admin_user') || 'null')
  } catch {
    user = null
  }

  const canSee = ({ superadminOnly, platformSuperadminOnly, path }) => {
    if (platformSuperadminOnly) return user?.is_global === true
    if (superadminOnly) return user?.role === 'SUPERADMIN'
    if (path === '/attendance-rules') return user?.role === 'SUPERADMIN' || user?.permissions?.includes('*') || user?.permissions?.includes('attendance.view_attendancepolicy')
    if (path === '/employees') return user?.role === 'SUPERADMIN' || user?.permissions?.includes('employees.view_employee')
    if (path === '/attendance') return user?.role === 'SUPERADMIN' || user?.permissions?.includes('employees.view_employee')
    if (path === '/approval-requests') return user?.role === 'SUPERADMIN' || user?.permissions?.includes('employees.view_employee')
    if (path === '/payroll/groups') return user?.role === 'SUPERADMIN' || user?.permissions?.includes('*') || user?.permissions?.includes('payroll.view_payrollgroup')
    if (path === '/payroll/bulk-attendance-adjustments') return user?.role === 'SUPERADMIN' || user?.permissions?.includes('employees.view_employee')
    if (path === '/permissions') return user?.role === 'SUPERADMIN' || user?.role === 'ADMIN'
    if (path === '/shifts' || path === '/shift-assignments') return user?.role === 'SUPERADMIN' || user?.permissions?.includes('shifts.view_shift')
    if (path === '/branches') return user?.role === 'SUPERADMIN' || user?.role === 'ADMIN'
    return user?.role === 'SUPERADMIN'
  }

  const filterChildren = (children) => children.map((child) => child.children
    ? { ...child, children: filterChildren(child.children) }
    : child).filter((child) => child.children ? child.children.length > 0 : canSee(child))
  const visibleItems = navItems
    .map((item) => (item.children ? { ...item, children: filterChildren(item.children) } : item))
    .filter((item) => (item.children ? item.children.length > 0 : canSee(item)))

  // Open groups are tracked by label. A group is always open when one of its children is the current route
  // (direct URL, refresh, or navigating between its children).
  const activeGroups = visibleItems.filter((item) => item.children?.some((child) => child.children
    ? child.children.some((leaf) => isPathActive(leaf.path, pathname))
    : isPathActive(child.path, pathname))).map((item) => item.label)
  const activeGroupsKey = activeGroups.join('|')
  const openActiveGroups = (current) => {
    const next = { ...current }
    activeGroups.forEach((label) => { next[label] = true })
    return next
  }
  const [openGroups, setOpenGroups] = useState(() => openActiveGroups({}))
  const [isHovered, setIsHovered] = useState(false)
  const visuallyCollapsed = collapsed && !isHovered
  const [syncedKey, setSyncedKey] = useState(activeGroupsKey)
  const [showScrollbar, setShowScrollbar] = useState(false)

  // The scrollbar appears only while the pointer is over it, not while it is elsewhere in the sidebar.
  const trackScrollbar = (event) => {
    if (event.buttons === 1) return // keep it as it is while the thumb is being dragged
    const { right } = event.currentTarget.getBoundingClientRect()
    setShowScrollbar(event.clientX >= right - SCROLLBAR_ZONE_PX)
  }

  // When the route moves into a group (e.g. browser back/forward), open it. Adjusted during render, not in an effect.
  if (syncedKey !== activeGroupsKey) {
    setSyncedKey(activeGroupsKey)
    setOpenGroups(openActiveGroups)
  }

  const toggleGroup = (label) => {
    if (visuallyCollapsed) {
      // No room for a submenu in the icon-only rail: expand the sidebar and reveal the group instead.
      setOpenGroups((current) => ({ ...current, [label]: true }))
      onToggle?.()
      return
    }
    setOpenGroups((current) => ({ ...current, [label]: !current[label] }))
  }

  return (
    <Box
      component="nav"
      aria-label="Main navigation"
      onMouseEnter={() => { if (collapsed) setIsHovered(true) }}
      onMouseLeave={() => setIsHovered(false)}
      sx={{
        // Inside the mobile drawer (which is slightly wider than 264px) the expanded sidebar fills it, so no dark strip shows beside the light surface.
        width: visuallyCollapsed ? '5rem' : { xs: '100%', md: '16.5rem' },
        height: belowHeader ? 'calc(100vh - 4.25rem)' : '100vh',
        position: belowHeader ? 'fixed' : 'sticky',
        top: belowHeader ? '4.25rem' : 0,
        left: belowHeader ? 0 : undefined,
        zIndex: isHovered && collapsed ? 1200 : 'auto',
        // Only the navigation list scrolls, and the rail stays inside the space below the global header.
        overflow: 'hidden',
        transition: reduceMotion ? 'none' : `width ${MOTION_MS}ms ease`,
        bgcolor: 'background.paper',
        color: 'text.primary',
        fontFamily: (theme) => theme.typography.fontFamily,
        borderRight: 1,
        borderColor: 'divider',
        display: 'flex',
        flexDirection: 'column',
      }}
    >
      <List
        component="div"
        onMouseMove={trackScrollbar}
        onMouseLeave={() => setShowScrollbar(false)}
        sx={{
          px: 1.25,
          py: 2,
          flex: 1,
          minHeight: 0,
          overflowY: 'auto',
          overflowX: 'hidden',
          scrollbarWidth: 'thin',
          scrollbarColor: (theme) => `${showScrollbar ? theme.palette.text.disabled : 'transparent'} transparent`,
        }}
      >
        {visibleItems.map((item) => {
          const { label, icon: Icon } = item

          if (item.children) {
            const groupId = `nav-group-${label.toLowerCase().replace(/\s+/g, '-')}`
            const expanded = Boolean(openGroups[label]) && !visuallyCollapsed
            const childActive = activeGroups.includes(label)

            const parent = (
              <ListItemButton
                onClick={() => toggleGroup(label)}
                aria-expanded={expanded}
                aria-controls={expanded ? groupId : undefined}
                aria-label={visuallyCollapsed ? label : undefined}
                sx={{
                  ...navButtonSx(visuallyCollapsed),
                  // Parent of the current page: filled with the brand gradient.
                  ...(childActive ? { ...filledSx, '&:hover': { ...filledSx, boxShadow: 'inset 0 0 0 100vmax rgba(0, 0, 0, 0.22)' }, '& .MuiListItemText-primary': { fontWeight: 600 } } : null),
                }}
              >
                <ListItemIcon sx={{ color: 'inherit', minWidth: visuallyCollapsed ? 0 : 36, justifyContent: 'center' }}>
                  <Icon size={20} aria-hidden="true" />
                </ListItemIcon>
                {!visuallyCollapsed ? (
                  <>
                    <ListItemText primary={label} primaryTypographyProps={{ variant: 'body2', noWrap: true }} />
                    <ChevronRight size={16} aria-hidden="true" style={{ flexShrink: 0, transform: expanded ? 'rotate(90deg)' : 'none', color: 'inherit', transition: reduceMotion ? 'none' : `transform ${MOTION_MS}ms ease` }} />
                  </>
                ) : null}
              </ListItemButton>
            )

            return (
              <Box key={label}>
                {visuallyCollapsed ? <Tooltip title={label} placement="right">{parent}</Tooltip> : parent}
                {!visuallyCollapsed ? (
                  <Collapse in={expanded} timeout={motionMs} unmountOnExit id={groupId}>
                    <Box sx={{ ml: '29px', mt: 0.25, mb: 1 }}>
                      {item.children.map((child, index) => (
                        <Box key={child.path || child.label} sx={treeRowSx(index === item.children.length - 1)}>
                          {child.children ? (
                            <>
                              <Typography variant="caption" color="text.secondary" sx={{ display: 'block', pl: 1.5, pt: 1, pb: 0.5, fontWeight: 700 }}>{child.label}</Typography>
                              {child.children.map((leaf, leafIndex) => (
                                <Box key={leaf.path} sx={{ ...treeRowSx(leafIndex === child.children.length - 1), ml: 1.5 }}>
                                  <ListItemButton component={NavLink} to={leaf.path} onClick={onNavigate} sx={childButtonSx}>
                                    <ListItemText primary={leaf.label} primaryTypographyProps={{ variant: 'body2', noWrap: true }} />
                                  </ListItemButton>
                                </Box>
                              ))}
                            </>
                          ) : (
                            <ListItemButton component={NavLink} to={child.path} onClick={onNavigate} sx={childButtonSx}>
                              <ListItemText primary={child.label} primaryTypographyProps={{ variant: 'body2', noWrap: true }} />
                            </ListItemButton>
                          )}
                        </Box>
                      ))}
                    </Box>
                  </Collapse>
                ) : null}
              </Box>
            )
          }

          const { path } = item
          const link = (
            <ListItemButton
              key={path}
              component={NavLink}
              to={path}
              onClick={onNavigate}
              aria-label={visuallyCollapsed ? label : undefined}
              sx={navButtonSx(visuallyCollapsed)}
            >
              <ListItemIcon sx={{ color: 'inherit', minWidth: visuallyCollapsed ? 0 : 36, justifyContent: 'center' }}>
                <Icon size={20} aria-hidden="true" />
              </ListItemIcon>
              {!visuallyCollapsed ? <ListItemText primary={label} primaryTypographyProps={{ variant: 'body2', noWrap: true }} /> : null}
            </ListItemButton>
          )

          return visuallyCollapsed ? <Tooltip key={path} title={label} placement="right">{link}</Tooltip> : link
        })}
      </List>
    </Box>
  )
}
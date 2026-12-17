import { Navigate } from 'react-router-dom'
import { LoginPage } from '../../features/auth/pages/LoginPage'
import { DashboardPage } from '../../features/dashboard/pages/DashboardPage'
import { AttendancePage } from '../../features/attendance/pages/AttendancePage'
import { EmployeesPage } from '../../features/employees/pages/EmployeesPage'
import { ROUTES } from '../../constants/routes'
import { ProtectedRoute } from './ProtectedRoute'
import { AdminLayout } from '../../components/layout/AdminLayout'
import { AdminUsersPage } from '../../features/adminUsers/pages/AdminUsersPage'
import { SuperAdminRoute } from './SuperAdminRoute'
import { DevicesPage } from '../../features/devices/pages/DevicesPage'
import { FingerprintEnrollmentPage } from '../../features/devices/pages/FingerprintEnrollmentPage'
import { AttendancePermissionsPage } from '../../features/attendancePermissions/pages/AttendancePermissionsPage'
import { DepartmentsPage } from '../../features/departments/pages/DepartmentsPage'
import { DesignationsPage } from '../../features/designations/pages/DesignationsPage'
import { ShiftsPage } from '../../features/shifts/pages/ShiftsPage'
import { ShiftAssignmentsPage } from '../../features/shifts/pages/ShiftAssignmentsPage'
import AttendanceMasterPage from '../../features/reports/pages/AttendanceMasterPage'
import DailyPunchReportPage from '../../features/reports/pages/DailyPunchReportPage'
import ShiftWiseReportPage from '../../features/reports/pages/ShiftWiseReportPage'
import WorkingHoursReportPage from '../../features/reports/pages/WorkingHoursReportPage'
import MusterReportPage from '../../features/reports/pages/MusterReportPage'
import BranchWisePunchReportPage from '../../features/reports/pages/BranchWisePunchReportPage'
import LeaveTakenReportPage from '../../features/reports/pages/LeaveTakenReportPage'
import { BulkAttendanceAdjustmentsPage } from '../../features/payroll/pages/BulkAttendanceAdjustmentsPage'
import { PayrollManagementSettingsPage } from '../../features/payroll/pages/PayrollManagementSettingsPage'
import { PayrollGroupsPage } from '../../features/payroll/pages/PayrollGroupsPage'
import { PayrollProcessingPage } from '../../features/payroll/pages/PayrollProcessingPage'
import { CompaniesPage } from '../../features/companies/pages/CompaniesPage'
import { BranchesPage } from '../../features/branches/pages/BranchesPage'
import { PermissionRoute } from './PermissionRoute'
import { ApprovalRequestsPage } from '../../features/approvalRequests/pages/ApprovalRequestsPage'
import { AttendanceRulesPage } from '../../features/attendanceRules/pages/AttendanceRulesPage'

export const routes = [
  {
    path: ROUTES.login,
    element: <LoginPage />,
  },
  {
    path: '/',
    element: <ProtectedRoute />,
    children: [
      {
        element: <AdminLayout />,
        children: [
          {
            index: true,
            element: <Navigate to={ROUTES.dashboard} replace />,
          },
          {
            path: ROUTES.dashboard,
            element: <DashboardPage />,
          },
          {
            path: ROUTES.employees,
            element: <EmployeesPage />,
          },
          {
            path: ROUTES.attendance,
            element: <AttendancePage />,
          },
          { path: ROUTES.attendanceRules, element: <PermissionRoute permission="attendance.view_attendancepolicy"><AttendanceRulesPage /></PermissionRoute> },
          { path: ROUTES.bulkAttendanceAdjustments, element: <BulkAttendanceAdjustmentsPage /> },
          { path: ROUTES.payrollManagement, element: <PayrollManagementSettingsPage /> },
          { path: ROUTES.payrollGroups, element: <PermissionRoute permission="payroll.view_payrollgroup"><PayrollGroupsPage /></PermissionRoute> },
          { path: ROUTES.payrollProcessing, element: <PermissionRoute permission="payroll.view_payrollrun"><PayrollProcessingPage /></PermissionRoute> },
          { path: ROUTES.approvalRequests, element: <PermissionRoute permission="employees.view_employee"><ApprovalRequestsPage /></PermissionRoute> },
          { path: ROUTES.shifts, element: <ShiftsPage /> },
          { path: ROUTES.shiftAssignments, element: <ShiftAssignmentsPage /> },
          {
            path: ROUTES.devices,
            element: <DevicesPage />,
          },
          {
            path: ROUTES.fingerprintEnrollment,
            element: <FingerprintEnrollmentPage />,
          },
          {
            path: ROUTES.permissions,
            element: <AttendancePermissionsPage />,
          },
          {
            path: ROUTES.departments,
            element: <DepartmentsPage />,
          },
          {
            path: ROUTES.designations,
            element: <DesignationsPage />,
          },
          {
            path: ROUTES.adminUsers,
            element: <SuperAdminRoute><AdminUsersPage /></SuperAdminRoute>,
          },
          {
            path: ROUTES.companies,
            element: <PermissionRoute globalOnly><CompaniesPage /></PermissionRoute>,
          },
          {
            path: ROUTES.branches,
            element: <PermissionRoute roles={['SUPERADMIN', 'ADMIN']}><BranchesPage /></PermissionRoute>,
          },
          { path: ROUTES.reports, element: <Navigate to="/reports/attendance-master" replace /> },
          { path: '/reports/attendance-master', element: <AttendanceMasterPage /> },
          { path: '/reports/daily-punch-report', element: <DailyPunchReportPage /> },
          { path: '/reports/shift-wise-report', element: <ShiftWiseReportPage /> },
          { path: '/reports/working-hours', element: <WorkingHoursReportPage /> },
          { path: '/reports/muster-report', element: <MusterReportPage /> },
          { path: '/reports/branch-wise-punch', element: <BranchWisePunchReportPage /> },
          { path: '/reports/leave-taken', element: <LeaveTakenReportPage /> },
          ...[
            ROUTES.leaves,
          ].map((path) => ({
            path,
            element: <Navigate to={ROUTES.dashboard} replace />,
          })),
          {
            path: '*',
            element: <Navigate to={ROUTES.dashboard} replace />,
          },
        ],
      },
    ],
  },
]

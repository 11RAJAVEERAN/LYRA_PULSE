import { useCallback, useEffect, useState } from 'react'
import {
  Accordion, AccordionDetails, AccordionSummary, Alert, Avatar, Box, Button, CircularProgress, Drawer, IconButton, Typography,
} from '@mui/material'
import { ChevronDown, FileText, X } from 'lucide-react'
import { StatusChip } from '../../../components/common/StatusChip'
import { attendancePermissionsApi } from '../../attendancePermissions/api/attendancePermissionsApi'
import { employeesApi } from '../api/employeesApi'
import { formatDate, fullName } from '../employeeColumns'
import { headCellSx } from './ColumnHeader'
import { mapBackendErrors } from '../employeeFormModel'

// Read-only counterpart of EmployeeDetailsPanel (Add/Edit). It only ever reads: no form, no inputs, no save.
const DASH = '-'
const cardSx = { border: '1px solid', borderColor: 'divider', borderRadius: 1.5, bgcolor: 'background.paper', color: 'text.primary', overflow: 'hidden' }
const DEFAULT_EXPANDED = ['basic', 'employment']
const SALARY_TYPES = { MONTHLY: 'Monthly', HOURLY: 'Hourly', COMPLIANCE: 'Compliance' }

const DOCUMENTS = [
  ['AADHAAR', 'FRONT', 'Aadhar Card (Front)'],
  ['AADHAAR', 'BACK', 'Aadhar Card (Back)'],
  ['DRIVING_LICENCE', 'FRONT', 'Driving Licence (Front)'],
  ['DRIVING_LICENCE', 'BACK', 'Driving Licence (Back)'],
  ['PAN', 'SINGLE', 'Pan Card'],
  ['PHOTO', 'SINGLE', 'Passport Size Photo'],
]

const PERMISSIONS = [
  ['mobile_gps_attendance_enabled', 'Mobile Attendance'],
  ['location_attendance_enabled', 'Location Verification'],
  ['photo_attendance_enabled', 'Photo Attendance'],
  ['biometric_attendance_enabled', 'Fingerprint Attendance'],
]

const text = (value) => (value == null || String(value).trim() === '' ? DASH : String(value))
const date = (value) => (value ? formatDate(value) : DASH)
const phone = (value) => (value ? `+91 ${String(value).replace(/^\+91/, '')}` : DASH)
const yesNo = (value) => (value == null ? DASH : value ? 'Yes' : 'No')
const money = (value) => (value == null || value === '' ? DASH : new Intl.NumberFormat('en-IN', { style: 'currency', currency: 'INR' }).format(Number(value)))

// Name of a related record; keeps the id visible if the record is missing from the loaded options.
const nameOf = (map, id) => (id == null || id === '' ? DASH : map.get(String(id)) ?? `#${id}`)
const byId = (items) => new Map((items ?? []).map((item) => [String(item.id), item.name]))

function Fields({ items }) {
  return (
    <Box component="dl" sx={{ display: 'grid', gridTemplateColumns: { xs: '1fr', sm: 'repeat(2, minmax(0, 1fr))' }, columnGap: 3, rowGap: 2, m: 0, px: 2, py: 2 }}>
      {items.map(([label, value, wide]) => (
        <Box key={label} sx={{ minWidth: 0, gridColumn: wide ? '1 / -1' : 'auto' }}>
          <Typography component="dt" sx={{ fontSize: headCellSx.fontSize, fontWeight: headCellSx.fontWeight, color: 'text.secondary', mb: 0.25 }}>{label}</Typography>
          <Typography component="dd" variant="body2" sx={{ m: 0, color: 'text.primary', overflowWrap: 'anywhere', whiteSpace: 'pre-line' }}>{value}</Typography>
        </Box>
      ))}
    </Box>
  )
}

function Note({ children }) {
  return <Alert severity="info" sx={{ m: 2 }}>{children}</Alert>
}

export function EmployeeProfileDrawer({ open, employeeId, ctx, onClose }) {
  const [data, setData] = useState(null)
  const [loading, setLoading] = useState(true)
  const [loadError, setLoadError] = useState('')
  const [expanded, setExpanded] = useState(DEFAULT_EXPANDED)
  const [photoUrl, setPhotoUrl] = useState('')
  const [documentError, setDocumentError] = useState('')

  const load = useCallback(async () => {
    setLoading(true)
    setLoadError('')
    try {
      // The employee and the access flags are required. The lookup lists only supply display names,
      // so a failure there must not hide the profile.
      const [employee, access] = await Promise.all([employeesApi.get(employeeId), employeesApi.formAccess()])
      const [types, groups, permissions] = await Promise.allSettled([
        employeesApi.employeeTypes(),
        employeesApi.payrollGroups(),
        access.can_edit_attendance_permissions ? attendancePermissionsApi.get(employeeId) : Promise.resolve(null),
      ])
      setData({
        employee,
        access,
        types: byId(types.value),
        groups: byId(groups.value),
        permissions: permissions.value ?? null,
        permissionsFailed: permissions.status === 'rejected',
      })
    } catch (error) {
      setLoadError(mapBackendErrors(error).general || 'Unable to load this employee.')
    }
    setLoading(false)
  }, [employeeId])

  useEffect(() => {
    if (open) load()
  }, [open, load])

  const employee = data?.employee
  const canViewSensitive = Boolean(data?.access.can_view_sensitive || data?.access.can_change_sensitive)
  const documents = employee?.documents ?? []
  const photo = documents.find((doc) => doc.doc_type === 'PHOTO' && !String(doc.content_type).includes('pdf'))
  const photoId = photo?.id

  // The passport photo sits behind an authenticated download, so it is fetched as a blob.
  useEffect(() => {
    if (!photoId) return undefined
    let url = ''
    let cancelled = false
    employeesApi.fetchDocumentBlob(employeeId, photoId)
      .then((blob) => {
        if (cancelled) return
        url = URL.createObjectURL(blob)
        setPhotoUrl(url)
      })
      .catch(() => {}) // the initials avatar stays
    return () => {
      cancelled = true
      if (url) URL.revokeObjectURL(url)
      setPhotoUrl('')
    }
  }, [employeeId, photoId])

  const viewDocument = async (doc) => {
    setDocumentError('')
    try {
      const blob = await employeesApi.fetchDocumentBlob(employeeId, doc.id)
      const url = URL.createObjectURL(blob)
      window.open(url, '_blank', 'noopener')
      setTimeout(() => URL.revokeObjectURL(url), 60000)
    } catch (error) {
      setDocumentError(mapBackendErrors(error).general || 'Unable to open the document.')
    }
  }

  const toggle = (id) => setExpanded((current) => (current.includes(id) ? current.filter((item) => item !== id) : [...current, id]))

  const sensitiveNote = <Note>You do not have permission to view this information.</Note>

  const sections = () => {
    const name = fullName(employee)
    return [
      ['basic', 'Basic Details', <Fields items={[
        ['Employee Code', text(employee.employee_code)],
        ['Employee Name', text(name)],
        ['Display Name', text(employee.display_name)],
        ['Mobile Number', phone(employee.phone_number)],
        ['Email', text(employee.email), true],
        ['Address', text(employee.address), true],
      ]} />],
      ['employment', 'Employment Information', <Fields items={[
        ['Company', text(employee.organization_name)],
        ['Master Branch', nameOf(ctx.branches, employee.branch)],
        ['Department', nameOf(ctx.departments, employee.department)],
        ['Designation', nameOf(ctx.designations, employee.designation)],
        ['Employee Type', nameOf(data.types, employee.employee_type)],
        ['Door Lock Permission', yesNo(employee.door_lock_permission)],
        ['Date of Joining', date(employee.joining_date)],
        ['Date of Relieving', date(employee.relieving_date)],
        ['Provident Fund (PF)', text(employee.pf_number)],
        ['Universal Account Number (UAN)', text(employee.uan_number)],
        ['ESIC IP Number', text(employee.esic_number), true],
      ]} />],
      ['salary', 'Salary Details', canViewSensitive ? <Fields items={[
        ['Salary Type', text(SALARY_TYPES[employee.salary_type] ?? employee.salary_type)],
        ['Monthly Salary', money(employee.monthly_salary)],
        ['Payroll Group', nameOf(data.groups, employee.payroll_group)],
      ]} /> : sensitiveNote],
      ['bank', 'Bank Details', canViewSensitive ? <Fields items={[
        ['Bank Name', text(employee.bank_name)],
        ['Branch Name', text(employee.bank_branch_name)],
        ['Account No', text(employee.bank_account_number_masked)],
        ['IFSC Code', text(employee.bank_ifsc_code)],
      ]} /> : sensitiveNote],
      ['legal', 'Legal Documents', canViewSensitive ? (
        <Box sx={{ px: 2, py: 1 }}>
          {documentError ? <Alert severity="error" sx={{ my: 1 }}>{documentError}</Alert> : null}
          {DOCUMENTS.map(([docType, side, label], index) => {
            const doc = documents.find((item) => item.doc_type === docType && item.side === side)
            return (
              <Box key={label} sx={{ display: 'flex', alignItems: 'center', gap: 1.5, py: 1.25, borderTop: index ? '1px solid' : 0, borderColor: 'divider' }}>
                <Box sx={{ color: doc ? 'info.main' : 'text.disabled', display: 'flex' }}><FileText size={18} aria-hidden="true" /></Box>
                <Box sx={{ minWidth: 0, flex: 1 }}>
                  <Typography variant="caption" color="text.secondary" sx={{ display: 'block' }}>{label}</Typography>
                  <Typography variant="body2" sx={{ fontWeight: 600, overflowWrap: 'anywhere' }}>{doc ? doc.original_name : DASH}</Typography>
                </Box>
                {doc ? <Button size="small" onClick={() => viewDocument(doc)} aria-label={`View ${label}`}>View</Button> : null}
              </Box>
            )
          })}
        </Box>
      ) : sensitiveNote],
      ['emergency', 'Emergency Contact Information', <Fields items={[
        ['Contact Person Name', text(employee.emergency_contact_name)],
        ['Relation with the Contact', text(employee.emergency_contact_relation)],
        ['Contact Number', phone(employee.emergency_contact_number)],
        ['Address', text(employee.emergency_contact_address), true],
      ]} />],
      ['personal', 'Personal Information', <Fields items={[['Date of Birth', date(employee.date_of_birth)]]} />],
      ['attendance', 'Attendance Permissions', data.permissionsFailed ? (
        <Note>Attendance permissions could not be loaded.</Note>
      ) : data.permissions ? (
        <Fields items={PERMISSIONS.map(([field, label]) => [label, <StatusChip key={field} label={data.permissions[field] ? 'Enabled' : 'Disabled'} color={data.permissions[field] ? 'success' : 'default'} />])} />
      ) : (
        <Note>Attendance permissions are visible to Super Admin and Admin users.</Note>
      )],
    ]
  }

  const name = employee ? fullName(employee) : ''
  const role = employee
    ? [ctx.designations.get(String(employee.designation)), ctx.departments.get(String(employee.department))].filter(Boolean).join(' · ')
    : ''

  return (
    <Drawer anchor="right" open={open} onClose={onClose} slotProps={{ paper: { sx: { width: { xs: '100%', sm: '37.5rem', lg: '42.5rem' }, maxWidth: '100%', bgcolor: 'background.paper', color: 'text.primary' } }, backdrop: { sx: { backgroundColor: 'rgba(15, 23, 42, 0.32)' } } }}>
      <Box sx={{ display: 'flex', flexDirection: 'column', height: '100%', minHeight: 0 }}>
        <Box sx={{ px: 3, py: 1.75, display: 'flex', alignItems: 'center', justifyContent: 'space-between', gap: 2, borderBottom: '1px solid', borderColor: 'divider' }}>
          <Typography variant="h4" component="h2" sx={{ color: 'primary.main' }}>Employee Details</Typography>
          <IconButton aria-label="Close" onClick={onClose} size="small" sx={{ color: 'text.secondary' }}><X size={20} /></IconButton>
        </Box>

        <Box sx={{ flex: 1, minHeight: 0, overflowY: 'auto', overflowX: 'hidden', bgcolor: 'background.default', p: 2, display: 'flex', flexDirection: 'column', gap: 2, '& > *': { flexShrink: 0 } }}>
          {loading ? (
            <Box sx={{ py: 6, display: 'flex', justifyContent: 'center' }}><CircularProgress size={26} aria-label="Loading" /></Box>
          ) : loadError ? (
            <Alert severity="error" sx={{ m: 3 }} action={<Button color="inherit" size="small" onClick={load}>Retry</Button>}>{loadError}</Alert>
          ) : data ? (
            <>
              <Box sx={{ ...cardSx, display: 'flex', alignItems: 'center', gap: 2, p: 2 }}>
                <Avatar src={photoUrl || undefined} alt={name} sx={{ width: '4.5rem', height: '4.5rem', fontSize: '1.5rem', bgcolor: 'info.light', color: 'primary.main' }}>
                  {name.trim().charAt(0).toUpperCase()}
                </Avatar>
                <Box sx={{ minWidth: 0, flex: 1 }}>
                  <Typography variant="h6" component="h3" sx={{ color: 'text.primary', overflowWrap: 'anywhere' }}>{text(name)}</Typography>
                  <Typography variant="caption" sx={{ display: 'block', color: 'text.secondary', fontVariantNumeric: 'tabular-nums' }}>{text(employee.employee_code)}</Typography>
                  <Typography variant="body2">{text(role)}</Typography>
                </Box>
                <StatusChip label={employee.is_active ? 'Active' : 'Inactive'} />
              </Box>

              {sections().map(([id, title, body]) => (
                <Accordion key={id} expanded={expanded.includes(id)} onChange={() => toggle(id)} disableGutters square elevation={0}
                  sx={{ ...cardSx, '&::before': { display: 'none' } }}>
                  <AccordionSummary expandIcon={<ChevronDown size={18} />} id={`view-${id}-header`} aria-controls={`view-${id}-content`}
                    sx={{ px: 2, minHeight: '2.75rem', bgcolor: headCellSx.bgcolor, color: headCellSx.color, '&.Mui-expanded': { minHeight: '2.75rem' }, '& .MuiAccordionSummary-content, & .MuiAccordionSummary-content.Mui-expanded': { my: 1.25 }, '& .MuiAccordionSummary-expandIconWrapper': { color: 'inherit' } }}>
                    <Typography sx={{ fontWeight: headCellSx.fontWeight, fontSize: headCellSx.fontSize }}>{title}</Typography>
                  </AccordionSummary>
                  <AccordionDetails id={`view-${id}-content`} sx={{ p: 0 }}>{body}</AccordionDetails>
                </Accordion>
              ))}
            </>
          ) : null}
        </Box>

        <Box sx={{ flexShrink: 0, px: 3, py: 1.5, display: 'flex', justifyContent: 'flex-end', borderTop: '1px solid', borderColor: 'divider' }}>
          <Button variant="outlined" onClick={onClose}>Close</Button>
        </Box>
      </Box>
    </Drawer>
  )
}
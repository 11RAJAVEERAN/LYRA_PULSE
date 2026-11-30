const SUPPORTED = [
  { code: 'FD', label: 'Mark Full Day' },
  { code: 'HD', label: 'Mark Half Day' },
  { code: 'A', label: 'Mark Absent' },
  { code: 'WO', label: 'Mark Week Off' },
]
const UNSUPPORTED = [
  { label: 'Add Penalty', reason: 'No penalty or payroll rules are configured.' },
  { label: 'Add Working Hours', reason: 'Working hours are calculated from punches; there is no manual hours adjustment rule.' },
  { label: 'Convert To Paid Leave', reason: 'This project has no leave balance or paid-leave backend.' },
]

export function AttendanceQuickActions({ canEdit, busy, onApply }) {
  return (
    <div className="attendance-log-actions">
      {SUPPORTED.map((action) => <button key={action.code} type="button" disabled={!canEdit || busy} onClick={() => {
        if (window.confirm(`${action.label} for this employee on the selected date?`)) onApply(action.code)
      }}>{action.label}</button>)}
      {UNSUPPORTED.map((action) => <button key={action.label} type="button" disabled title={action.reason}>{action.label}</button>)}
    </div>
  )
}

export function AttendanceInsight({ day }) {
  return (
    <div className="attendance-log-insight">
      <div><span>Total Working Time</span><strong>{day?.working_hours_display ?? '—'}</strong></div>
      <div><span>Total Break Time</span><strong>{day?.break_hours_display ?? 'Not available'}</strong></div>
    </div>
  )
}

import { useCallback, useEffect, useMemo, useState } from 'react'
import { X } from 'lucide-react'
import { attendanceApi } from '../../api/attendanceApi'
import { AttendanceInsight } from './AttendanceInsight'
import { AttendanceQuickActions } from './AttendanceQuickActions'
import { AttendanceLogSection, AttendanceTimeline } from './AttendanceTimeline'
import { PunchTimeEditor } from './PunchTimeEditor'

const apiErrorMessage = (error, fallback) => {
  const data = error.response?.data
  if (data?.message && data.message !== 'Request failed') return data.message
  const findMessage = (value) => {
    if (typeof value === 'string') return value
    if (Array.isArray(value)) return value.map(findMessage).find(Boolean)
    if (value && typeof value === 'object') return Object.values(value).map(findMessage).find(Boolean)
    return ''
  }
  return findMessage(data?.errors) || fallback
}

export function AttendanceLogDrawer({ open, context, onClose, onChanged }) {
  const [log, setLog] = useState(null)
  const [selectedDate, setSelectedDate] = useState(context?.date ?? '')
  const [loading, setLoading] = useState(false)
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')
  const [message, setMessage] = useState('')
  const [sections, setSections] = useState({ actions: true, insight: true })
  const startDate = context?.startDate ?? context?.date
  const endDate = context?.endDate ?? context?.date

  const load = useCallback(async (signal) => {
    if (!open || !context?.employeeId || !startDate || !endDate || !selectedDate) return
    setLoading(true)
    setError('')
    try {
      const data = await attendanceApi.attendanceLog({
        employeeId: context.employeeId, branchId: context.branchId || undefined,
        startDate, endDate, selectedDate,
      }, signal)
      if (!signal?.aborted) setLog(data)
    } catch (requestError) {
      if (requestError.name !== 'CanceledError' && !signal?.aborted) setError(apiErrorMessage(requestError, 'Could not load attendance log.'))
    } finally {
      if (!signal?.aborted) setLoading(false)
    }
  }, [context, endDate, open, selectedDate, startDate])

  useEffect(() => {
    if (!open) return undefined
    const controller = new AbortController()
    load(controller.signal)
    return () => controller.abort()
  }, [load, open])

  useEffect(() => {
    if (!open) return
    setSelectedDate(context?.date ?? '')
    setMessage('')
    setError('')
  }, [context?.date, context?.employeeId, open])

  const selectedDay = useMemo(() => log?.dates?.find((item) => item.date === selectedDate), [log, selectedDate])
  const reload = async () => {
    const controller = new AbortController()
    await load(controller.signal)
  }

  const sendPunch = async (session, action, time) => {
    setBusy(true); setError(''); setMessage('')
    try {
      await attendanceApi.updateAttendancePunch(session.id, {
        employee_id: log.employee.id, branch_id: session.branch_id ?? log.branch_id,
        attendance_date: selectedDate, action, time, reason: 'Updated from Attendance Log',
      })
      setMessage('Punch updated successfully.')
      await reload(); onChanged?.()
    } catch (requestError) {
      setError(apiErrorMessage(requestError, 'Punch could not be updated.'))
      throw requestError
    } finally { setBusy(false) }
  }

  const addPunch = async (action, time, punchDate = selectedDate) => {
    setBusy(true); setError(''); setMessage('')
    try {
      await attendanceApi.addAttendancePunch({
        employee_id: log.employee.id, branch_id: log.branch_id,
        attendance_date: punchDate, action, time, reason: 'Added from Attendance Log',
      })
      setMessage('Punch added successfully.')
      await reload(); onChanged?.()
    } catch (requestError) {
      setError(apiErrorMessage(requestError, 'Punch could not be added.'))
      throw requestError
    } finally { setBusy(false) }
  }

  const applyAdjustment = async (code) => {
    setBusy(true); setError(''); setMessage('')
    try {
      const result = await attendanceApi.applyAttendanceAdjustment([{
        employee_id: log.employee.id, attendance_date: selectedDate, code,
        reason: `Attendance Log: ${code}`,
      }])
      setMessage(result?.message || 'Attendance adjustment saved.')
      await reload(); onChanged?.()
    } catch (requestError) {
      setError(apiErrorMessage(requestError, 'Attendance adjustment could not be saved.'))
    } finally { setBusy(false) }
  }

  if (!open) return null
  const employee = log?.employee ?? { id: context?.employeeId, name: context?.employeeName, employee_code: context?.employeeCode }

  return (
    <div className="attendance-log-overlay" role="presentation" onMouseDown={(event) => { if (event.target === event.currentTarget) onClose() }}>
      <aside className="attendance-log-drawer" role="dialog" aria-modal="true" aria-label="Attendance Log">
        <header className="attendance-log-header">
          <div><h2>Attendance Log</h2><p>{employee.employee_code} - {employee.name}</p></div>
          <button type="button" aria-label="Close Attendance Log" onClick={onClose}><X size={20} /></button>
        </header>
        <div className="attendance-log-body">
          {error && <p className="attendance-log-message is-error" role="alert">{error}</p>}
          {message && <p className="attendance-log-message is-success" role="status">{message}</p>}
          {loading && !log ? <p className="attendance-log-empty">Loading attendance history…</p> : log ? (
            <>
              <AttendanceTimeline dates={log.dates ?? []} selectedDate={selectedDate} onSelect={setSelectedDate} renderDay={(day) => (
                <div className="attendance-log-selected-content">
                  {day.adjustment_audit?.length > 0 && <details className="attendance-log-audit attendance-log-adjustment-audit"><summary>Attendance classification history ({day.adjustment_audit.length})</summary>{day.adjustment_audit.map((audit, index) => <p key={`${audit.changed_at}-${index}`}>{audit.previous_code ?? '—'} → {audit.new_code} · {audit.actor}{audit.reason ? ` · ${audit.reason}` : ''}</p>)}</details>}
                  {loading && <p className="attendance-log-loading">Refreshing attendance…</p>}
                  <PunchTimeEditor day={day} editable={Boolean(log.can_edit && day.editable)} busy={busy} onUpdate={sendPunch} onAdd={addPunch} />
                </div>
              )} />
            </>
          ) : null}
        </div>
        <footer className="attendance-log-footer">
          <AttendanceLogSection title="Quick Actions" open={sections.actions} onToggle={() => setSections((current) => ({ ...current, actions: !current.actions }))}>
            <AttendanceQuickActions canEdit={Boolean(log?.can_edit && selectedDay?.editable)} busy={busy} onApply={applyAdjustment} />
          </AttendanceLogSection>
          <AttendanceLogSection title="Insight" open={sections.insight} onToggle={() => setSections((current) => ({ ...current, insight: !current.insight }))}>
            <AttendanceInsight day={selectedDay} />
          </AttendanceLogSection>
        </footer>
      </aside>
      <style>{`
        .attendance-log-overlay{position:fixed;inset:0;z-index:1400;display:flex;justify-content:flex-end;background:rgba(15,23,42,.58)}
        .attendance-log-drawer{display:flex;flex-direction:column;width:min(28.875rem,100vw);height:100%;background:#fff;color:#172554;box-shadow:-8px 0 30px rgba(15,23,42,.18);font-family:inherit}
        .attendance-log-header{display:flex;align-items:flex-start;justify-content:space-between;min-height:4.875rem;padding:1.0625rem 1.25rem;background:#e5f2ff;border-bottom:1px solid #dbeafe}
        .attendance-log-header h2{margin:0;font-size:1.125rem;font-weight:500}.attendance-log-header p{margin:0.25rem 0 0;color:#64748b;font-size:0.8125rem}
        .attendance-log-header button,.attendance-log-punch-row button,.attendance-log-new-punch button,.attendance-log-add-launch button{display:grid;place-items:center;border:1px solid #cbd5e1;border-radius:7px;background:#fff;color:#334155;width:34px;height:2.125rem;cursor:pointer}
        .attendance-log-header button{border:0;background:transparent;color:#64748b}
        .attendance-log-body{flex:1;overflow:auto;padding:0.625rem 1.375rem 1.125rem 1.1875rem}.attendance-log-footer{flex:none;border-top:1px solid #cbd5e1;background:#fff}
        .attendance-log-timeline{position:relative;display:flex;flex-direction:column;gap:0;padding:0 0 0.75rem 0.9375rem}.attendance-log-timeline:before{position:absolute;content:"";left:7px;top:13px;bottom:12px;width:2px;background:#dbeafe}
        .attendance-log-date-group{position:relative}.attendance-log-date{position:relative;display:flex;align-items:center;gap:0.5625rem;min-height:2.125rem;margin:3px 0 0.4375rem;padding:0.25rem 0.5rem;border:0;border-radius:6px;background:transparent;color:#b4d7f2;text-align:left;cursor:pointer}
        .attendance-log-date.is-selected{background:transparent;color:#0784d1;font-weight:650}.attendance-log-date-dot{z-index:1;width:10px;height:0.625rem;margin-left:-15px;border:2px solid #0284c7;border-radius:50%;background:white}.attendance-log-date.is-selected .attendance-log-date-dot{width:14px;height:0.875rem;margin-left:-17px;border:4px solid #0284c7}.attendance-log-classification{margin-left:0.5rem;font-size:0.75rem;color:#0784d1}
        .attendance-log-selected-content{margin-left:0}.attendance-log-punches{padding-left:0}
        .attendance-log-session{padding:0 0 0.5rem 0.4375rem;margin:0 0 0.25rem;border-left:2px solid #dbeafe}.attendance-log-punch-row{position:relative;display:grid;grid-template-columns:1fr minmax(120px,165px) 36px;align-items:center;gap:0.5rem;margin:0.5rem 0}.attendance-log-punch-row:before,.attendance-log-new-punch:before{position:absolute;content:"";left:-15px;top:50%;width:8px;height:0.5rem;transform:translateY(-50%);border:2px solid #dbeafe;border-radius:50%;background:white}
        .attendance-log-punch-row>span{display:flex;align-items:center;gap:0.4375rem;font-size:0.875rem}.attendance-log-in{color:#05a45b}.attendance-log-out{color:#ef2929}.attendance-log-punch-row input,.attendance-log-new-punch input{min-width:0;height:2.25rem;padding:0 0.5625rem;border:1px solid #cbd5e1;border-radius:6px;background:white;color:#172554;font:inherit}.attendance-log-punch-row input:disabled{background:#f8fafc;color:#475569}
        .attendance-log-time-picker{position:relative;min-width:0}.attendance-log-time-trigger{width:100%;height:2.25rem;padding:0 0.5625rem;border:1px solid #cbd5e1;border-radius:6px;background:#fff;color:#172554;text-align:left;font:inherit;cursor:pointer}.attendance-log-time-trigger:disabled{background:#f8fafc;color:#94a3b8;cursor:not-allowed}.attendance-log-time-popover{position:absolute;left:0;top:calc(100% + 3px);z-index:10;display:flex;align-items:center;gap:0.3125rem;padding:0.4375rem;border:1px solid #0284c7;border-radius:6px;background:#eff6ff;box-shadow:0 4px 12px rgba(15,23,42,.16)}.attendance-log-time-popover label{display:flex;flex-direction:column;gap:2px;color:#64748b;font-size:0.5625rem}.attendance-log-time-popover select{height:1.8125rem;padding:0 3px;border:1px solid #bfdbfe;border-radius:3px;background:#fff;color:#172554;font:inherit;font-size:0.75rem}.attendance-log-time-popover label:nth-of-type(2) select{width:44px}.attendance-log-time-popover .attendance-log-time-apply{width:30px;height:1.8125rem;border:1px solid #0284c7;border-radius:4px;background:#0284c7;color:#fff;font-size:1.0625rem;cursor:pointer}
        .attendance-log-menu-wrap{position:relative}.attendance-log-menu{position:absolute;right:0;top:38px;z-index:2;display:flex;flex-direction:column;min-width:150px;padding:0.25rem;background:#fff;border:1px solid #cbd5e1;border-radius:7px;box-shadow:0 6px 18px rgba(15,23,42,.14)}.attendance-log-menu button{padding:0.5rem;border:0;background:#fff;color:#334155;text-align:left;font:inherit;font-size:0.75rem;cursor:pointer}.attendance-log-menu button:disabled{color:#94a3b8;cursor:not-allowed}
        .attendance-log-break{margin:0.5625rem 0 0.625rem 0.8125rem;padding:0.375rem;text-align:center;border-radius:6px;background:#f1f3f5;color:#334155;font-size:0.75rem}.attendance-log-add-launch{display:flex;justify-content:center;margin:0 0 0.5rem 0.4375rem;padding:0 0 0.4375rem;border-bottom:1px solid #dbeafe}.attendance-log-add-launch button{border-color:#0284c7;background:#0284c7;color:#fff}
        .attendance-log-new-punch{position:relative;margin:0.25rem 0 0.75rem;padding:0 0 0.5625rem 0.5rem;border-left:2px solid #dbeafe;border-bottom:1px solid #dbeafe}.attendance-log-new-punch strong{display:block;margin:0 0 0.375rem;font-size:0.8125rem;font-weight:500}.attendance-log-new-punch-fields{display:grid;grid-template-columns:minmax(88px,1fr) minmax(115px,1.3fr) 36px 36px;align-items:center;gap:0.4375rem}.attendance-log-new-punch button.attendance-log-save{border-color:#16a765;color:#16a765}.attendance-log-new-punch button.attendance-log-cancel{border-color:#ef4444;color:#dc2626}
        .attendance-log-section{border-bottom:1px solid #cbd5e1}.attendance-log-section-heading{display:flex;align-items:center;justify-content:space-between;width:100%;padding:0.75rem 1.125rem;border:0;background:#f0f7fc;color:#172554;font:inherit;font-weight:650;text-align:left;cursor:pointer}.attendance-log-section-content{padding:0.75rem 1.125rem}
        .attendance-log-actions{display:flex;flex-wrap:wrap;gap:0.4375rem}.attendance-log-actions button{min-height:2.125rem;padding:0 0.625rem;border:1px solid #cbd5e1;border-radius:6px;background:#fff;color:#172554;font:inherit;font-size:0.8125rem;cursor:pointer}.attendance-log-actions button:disabled{color:#94a3b8;background:#f8fafc;cursor:not-allowed}.attendance-log-insight{display:flex;gap:1.5625rem}.attendance-log-insight div{display:flex;flex-direction:column;gap:3px;font-size:0.8125rem}.attendance-log-insight span{color:#64748b}.attendance-log-insight strong{color:#172554}
        .attendance-log-audit{font-size:0.75rem;color:#475569}.attendance-log-audit p{margin:0.3125rem 0}.attendance-log-empty,.attendance-log-loading{color:#64748b;font-size:0.8125rem;text-align:center}.attendance-log-message{padding:0.5rem 0.625rem;border-radius:6px;font-size:0.8125rem}.attendance-log-message.is-error{background:#fef2f2;color:#991b1b}.attendance-log-message.is-success{background:#f0fdf4;color:#166534}
      `}</style>
    </div>
  )
}

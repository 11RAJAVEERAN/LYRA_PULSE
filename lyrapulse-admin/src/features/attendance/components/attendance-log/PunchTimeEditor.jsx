import { useState } from 'react'
import { LogIn, LogOut, Plus, X, Check } from 'lucide-react'

const localTime = (value) => {
  if (!value) return ''
  const date = new Date(value)
  return `${String(date.getHours()).padStart(2, '0')}:${String(date.getMinutes()).padStart(2, '0')}`
}

const toAmPm = (value) => {
  const match = String(value ?? '').match(/^(\d{1,2}):(\d{2})$/)
  if (!match) return ''
  const hour = Number(match[1])
  const suffix = hour >= 12 ? 'PM' : 'AM'
  return `${String(hour % 12 || 12).padStart(2, '0')}:${match[2]} ${suffix}`
}

const to24Hour = (value) => {
  const match = String(value ?? '').trim().match(/^(\d{1,2}):(\d{2})\s*(AM|PM)$/i)
  if (!match) return ''
  let hour = Number(match[1])
  const minute = Number(match[2])
  if (hour < 1 || hour > 12 || minute > 59) return ''
  const suffix = match[3].toUpperCase()
  hour = (hour % 12) + (suffix === 'PM' ? 12 : 0)
  return `${String(hour).padStart(2, '0')}:${String(minute).padStart(2, '0')}`
}

function TimePicker({ value, onChange, disabled, label }) {
  const [open, setOpen] = useState(false)
  const parse = (text) => {
    const match = String(text ?? '').match(/^(\d{1,2}):(\d{2})\s*(AM|PM)$/i)
    return match ? { hour: String(Number(match[1])), minute: match[2], period: match[3].toUpperCase() } : { hour: '9', minute: '00', period: 'AM' }
  }
  const [parts, setParts] = useState(() => parse(value))
  const selectTime = (key, nextValue) => setParts((current) => ({ ...current, [key]: nextValue }))
  const formatted = `${String(Number(parts.hour)).padStart(2, '0')}:${parts.minute} ${parts.period}`
  return (
    <div className="attendance-log-time-picker">
      <button type="button" className="attendance-log-time-trigger" aria-label={label} aria-expanded={open} disabled={disabled} onClick={() => { setParts(parse(value)); setOpen((current) => !current) }}>{value || 'Select time'}</button>
      {open && <div className="attendance-log-time-popover" role="group" aria-label={`${label} picker`}>
        <label>Hour<select aria-label="Hour" value={parts.hour} onChange={(event) => selectTime('hour', event.target.value)}>{Array.from({ length: 12 }, (_, index) => String(index + 1)).map((hour) => <option key={hour} value={hour}>{hour.padStart(2, '0')}</option>)}</select></label>
        <span>:</span>
        <label>Minute<select aria-label="Minute" value={parts.minute} onChange={(event) => selectTime('minute', event.target.value)}>{Array.from({ length: 60 }, (_, index) => String(index).padStart(2, '0')).map((minute) => <option key={minute}>{minute}</option>)}</select></label>
        <label>AM/PM<select aria-label="AM or PM" value={parts.period} onChange={(event) => selectTime('period', event.target.value)}><option>AM</option><option>PM</option></select></label>
        <button type="button" className="attendance-log-time-apply" onClick={() => { onChange(formatted); setOpen(false) }}>✓</button>
      </div>}
    </div>
  )
}

const breakBetween = (left, right) => {
  if (!left?.check_out_at || !right?.check_in_at) return null
  const seconds = Math.max(0, Math.floor((new Date(right.check_in_at) - new Date(left.check_out_at)) / 1000))
  const hours = Math.floor(seconds / 3600)
  const minutes = Math.floor((seconds % 3600) / 60)
  return `${String(hours).padStart(2, '0')}h ${String(minutes).padStart(2, '0')}m`
}

export function PunchTimeEditor({ day, editable, busy, onUpdate, onAdd }) {
  const [draft, setDraft] = useState({})
  const [openMenu, setOpenMenu] = useState('')
  const [adding, setAdding] = useState(false)
  const [addTime, setAddTime] = useState('')
  const [addDate, setAddDate] = useState(day?.date ?? '')
  if (!day) return <p className="attendance-log-empty">Select a date to view attendance.</p>

  const lastSession = day.sessions?.at(-1)
  const nextAction = lastSession && !lastSession.check_out_at ? 'CHECK_OUT' : 'CHECK_IN'

  const update = (session, action, value) => {
    const key = `${session.id}-${action}`
    const normalized = to24Hour(value)
    if (!normalized || normalized === localTime(action === 'CHECK_IN' ? session.check_in_at : session.check_out_at)) return
    if (!window.confirm(`Save the new ${action === 'CHECK_IN' ? 'In' : 'Out'} punch time?`)) return
    onUpdate(session, action, normalized).then(() => setDraft((current) => ({ ...current, [key]: toAmPm(normalized) }))).catch(() => {})
  }

  return (
    <div className="attendance-log-punches">
      {(day.sessions ?? []).map((session, index) => (
        <div key={session.id} className="attendance-log-session">
          {['CHECK_IN', 'CHECK_OUT'].map((action) => {
            const value = action === 'CHECK_IN' ? session.check_in_at : session.check_out_at
            if (!value) return null
            const key = `${session.id}-${action}`
            const InOutIcon = action === 'CHECK_IN' ? LogIn : LogOut
            return (
              <div key={action} className="attendance-log-punch-row">
                <span className={action === 'CHECK_IN' ? 'attendance-log-in' : 'attendance-log-out'}><InOutIcon size={18} />{action === 'CHECK_IN' ? 'In' : 'Out'}</span>
                <TimePicker label={`${action === 'CHECK_IN' ? 'In' : 'Out'} punch time`} value={draft[key] ?? toAmPm(localTime(value))} disabled={!editable || busy} onChange={(selected) => { setDraft((current) => ({ ...current, [key]: selected })); update(session, action, selected) }} />
                <div className="attendance-log-menu-wrap">
                  <button type="button" aria-label="Punch options" title="Punch options" disabled={!editable || busy} aria-expanded={openMenu === key} onClick={() => setOpenMenu((current) => current === key ? '' : key)}><span aria-hidden="true">•••</span></button>
                  {openMenu === key && <div className="attendance-log-menu"><button type="button" onClick={(event) => { setOpenMenu(''); event.currentTarget.closest('.attendance-log-punch-row')?.querySelector('input')?.focus() }}>Edit punch time</button><button type="button" disabled title="Deleting a punch is unavailable; original device and mobile evidence must be retained.">Delete punch</button></div>}
                </div>
              </div>
            )
          })}
          {index < (day.sessions ?? []).length - 1 && breakBetween(session, day.sessions[index + 1]) && <div className="attendance-log-break">Break Time : {breakBetween(session, day.sessions[index + 1])}</div>}
          {session.audit?.length > 0 && <details className="attendance-log-audit"><summary>Change history ({session.audit.length})</summary>{session.audit.map((audit, auditIndex) => <p key={`${audit.changed_at}-${auditIndex}`}>{audit.operation === 'ADD' ? 'Added' : 'Updated'} {audit.action.replace('_', ' ')}: {audit.previous_at ? new Date(audit.previous_at).toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' }) : '—'} → {new Date(audit.new_at).toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' })} · {audit.actor}</p>)}</details>}
        </div>
      ))}
      {editable && !adding && <div className="attendance-log-add-launch"><button type="button" aria-label="Add punch" title="Add punch" disabled={busy} onClick={() => { setAddDate(day.date); setAddTime(''); setAdding(true) }}><Plus size={19} /></button></div>}
      {editable && adding && <div className="attendance-log-new-punch">
        <strong>New Punch</strong>
        <div className="attendance-log-new-punch-fields">
          <TimePicker label="New punch time" value={addTime} onChange={setAddTime} />
          <input aria-label="New punch date" type="date" value={addDate} min={day.date} max={day.date} onChange={(event) => setAddDate(event.target.value)} />
          <button type="button" className="attendance-log-save" aria-label={`Save ${nextAction === 'CHECK_IN' ? 'In' : 'Out'} punch`} title="Save punch" disabled={busy || !to24Hour(addTime) || !addDate} onClick={() => {
            onAdd(nextAction, to24Hour(addTime), addDate).then(() => { setAdding(false); setAddTime('') }).catch(() => {})
          }}><Check size={19} /></button>
          <button type="button" className="attendance-log-cancel" aria-label="Cancel new punch" title="Cancel" disabled={busy} onClick={() => setAdding(false)}><X size={19} /></button>
        </div>
      </div>}
      {!editable && <p className="attendance-log-empty">This date cannot be edited.</p>}
    </div>
  )
}

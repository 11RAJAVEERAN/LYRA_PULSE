import { ChevronDown, ChevronUp } from 'lucide-react'

const dateLabel = (value) => new Date(`${value}T12:00:00`).toLocaleDateString('en-GB', { day: '2-digit', month: 'short', year: 'numeric' })

export function AttendanceTimeline({ dates, selectedDate, onSelect, renderDay }) {
  return (
    <nav className="attendance-log-timeline" aria-label="Employee attendance dates">
      {dates.map((day) => (
        <div key={day.date} className="attendance-log-date-group">
          <button type="button" className={`attendance-log-date${selectedDate === day.date ? ' is-selected' : ''}`} onClick={() => onSelect(day.date)}>
            <span className="attendance-log-date-dot" aria-hidden="true" />
            <span>{dateLabel(day.date)}</span>
            {selectedDate === day.date && <span className="attendance-log-classification">{day.classification_display}</span>}
          </button>
          {selectedDate === day.date && renderDay?.(day)}
        </div>
      ))}
    </nav>
  )
}

export function AttendanceLogSection({ title, open, onToggle, children }) {
  return (
    <section className="attendance-log-section">
      <button type="button" className="attendance-log-section-heading" aria-expanded={open} onClick={onToggle}>
        {title}{open ? <ChevronDown size={17} /> : <ChevronUp size={17} />}
      </button>
      {open && <div className="attendance-log-section-content">{children}</div>}
    </section>
  )
}

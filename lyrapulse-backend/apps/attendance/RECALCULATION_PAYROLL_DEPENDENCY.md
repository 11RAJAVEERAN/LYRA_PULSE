# Historical Attendance Recalculation: Payroll Dependency

## Current project state

The backend contains employee payroll groups and a bulk attendance-adjustment screen, but no payroll run, payroll period finalization, or payroll lock model/API was found. Attendance recalculation therefore cannot safely determine whether a date is already included in finalized payroll.

For that reason, this phase stores preview snapshots, supports a second authorized reviewer, records audit events, and blocks the apply endpoint with HTTP 409. It does not update attendance classifications or punch records.

## Safe integration design

Before enabling apply, connect recalculation to the existing payroll product through a read-only lock-check service owned by that product. The check should accept organization, branch/employee scope, and inclusive date range, and return locked date ranges plus the payroll run identifiers responsible for each lock. Do not add a second payroll lock table to Attendance.

The eventual apply worker should:

1. Revalidate the approved preview hash and current permission/scope.
2. Ask the payroll lock service to recheck every batch immediately before any write; refuse the entire locked batch and include the payroll run reference in the audit record.
3. Process bounded, idempotent batches keyed by recalculation ID, employee, and work date, recording each result before acknowledging it.
4. Recompute only through `calculate_attendance_day`; preserve Attendance, AttendanceEvent, device idempotency records, and manual adjustment/punch audit history.
5. Store before/after classification snapshots and provide a recovery operation that restores only the classification output written by that recalculation, never original punch evidence.

The attendance engine currently calculates report results on demand; it does not persist a separate calculated attendance classification. The preview labels an existing manual adjustment as the saved override and otherwise reports that no saved classification exists.

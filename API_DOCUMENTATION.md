# Integrated API Notes

All routes are under `/api/v1/`. Normal user APIs use the existing Project B JWT authentication. Device attendance/enrollment uses `Authorization: Device <raw-token>`; only the token hash is stored. Responses use Project B's `{success,message,data}` envelope except standard validation-error envelopes.

## Mobile attendance

- `POST /attendance/verify-location/` (JWT employee): existing `{latitude,longitude,accuracy}`; GPS permission and current employee/branch location are checked.
- `POST /attendance/check-in/` and `POST /attendance/check-out/` (JWT employee, multipart): GPS fields plus optional `photo`. GPS permission is mandatory. If photo permission is ON, the photo is mandatory on both actions. When permission is OFF, `photo` is removed from request parsing before persistence and does not appear in responses. Check-in opens a session; check-out closes the current open session, including one started before midnight. Cross-method closing is allowed.
- `GET /attendance/today/` returns current state and `sessions[]` for today plus any open overnight session. State is `NOT_CHECKED_IN`, `CHECKED_IN`, or `CHECKED_OUT`.

## Fingerprint and devices

- `POST /attendance/fingerprint/events/` (device token): `{device_id,event_id,fingerprint_slot,occurred_at}`. Event ID is a UUID unique per device. Active device, branch, mapping, employee, biometric permission, event time, and sequence are validated; timestamps ahead of the backend clock are rejected. The server chooses check-in/check-out from locked attendance state and responds idempotently for a successfully recorded event.
- `GET /devices/` (Admin/HR view permission, scoped) lists safe device fields only.
- `POST /devices/` (Super Admin/Admin, branch scope): `{device_id,name,branch_id}`. The raw `provisioning_token` is returned once; the database stores its hash.
- `PATCH /devices/` (Super Admin/Admin, branch scope): `{device_id,is_active?,name?}`.
- `GET /devices/{device_id}/enrollment/pending/` (device token) and `POST /devices/{device_id}/enrollment/{enrollment_id}/result/` (device token) are Project A enrollment protocol endpoints.
- `POST /fingerprints/employees/{employee_id}/enrollments/` (employee-view permission and branch scope): `{device_id,finger}`. Employee biometric permission must be enabled first.
- `GET /fingerprints/employees/{employee_id}/enrollments/{enrollment_id}/` returns status.

## Attendance permissions and admin actions

- Existing employee create/update routes `/employees/` and `/employees/{id}/` include `biometric_attendance_enabled`, `mobile_gps_attendance_enabled`, and `photo_attendance_enabled` for Super Admin/Admin. Other roles cannot write these fields; permission changes create an audit row.
- `POST /attendance/admin/manual/` (Super Admin/Admin, employee branch scope): `{employee_id}`. Server alternates check-in/check-out from locked open-session state and records actor, method, and timestamp.
- Admin attendance regularization:
  - `POST /attendance/admin/log/punches/` adds a punch with `{employee_id,branch_id,attendance_date,action,time,reason?}`.
  - `PATCH /attendance/admin/log/punches/{attendance_id}/` edits a punch using those same fields. Punch deletion is not currently supported by the backend; there is no DELETE handler for this route.
  - `POST /attendance/admin/bulk-adjustments/save/` creates or updates the unique employee/date classification using `changes: [{employee_id, attendance_date, code, reason?}]`. Supported codes are `FD`, `A`, `HD`, and `WO`. `FD` stores exactly 28,800 credited working seconds without fabricating or changing punch records. An authorized adjustment may override the displayed classification on approved Leave, but does not modify or withdraw the HR Leave record.
  - `DELETE /attendance/admin/{employee_id}/adjustments/{attendance_date}/` removes the manual classification adjustment and returns the recalculated backend classification as `data.restored_code`. The employee ID and ISO attendance date are path parameters; no request body is required. Punch records and approved Leave are not deleted; the underlying classification is recalculated from the employee's sessions, effective shift, approved leave, and week-off.
  - Historical shift allocation is read from `GET /shift-assignments/history/{employee_id}/` and `GET /shifts/{shift_id}/`. Assignment `effective_from`/`effective_to` dates select the shift assigned for the attendance date; the shift's `schedule_history` selects the effective weekday schedule, including start/end, overnight, legacy break times, and `scheduled_working_seconds`.
  - `GET /attendance/policies/resolve/?employee_id={id}&work_date=YYYY-MM-DD` returns the effective policy for that employee and date. A resolved `version.breaks[]` may include shift-specific and policy-wide break definitions. Shift-specific definitions replace policy-wide definitions for that shift. Only `UNPAID` breaks reduce scheduled working time; `PAID` breaks are included in it. If there are no applicable policy breaks, the legacy shift break is treated as unpaid. Actual break time remains based on punch records and is not fabricated from scheduled breaks.
- The Employee Insights monthly calendar reads `GET /attendance/admin/log/?employee_id={id}&start_date=YYYY-MM-DD&end_date=YYYY-MM-DD&selected_date=YYYY-MM-DD` (`data.dates[]`: `date`, `classification`, `classification_display`, `working_seconds`, `credited_working_seconds`, `first_punch_at`, and `sessions[]`); approved employee Leave records come from paginated `GET /leaves/approvals/?status=APPROVED&search={employee_code}&page={n}&page_size=100` (`data.results[]`: `employee_code`, `status`, `start_date`, `end_date`). HR-marked Leave is created with `POST /leaves/admin/mark/`; approval decisions use `/leaves/approvals/{id}/approve/`.
- Calendar Holidays come from `GET /attendance/holidays/` (`data.results[]`: `organization_id`, nullable `branch_id`, and `holiday_date`). The Admin Web Panel saves these records with `POST /attendance/holidays/`; a null branch is organization-wide and a set branch applies only to that branch. The GET response is permission- and branch-scope-filtered.
- The backend exposes attendance classifications and HR records separately; it does not provide one resolved status/priority for a date containing both approved Leave and Holiday. The mobile calendar flags that conflict rather than choosing a status. The attendance-log classification may also contain `WO` based on stored shift assignments; the Employee Insights calendar does not render a Week Off label.
- Existing `/attendance/admin/`, `/summary/`, `/export/`, and `/{employee_id}/` remain. Rows/details add `session_count` and `sessions[]`; CSV adds session count and JSON detail while retaining prior columns.

Validation errors include `401`, `403`, `404`, and `409` as applicable. Invalid or out-of-order device timestamp returns `400`; device event IDs are stable across queue retries. No API integration run was possible without Django/dependencies/database.

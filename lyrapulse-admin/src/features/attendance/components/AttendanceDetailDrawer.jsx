import { useEffect, useState } from 'react'
import { Avatar, Box, ButtonBase, Dialog, DialogContent, DialogTitle, Divider, Drawer, IconButton, Skeleton, Stack, Typography } from '@mui/material'
import { BadgeCheck, Clock, ImageOff, MapPinOff, Maximize2, X } from 'lucide-react'
import { ErrorState } from '../../../components/common/ErrorState'
import { StatusChip } from '../../../components/common/StatusChip'
import { useAttendanceDetail } from '../hooks/useAttendanceQueries'
import { attendanceApi } from '../api/attendanceApi'
import { attendanceErrorMessage } from '../utils/errors'
import { todayIso } from '../utils/dateRange'
import { NO_VALUE, formatAccuracy, formatCoordinate, formatDistance, formatLongDate, formatTime } from '../utils/format'
import { AttendanceLocationSection } from './AttendanceLocationSection'

// Match the employee profile drawer's surface, section headers and spacing.
const cardSx = { border: '1px solid', borderColor: 'divider', borderRadius: 1.5, bgcolor: 'background.paper', color: 'text.primary', overflow: 'hidden' }
const sectionHeaderSx = { px: 2, minHeight: '2.75rem', display: 'flex', alignItems: 'center', bgcolor: 'info.light', color: 'primary.main', borderBottom: '1px solid', borderColor: 'divider' }
const sectionTitleSx = { fontWeight: 600, fontSize: '0.8125rem', letterSpacing: 0 }

function PanelSection({ title, children }) {
  return (
    <Box sx={cardSx}>
      <Box sx={sectionHeaderSx}>
        <Typography component="h3" sx={sectionTitleSx}>{title}</Typography>
      </Box>
      {children}
    </Box>
  )
}

function VerificationLine({ verified }) {
  if (verified === null || verified === undefined) return null
  const Icon = verified ? BadgeCheck : MapPinOff
  return (
    <Stack direction="row" sx={{ alignItems: 'center', gap: 0.5, color: verified ? 'success.main' : 'warning.dark' }}>
      <Icon size={14} aria-hidden="true" />
      <Typography variant="caption" sx={{ fontWeight: 600 }}>{verified ? 'Verified' : 'Not verified'}</Typography>
    </Stack>
  )
}

function CheckCard({ title, data, emptyLabel }) {
  return (
    <Box sx={{ flex: 1, minWidth: 0, p: 2, minHeight: '6.25rem', border: '1px solid', borderColor: 'divider', borderRadius: 1.5, bgcolor: 'background.paper' }}>
      <Typography variant="caption" color="text.secondary">{title}</Typography>
      {data ? (
        <>
          <Typography variant="h6" component="p" sx={{ color: 'primary.main', fontWeight: 600, lineHeight: 1.3 }}>{formatTime(data.time)}</Typography>
          <Typography variant="caption" color="text.secondary" sx={{ display: 'block' }}>{formatDistance(data.distance_from_branch_m)} from branch</Typography>
          <VerificationLine verified={data.location_verified} />
        </>
      ) : (
        <Typography variant="body2" color="text.secondary" sx={{ mt: 0.75 }}>{emptyLabel}</Typography>
      )}
    </Box>
  )
}

function PhotoCard({ title, data, emptyLabel, onPreview }) {
  const src = data?.photo
  const [imageState, setImageState] = useState({ source: null, url: null, failed: false })
  const imageSrc = imageState.source === src ? imageState.url : null
  const failed = imageState.source === src && imageState.failed

  useEffect(() => {
    let active = true
    let objectUrl
    const controller = new AbortController()

    if (src) {
      attendanceApi.photo(src, controller.signal).then((url) => {
        objectUrl = url
        if (active) setImageState({ source: src, url, failed: false })
        else URL.revokeObjectURL(url)
      }).catch(() => {
        if (active) setImageState({ source: src, url: null, failed: true })
      })
    }

    return () => {
      active = false
      controller.abort()
      if (objectUrl) URL.revokeObjectURL(objectUrl)
    }
  }, [src])

  return (
    <Box component="section" aria-label={title}>
      <Typography variant="subtitle2" sx={{ mb: 1 }}>{title}</Typography>
      {!data ? (
        <Typography variant="body2" color="text.secondary">{emptyLabel}</Typography>
      ) : (
        <Stack direction="row" sx={{ gap: 1.5, p: 1, border: 1, borderColor: 'divider', borderRadius: 1.5 }}>
          {imageSrc && !failed ? (
            <ButtonBase
              onClick={() => onPreview({ src: imageSrc, title })} aria-label={`View ${title.toLowerCase()} larger`}
              sx={{ position: 'relative', width: '6rem', height: '6rem', flexShrink: 0, borderRadius: 1, overflow: 'hidden' }}
            >
              <Box component="img" src={imageSrc} alt={`${title} proof`} loading="lazy" onError={() => setImageState((current) => ({ ...current, failed: true }))} sx={{ width: '100%', height: '100%', objectFit: 'cover' }} />
              <Box aria-hidden="true" sx={{ position: 'absolute', right: 4, bottom: 4, display: 'grid', placeItems: 'center', width: '1.375rem', height: '1.375rem', borderRadius: 0.75, bgcolor: 'background.paper', color: 'text.primary' }}>
                <Maximize2 size={12} />
              </Box>
            </ButtonBase>
          ) : (
            <Stack sx={{ width: '6rem', height: '6rem', flexShrink: 0, alignItems: 'center', justifyContent: 'center', gap: 0.5, borderRadius: 1, bgcolor: 'background.default', color: 'text.secondary' }}>
              <ImageOff size={20} aria-hidden="true" />
              <Typography variant="caption">{src ? (failed ? 'Photo unavailable' : 'Loading photo') : 'No photo'}</Typography>
            </Stack>
          )}
          <Stack sx={{ justifyContent: 'center', gap: 0.25, minWidth: 0 }}>
            <Typography variant="caption">Lat: {formatCoordinate(data.latitude)}</Typography>
            <Typography variant="caption">Long: {formatCoordinate(data.longitude)}</Typography>
            <Typography variant="caption">Accuracy: {formatAccuracy(data.accuracy_m)}</Typography>
            <Typography variant="caption">Time: {formatTime(data.time)}</Typography>
          </Stack>
        </Stack>
      )}
    </Box>
  )
}

export function AttendanceDetailDrawer({ open, selection, onClose }) {
  const [preview, setPreview] = useState(null)
  const query = useAttendanceDetail(selection, open)
  const detail = query.data
  const row = selection?.row
  const employee = detail?.employee ?? row?.employee
  const status = detail?.status ?? row?.status
  const isToday = selection?.date === todayIso()

  return (
    <>
      <Drawer
        anchor="right" open={open} onClose={onClose}
        slotProps={{ paper: { sx: { width: { xs: '100%', sm: '37.5rem', lg: '42.5rem' }, maxWidth: '100%', bgcolor: 'background.paper', color: 'text.primary' }, 'aria-label': 'Attendance details' }, backdrop: { sx: { backgroundColor: 'rgba(15, 23, 42, 0.32)' } } }}
      >
        <Box sx={{ display: 'flex', flexDirection: 'column', height: '100%', minHeight: 0 }}>
          <Box sx={{ px: 3, py: 1.75, display: 'flex', alignItems: 'center', justifyContent: 'space-between', gap: 2, borderBottom: '1px solid', borderColor: 'divider' }}>
            <Typography variant="h4" component="h2" sx={{ color: 'primary.main' }}>Attendance Details</Typography>
            <IconButton onClick={onClose} size="small" sx={{ color: 'text.secondary' }} aria-label="Close attendance details"><X size={20} /></IconButton>
          </Box>

          <Box sx={{ flex: 1, minHeight: 0, overflowY: 'auto', overflowX: 'hidden', bgcolor: 'background.default', p: 2, display: 'flex', flexDirection: 'column', gap: 2, '& > *': { flexShrink: 0 } }}>
            {query.isError && !detail ? (
              <ErrorState message={attendanceErrorMessage(query.error)} onRetry={() => query.refetch()} retrying={query.isFetching} />
            ) : query.isLoading ? (
              <Stack sx={{ gap: 2 }} aria-busy="true">
                <Skeleton variant="rounded" height={96} />
                <Skeleton variant="rounded" height={140} />
                <Skeleton variant="rounded" height={240} />
              </Stack>
            ) : detail ? (
              <>
                <Box sx={{ ...cardSx, display: 'flex', alignItems: 'center', gap: 2, p: 2 }}>
                  <Avatar src={employee?.profile_photo ?? undefined} alt="" sx={{ width: '4.5rem', height: '4.5rem', fontSize: '1.5rem', bgcolor: 'info.light', color: 'primary.main' }}>{String(employee?.name ?? '').trim().charAt(0).toUpperCase() || '?'}</Avatar>
                  <Box sx={{ flex: 1, minWidth: 0 }}>
                    <Typography variant="h6" component="h3" sx={{ color: 'text.primary', overflowWrap: 'anywhere' }}>{employee?.name ?? NO_VALUE}</Typography>
                    <Typography variant="caption" sx={{ display: 'block', color: 'text.secondary', fontVariantNumeric: 'tabular-nums' }}>{employee?.employee_code}</Typography>
                  </Box>
                  {status ? <StatusChip label={status === 'PRESENT' ? 'Present' : 'Absent'} /> : null}
                </Box>

                <PanelSection title={isToday ? "Today's Attendance" : 'Attendance Details'}>
                  <Box sx={{ p: 2, display: 'grid', gap: 2 }}>
                    <Typography variant="body2" color="text.secondary">{formatLongDate(detail.attendance_date)}</Typography>
                    {!detail.check_in ? (
                      <Box sx={{ py: 3, textAlign: 'center' }}>
                        <Typography variant="subtitle2">Absent</Typography>
                        <Typography variant="body2" color="text.secondary">No attendance record for this date.</Typography>
                      </Box>
                    ) : (
                      <>
                        <Box sx={{ display: 'grid', gridTemplateColumns: { xs: '1fr', sm: 'repeat(2, minmax(0, 1fr))' }, gap: 2 }}>
                          <CheckCard title="Check In" data={detail.check_in} />
                          <CheckCard title="Check Out" data={detail.check_out} emptyLabel="Not checked out" />
                        </Box>
                        <Stack direction="row" sx={{ alignItems: 'center', justifyContent: 'space-between', minHeight: '2.75rem', px: 2, borderRadius: 1.5, bgcolor: 'background.default' }}>
                          <Stack direction="row" sx={{ alignItems: 'center', gap: 1, color: 'text.secondary' }}>
                            <Clock size={16} aria-hidden="true" />
                            <Typography variant="body2">Working Hours</Typography>
                          </Stack>
                          <Typography variant="body2" sx={{ fontWeight: 600 }}>{detail.working_hours_display ?? NO_VALUE}</Typography>
                        </Stack>
                      </>
                    )}
                  </Box>
                </PanelSection>

                {detail.check_in ? (
                  <>
                    {Array.isArray(detail.sessions) && detail.sessions.length > 0 ? (
                      <PanelSection title={'Attendance Sessions (' + detail.sessions.length + ')'}>
                        <Stack divider={<Divider flexItem />}>
                          {detail.sessions.map((session, index) => (
                            <Box key={session.id ?? index} sx={{ px: 2, py: 1.5, minHeight: '2.75rem' }}>
                              <Typography variant="body2" sx={{ fontWeight: 600, color: 'text.primary' }}>
                                Session {index + 1}: {formatTime(session.check_in?.time)} – {formatTime(session.check_out?.time)}
                              </Typography>
                              {session.actions?.map((action, actionIndex) => (
                                <Typography key={action.action + '-' + actionIndex} variant="caption" component="div" color="text.secondary" sx={{ mt: 0.5 }}>
                                  {action.action.replace('_', ' ')} · {action.method.replace('_', ' ')} · {formatTime(action.occurred_at)}{action.actor_id ? ' · Admin ' + action.actor_id : ''}
                                </Typography>
                              ))}
                            </Box>
                          ))}
                        </Stack>
                      </PanelSection>
                    ) : null}
                    <Box sx={{ ...cardSx, p: 2 }}><PhotoCard title="Check In Photo" data={detail.check_in} onPreview={setPreview} /></Box>
                    <Box sx={{ ...cardSx, p: 2 }}><PhotoCard title="Check Out Photo" data={detail.check_out} emptyLabel="No check-out photo" onPreview={setPreview} /></Box>
                    <Box sx={{ ...cardSx, p: 2 }}><AttendanceLocationSection detail={detail} /></Box>
                  </>
                ) : null}
              </>
            ) : null}
          </Box>
        </Box>
      </Drawer>

      <Dialog open={Boolean(preview)} onClose={() => setPreview(null)} maxWidth="md" fullWidth>
        <DialogTitle sx={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
          {preview?.title}
          <IconButton onClick={() => setPreview(null)} aria-label="Close photo preview"><X size={18} aria-hidden="true" /></IconButton>
        </DialogTitle>
        <DialogContent>
          {preview ? <Box component="img" src={preview.src} alt={`${preview.title} proof`} sx={{ display: 'block', width: '100%', maxHeight: '75vh', objectFit: 'contain' }} /> : null}
        </DialogContent>
      </Dialog>
    </>
  )
}

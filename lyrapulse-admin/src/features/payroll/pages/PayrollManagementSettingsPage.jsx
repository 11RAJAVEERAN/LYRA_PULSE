import { useState } from 'react'
import {
  Alert, Box, Button, Card, CardContent, Chip, Divider, FormControlLabel, Grid,
  Stack, Switch, Table, TableBody, TableCell, TableContainer, TableHead, TableRow, TextField, Typography,
} from '@mui/material'
import { Add, EditOutlined, InfoOutlined, LockOutlined } from '@mui/icons-material'
import { PageHeader } from '../../../components/common/PageHeader'

const sectionSx = { height: '100%', borderColor: 'divider', borderRadius: 2 }
const labelSx = { color: 'text.secondary', fontSize: 13 }

function SettingCard({ title, description, action, children }) {
  return <Card variant="outlined" sx={sectionSx}>
    <CardContent sx={{ p: 2.5, '&:last-child': { pb: 2.5 } }}>
      <Stack direction="row" justifyContent="space-between" alignItems="flex-start" spacing={2} sx={{ mb: 2 }}>
        <Box><Typography variant="h6" fontSize={16} fontWeight={700}>{title}</Typography>
          {description ? <Typography variant="body2" color="text.secondary" sx={{ mt: 0.5 }}>{description}</Typography> : null}</Box>
        {action}
      </Stack>
      {children}
    </CardContent>
  </Card>
}

function Value({ label, value, suffix }) {
  return <Box><Typography sx={labelSx}>{label}</Typography><Typography fontWeight={600} sx={{ mt: 0.5 }}>{value}{suffix || ''}</Typography></Box>
}

export function PayrollManagementSettingsPage() {
  const [settings, setSettings] = useState({
    cycleDay: '1', rounding: 'Nearest rupee', roundingMode: 'To Pay',
    pfEmployee: '12', pfEmployer: '12', pfCap: '25000',
    esicEmployee: '0.75', esicEmployer: '3.25', esicWage: 'ESIC Wage',
    bonusEnabled: false, incentiveEnabled: false, salaryStructure: false,
    basicPercent: '50', otherDeductions: [], grossHeads: [], ptEnabled: false, lwfEnabled: false, tdsEnabled: false, gratuityEnabled: false,
  })
  const [editing, setEditing] = useState('')
  const [draft, setDraft] = useState({})
  const update = (key, value) => setSettings((current) => ({ ...current, [key]: value }))
  const openEditor = (name) => { setDraft(name.startsWith('Add ') ? {} : { ...settings }); setEditing(name) }
  const editButton = (name) => <Button size="small" startIcon={<EditOutlined />} onClick={() => openEditor(name)}>Edit</Button>
  const fields = {
    'Salary Cycle': [['cycleDay', 'Cycle starts on day', 'number']],
    'Rounding Rules': [['rounding', 'Round off', 'text'], ['roundingMode', 'Apply rounding to', 'text']],
    'Provident Fund': [['pfEmployee', 'Employee contribution (%)', 'number'], ['pfEmployer', 'Employer contribution (%)', 'number'], ['pfCap', 'Wage ceiling (₹)', 'number']],
    ESIC: [['esicEmployee', 'Employee contribution (%)', 'number'], ['esicEmployer', 'Employer contribution (%)', 'number'], ['esicWage', 'Wage basis', 'text']],
    'Other Statutory Deductions': [['ptEnabled', 'Professional Tax', 'switch'], ['lwfEnabled', 'Labour Welfare Fund', 'switch'], ['tdsEnabled', 'TDS', 'switch'], ['gratuityEnabled', 'Gratuity', 'switch']],
    'Gross Wages': [['basicPercent', 'Basic Salary (%)', 'number']],
    'Add Deduction Head': [['name', 'Head', 'text'], ['amount', 'Amount', 'number'], ['basis', 'Deduction Basis', 'text']],
    'Add Gross Wage Head': [['name', 'Head name', 'text']],
  }
  const saveDraft = () => {
    if (editing === 'Add Deduction Head') setSettings((current) => ({ ...current, otherDeductions: [...current.otherDeductions, { ...draft }] }))
    else if (editing === 'Add Gross Wage Head') setSettings((current) => ({ ...current, grossHeads: [...current.grossHeads, draft.name || 'New head'] }))
    else setSettings((current) => ({ ...current, ...draft }))
    setEditing('')
  }
  const previewTag = <Chip size="small" icon={<LockOutlined />} label="Preview only" variant="outlined" color="warning" />

  return <>
    <PageHeader title="Payroll Management" subtitle="Configure payroll defaults and salary components." action={previewTag} />
    <Alert severity="info" icon={<InfoOutlined />} sx={{ mb: 2.5 }}>
      These settings are a UI preview only. No payroll settings API or storage is connected, so changes stay in this page and are cleared when you leave or refresh.
    </Alert>

    <Grid container spacing={2.25}>
      <Grid size={{ xs: 12, md: 6 }}>
        <SettingCard title="Salary Cycle" description="Set the monthly payroll period." action={editButton('Salary Cycle')}>
          <Grid container spacing={2.5}><Grid size={6}><Value label="Salary cycle starts on" value={`Day ${settings.cycleDay}`} /></Grid>
            <Grid size={6}><Value label="Payroll frequency" value="Monthly" /></Grid></Grid>
        </SettingCard>
      </Grid>
      <Grid size={{ xs: 12, md: 6 }}>
        <SettingCard title="Rounding Rules" description="Choose how calculated salary amounts are rounded." action={editButton('Rounding Rules')}>
          <Grid container spacing={2.5}><Grid size={6}><Value label="Round off" value={settings.rounding} /></Grid>
            <Grid size={6}><Value label="Apply rounding to" value={settings.roundingMode} /></Grid></Grid>
        </SettingCard>
      </Grid>
      <Grid size={{ xs: 12, md: 6 }}>
        <SettingCard title="Provident Fund (PF)" description="Default PF contribution settings." action={<Stack direction="row" spacing={1} alignItems="center"><Chip size="small" color="success" label="Default formula" />{editButton('Provident Fund')}</Stack>}>
          <Grid container spacing={2.5}><Grid size={4}><Value label="Employee contribution" value={settings.pfEmployee} suffix="%" /></Grid>
            <Grid size={4}><Value label="Employer contribution" value={settings.pfEmployer} suffix="%" /></Grid>
            <Grid size={4}><Value label="Wage ceiling" value="₹" suffix={Number(settings.pfCap).toLocaleString('en-IN')} /></Grid></Grid>
        </SettingCard>
      </Grid>
      <Grid size={{ xs: 12, md: 6 }}>
        <SettingCard title="Employee State Insurance (ESIC)" description="Default ESIC contribution settings." action={<Stack direction="row" spacing={1} alignItems="center"><Chip size="small" color="success" label="Default formula" />{editButton('ESIC')}</Stack>}>
          <Grid container spacing={2.5}><Grid size={4}><Value label="Employee contribution" value={settings.esicEmployee} suffix="%" /></Grid>
            <Grid size={4}><Value label="Employer contribution" value={settings.esicEmployer} suffix="%" /></Grid>
            <Grid size={4}><Value label="Wage basis" value={settings.esicWage} /></Grid></Grid>
        </SettingCard>
      </Grid>
      <Grid size={{ xs: 12, md: 6 }}>
        <SettingCard title="Other Statutory Deductions" description="Professional Tax, Labour Welfare Fund, TDS and Gratuity." action={editButton('Other Statutory Deductions')}>
          <Stack direction="row" flexWrap="wrap" gap={1}><Chip label={`PT · ${settings.ptEnabled ? 'On' : 'Off'}`} variant="outlined" /><Chip label={`LWF · ${settings.lwfEnabled ? 'On' : 'Off'}`} variant="outlined" /><Chip label={`TDS · ${settings.tdsEnabled ? 'On' : 'Off'}`} variant="outlined" /><Chip label={`Gratuity · ${settings.gratuityEnabled ? 'On' : 'Off'}`} variant="outlined" /></Stack>
        </SettingCard>
      </Grid>
      <Grid size={{ xs: 12, md: 6 }}>
        <SettingCard title="Additional Earnings" description="Optional earning components.">
          <Stack spacing={0.5}>
            <FormControlLabel control={<Switch checked={settings.bonusEnabled} onChange={(event) => update('bonusEnabled', event.target.checked)} />} label="Bonus" />
            <FormControlLabel control={<Switch checked={settings.incentiveEnabled} onChange={(event) => update('incentiveEnabled', event.target.checked)} />} label="Incentive" />
            <FormControlLabel control={<Switch checked={settings.salaryStructure} onChange={(event) => update('salaryStructure', event.target.checked)} />} label="Include in salary structure" />
          </Stack>
        </SettingCard>
      </Grid>
      <Grid size={{ xs: 12, md: 6 }}>
        <SettingCard title="Gross Wages" description="Define the basic salary share of gross wages." action={editButton('Gross Wages')}>
          <Stack direction="row" alignItems="center" justifyContent="space-between"><Value label="Basic Salary" value={settings.basicPercent} suffix="%" /><Chip label="Gross wages" size="small" variant="outlined" /></Stack>
          <Divider sx={{ my: 1.75 }} />
          <Stack direction="row" spacing={1} flexWrap="wrap" alignItems="center"><Button size="small" startIcon={<Add />} onClick={() => openEditor('Add Gross Wage Head')}>Add Head</Button>{settings.grossHeads.map((head) => <Chip key={head} size="small" label={head} variant="outlined" />)}</Stack>
        </SettingCard>
      </Grid>
      <Grid size={{ xs: 12, md: 6 }}>
        <SettingCard title="Other Deductions" description="Additional deduction heads and their calculation basis." action={<Button size="small" startIcon={<Add />} onClick={() => openEditor('Add Deduction Head')}>Add Head</Button>}>
          <TableContainer sx={{ border: 1, borderColor: 'divider', borderRadius: 1 }}>
            <Table size="small" aria-label="Other deductions"><TableHead><TableRow>
              {['Head', 'Amount', 'Deduction Basis', 'Is Salary Part', 'Action'].map((heading) => <TableCell key={heading} sx={{ fontWeight: 700, whiteSpace: 'nowrap' }}>{heading}</TableCell>)}
            </TableRow></TableHead><TableBody>{settings.otherDeductions.length ? settings.otherDeductions.map((row, index) => <TableRow key={`${row.name}-${index}`}><TableCell>{row.name}</TableCell><TableCell>{row.amount || '—'}</TableCell><TableCell>{row.basis || '—'}</TableCell><TableCell>No</TableCell><TableCell>—</TableCell></TableRow>) : <TableRow><TableCell colSpan={5} align="center" sx={{ py: 3, color: 'text.secondary' }}>No deduction heads added</TableCell></TableRow>}</TableBody></Table>
          </TableContainer>
        </SettingCard>
      </Grid>
    </Grid>

    {editing ? <Box role="dialog" aria-modal="true" sx={{ position: 'fixed', inset: 0, zIndex: 1300, bgcolor: 'rgba(15,23,42,.35)', display: 'grid', placeItems: 'center', p: 2 }} onClick={() => setEditing('')}>
      <Card sx={{ width: 'min(520px, 100%)', p: 2.5, maxHeight: '90vh', overflowY: 'auto' }} onClick={(event) => event.stopPropagation()}>
        <Typography variant="h6" fontWeight={700}>{editing}</Typography>
        <Alert severity="info" sx={{ my: 2 }}>UI preview only — these values are not saved to the server.</Alert>
        <Stack spacing={2} sx={{ mb: 2 }}>{(fields[editing] || []).map(([key, label, type]) => type === 'switch'
          ? <FormControlLabel key={key} control={<Switch checked={Boolean(draft[key])} onChange={(event) => setDraft((current) => ({ ...current, [key]: event.target.checked }))} />} label={label} />
          : <TextField key={key} label={label} type={type} value={draft[key] ?? ''} onChange={(event) => setDraft((current) => ({ ...current, [key]: event.target.value }))} fullWidth size="small" />)}</Stack>
        <Stack direction="row" justifyContent="flex-end" spacing={1}><Button onClick={() => setEditing('')}>Cancel</Button><Button variant="contained" onClick={saveDraft}>Apply preview</Button></Stack>
      </Card>
    </Box> : null}
  </>
}

import 'package:flutter/material.dart';

// LYRA PULSE semantic color tokens.
// Matches the LYRA PULSE Admin theme.

abstract final class AppColors {
  // Brand
  static const Color primary = Color(0xFF172554);
  static const Color primaryDark = Color(0xFF0B1638);
  static const Color primaryBlue = Color(0xFF2563EB);

  // Secondary / Accent
  static const Color secondary = Color(0xFF4F46E5);
  static const Color secondaryDark = Color(0xFF4338CA);
  static const Color secondarySoft = Color(0xFFEEF2FF);
  static const Color accent = Color(0xFF06B6D4);

  // Background / Surface
  static const Color background = Color(0xFFF5F7FB);
  static const Color surface = Colors.white;
  static const Color transparent = Colors.transparent;
  static const Color black = Color(0xFF000000);
  static const Color surfaceMuted = Color(0xFFF8FAFC);
  static const Color surfaceBorder = Color(0xFFE9EDF5);
  static const Color infoSurface = Color(0xFFEEF4FF);

  // Text
  static const Color textPrimary = Color(0xFF0F172A);
  static const Color textSecondary = Color(0xFF64748B);

  // Authentication
  static const Color authBlue = Color(0xFF168BC4);
  static const Color authTitle = Color(0xFF14232D);
  static const Color authTextMuted = Color(0xFF89949A);
  static const Color authFieldBackground = Color(0xFFF3F5F7);
  static const Color authFieldBorder = Color(0xFFE2E6E9);
  static const Color authButtonDisabled = Color(0xFFD1D5D8);
  static const Color authInfoBackground = Color(0xFFE7F1FE);

  // Borders / UI
  static const Color border = Color(0xFFE2E8F0);
  static const Color borderStrong = Color(0xFF94A3B8);
  static const Color hover = Color(0xFFF1F5F9);
  static const Color focus = Color(0xFF2563EB);
  static const Color disabled = Color(0xFF94A3B8);

  // Status
  static const Color success = Color(0xFF16A34A);
  static const Color successDark = Color(0xFF15803D);
  static const Color successBackground = Color(0xFFF0FDF4);

  static const Color warning = Color(0xFFF59E0B);
  static const Color warningDark = Color(0xFF92400E);
  static const Color warningBackground = Color(0xFFFFFBEB);

  static const Color error = Color(0xFFDC2626);
  static const Color errorDark = Color(0xFFB91C1C);
  static const Color errorBackground = Color(0xFFFEF2F2);

  static const Color info = Color(0xFF2563EB);
  static const Color infoDark = Color(0xFF1D4ED8);
  static const Color infoBackground = Color(0xFFEFF6FF);

  // Splash screen artwork
  static const Color splashNavy = Color(0xFF102B63);
  static const Color splashBrandBlue = Color(0xFF0869D5);
  static const Color splashPageBackground = Color(0xFFF5F9FF);
  static const Color splashGradientMid = Color(0xFFF4F8FF);
  static const Color splashGradientEnd = Color(0xFFE8F3FF);
  static const Color splashRuleBlue = Color(0xFF3978CF);
  static const Color splashBadgeBlueDark = Color(0xFF073F9F);
  static const Color splashBadgeBlue = Color(0xFF1689F5);
  static const Color splashTagline = Color(0xFF18366E);
  static const Color splashProgressTrack = Color(0xFFD8E9FF);
  static const Color splashTopWaveBlue = Color(0xFF55A9F8);
  static const Color splashTopWavePale = Color(0xFFDDEEFF);
  static const Color splashWaveGlow = Color(0xFFB9DCFF);
  static const Color splashBottomWavePale = Color(0xFFB9DDFF);
  static const Color splashBottomWaveBlue = Color(0xFF62ACF7);
  static const Color splashBottomWaveBright = Color(0xFF1687F4);
  static const Color splashBottomWaveDark = Color(0xFF06469F);
  static const Color splashDotBlue = Color(0xFF73B7F8);

  // Sidebar
  static const Color sidebarText = Color(0xFFCBD5E1);
  static const Color sidebarMuted = Color(0xFF94A3B8);

  // Transparent UI states
  static const Color sidebarActive = Color.fromRGBO(37, 99, 235, 0.24);
  static const Color sidebarHover = Color.fromRGBO(203, 213, 225, 0.09);
  static const Color sidebarDivider = Color.fromRGBO(203, 213, 225, 0.12);

  static const Color focusRing = Color.fromRGBO(37, 99, 235, 0.12);
  static const Color focusSubtle = Color.fromRGBO(37, 99, 235, 0.10);
  static const Color selection = Color.fromRGBO(37, 99, 235, 0.18);
  static const Color selected = Color.fromRGBO(37, 99, 235, 0.08);

  // Leave status and neutral UI
  static const Color leaveApprovedBackground = Color(0xFFE8F7EE);
  static const Color leaveRejectedBackground = Color(0xFFFDECEC);
  static const Color leaveWithdrawnBackground = Color(0xFFF1F2F4);
  static const Color leavePending = Color(0xFF1585C7);
  static const Color leavePendingBackground = Color(0xFFE6F3FB);
  static const Color leaveTextPrimary = Color(0xFF111827);
  static const Color leaveTextSecondary = Color(0xFF4B5563);
  static const Color leaveTextMuted = Color(0xFF9CA3AF);
  static const Color leaveTextTertiary = Color(0xFF6B7280);
  static const Color leaveSurface = Color(0xFFF3F4F6);
  static const Color leaveDivider = Color(0xFFD9DCE1);
  static const Color leaveTabs = Color(0xFFE5E7EB);
  static const Color subtleShadow = Color(0x0F000000);
  static const Color tabShadow = Color(0x14000000);
  static const Color black54 = Color(0x8A000000);

  // Attendance status and success effects
  static const Color calendarPresentBackground = Color(0xFFBBF7D0);
  static const Color calendarAbsentBackground = Color(0xFFFECACA);
  static const Color confettiAmber = Color(0xFFFFC107);
  static const Color confettiBlue = Color(0xFF42A5F5);
  static const Color confettiPink = Color(0xFFEC407A);
  static const Color confettiPurple = Color(0xFF7E57C2);
  static const Color confettiOrange = Color(0xFFFF7043);

  // Splash screen artwork
  static const Color splashBackground = Color(0xFF020A22);
  static const Color splashBackgroundMid = Color(0xFF071A43);
  static const Color splashBackgroundDeep = Color(0xFF061535);
  static const Color splashBackgroundDark = Color(0xFF02081C);
  static const Color splashBlue = Color(0xFF006EFF);
  static const Color splashRoyalBlue = Color(0xFF174BFF);
  static const Color splashGlowBlue = Color(0xFF156FFF);
  static const Color splashElectricBlue = Color(0xFF087DFF);
  static const Color splashBrightBlue = Color(0xFF008CFF);
  static const Color splashArcBlue = Color(0xFF197BFF);
  static const Color splashWhite = Color(0xFFF7FAFF);
  static const Color splashLightBlue = Color(0xFF2D79FF);
  static const Color splashPaleBlue = Color(0xFFB9D3F7);
  static const Color splashSkyBlue = Color(0xFF69B7FF);
  static const Color splashCyanBlue = Color(0xFF159CFF);
  static const Color splashIndigo = Color(0xFF6D72FF);
  static const Color splashPeriwinkle = Color(0xFF328CFF);
  static const Color splashCyan = Color(0xFF00BFFF);
  static const Color splashNeonCyan = Color(0xFF00D9FF);
  static const Color splashViolet = Color(0xFF6B5CFF);
  static const Color splashAqua = Color(0xFF00CFFF);
  static const Color splashBlueViolet = Color(0xFF4E72FF);
  static const Color splashLavender = Color(0xFF8C6BFF);
  static const Color splashPurple = Color(0xFF8062FF);
  static const Color splashBlueGlow = Color(0x50105CFF);
  static const Color splashBlueGlowMid = Color(0x30116EFF);
  static const Color splashBlueGlowClear = Color(0x00105CFF);
  static const Color splashVioletGlow = Color(0x45136EFF);
  static const Color splashVioletGlowMid = Color(0x2513A4FF);
  static const Color splashVioletGlowClear = Color(0x000B4EFF);
  static const Color splashPurpleGlow = Color(0x605D28E8);
  static const Color splashPurpleGlowMid = Color(0x383E2DB8);

  static const Color muted = Color(0xFF94A3B8);
  static const Color danger = Color(0xFFEF4444);
  static const Color primarySoft = Color(0xFFEEF2FF);

  static const Color splashPurpleGlowClear = Color(0x00131C62);

  // Employee management colors retained from the existing screens.
  static const Color avatarSky = Color(0xFF0EA5E9);
  static const Color avatarGreen = Color(0xFF10B981);
  static const Color avatarPurple = Color(0xFF8B5CF6);
  static const Color employeeBackground = Color(0xFFF4F6F8);
  static const Color employeePrimary = Color(0xFF1688B9);
  static const Color employeeInk = Color(0xFF14242E);
  static const Color employeeMuted = Color(0xFF8F999F);
  static const Color employeeMutedText = Color(0xFF98A1A7);
  static const Color employeeSecondaryText = Color(0xFF78848A);
  static const Color employeeFilterInactiveText = Color(0xFF475569);
  static const Color employeeText = Color(0xFF27343A);
  static const Color employeeTextDark = Color(0xFF182832);
  static const Color employeeTextSoft = Color(0xFF68757C);
  static const Color employeeMenuBlue = Color(0xFF1388BD);
  static const Color employeeMenuLogout = Color(0xFFB94B5B);
  static const Color employeeMenuLogoutBorder = Color(0xFFE7B9C0);
  static const Color employeeMenuGradientStart = Color(0xFF168FC5);
  static const Color employeeMenuGradientEnd = Color(0xFF126AB3);
  static const Color employeeMenuGradientText = Color(0xFFD9EFF9);
  static const Color employeeMenuBorder = Color(0xFFE7EAED);
  static const Color employeeMenuIconBackground = Color(0xFFE7F4FB);
  static const Color employeeMenuDivider = Color(0xFFE8EAEC);
  static const Color employeeFilterBackground = Color(0xFFE5F3FB);
  static const Color employeeSortSelectedBackground = Color(0xFFE2F2FA);
  static const Color employeeSortBorder = Color(0xFFD1D6D9);
  static const Color employeeCardBorder = Color(0xFFE9ECEE);
  static const Color employeeStatusBackground = Color(0xFFE7F4FA);
  static const Color employeeBiometricBackground = Color(0xFFE5F5EF);
  static const Color employeeBiometricUnavailableBackground = Color(0xFFF0F2F3);
  static const Color employeeBiometricBorder = Color(0xFF9BCFBA);
  static const Color employeeBiometricUnavailableBorder = Color(0xFFD9DEDF);
  static const Color employeeBiometricSuccess = Color(0xFF168F68);
  static const Color employeeBiometricMuted = Color(0xFF9BA4A8);
  static const Color employeeAvatarClay = Color(0xFFB58A65);
  static const Color employeeAvatarMauve = Color(0xFFB47EA7);
  static const Color employeeAvatarSage = Color(0xFF79B9B1);
  static const Color employeeAvatarCoral = Color(0xFFEC8D9F);
  static const Color employeeAvatarTeal = Color(0xFF78B8AF);
  static const Color employeeAvatarLavender = Color(0xFF8C9BC7);
  static const Color insightBasicBackground = Color(0xFFE5EEFF);
  static const Color insightBasicIcon = Color(0xFF4E83C7);
  static const Color insightLeaveBackground = Color(0xFFF0E8FF);
  static const Color insightLeaveIcon = Color(0xFF9561C9);
  static const Color insightShiftBackground = Color(0xFFE0F2EF);
  static const Color insightShiftIcon = Color(0xFF329887);
  static const Color insightSalaryBackground = Color(0xFFE0F3EB);
  static const Color insightSalaryIcon = Color(0xFF319A70);
  static const Color insightLoanBackground = Color(0xFFFFEBDD);
  static const Color insightLoanIcon = Color(0xFFD47C40);
  static const Color insightArrearsBackground = Color(0xFFFBE6E7);
  static const Color insightArrearsIcon = Color(0xFFC76D72);
  static const Color insightDocumentsBackground = Color(0xFFE9EAED);
  static const Color insightDocumentsIcon = Color(0xFF66717A);
  static const Color insightPerksBackground = Color(0xFFF9E6F0);
  static const Color insightPerksIcon = Color(0xFFC35D91);
  static const Color insightTrackBackground = Color(0xFFFFF5D8);
  static const Color insightTrackIcon = Color(0xFFC3A333);
  static const Color calendarBorder = Color(0xFFEDF0F1);
  static const Color calendarEmptyCell = Color(0xFFF0F4F6);
  static const Color calendarEmptyText = Color(0xFFADB7BB);
  static const Color calendarWarning = Color(0xFFE2A000);
  static const Color calendarDivider = Color(0xFFEEF0F1);
  static const Color calendarButton = Color(0xFFF3F4F5);
  static const Color calendarCardBorder = Color(0xFFF0F1F2);
  static const Color calendarIconMuted = Color(0xFF929DA2);
  static const Color calendarLegendPresent = Color(0xFF23A45A);
  static const Color calendarLegendAbsent = Color(0xFFD9363E);
  static const Color calendarLegendLeave = Color(0xFF8955D9);
  static const Color calendarLegendHalfDay = Color(0xFFE1A000);
  static const Color calendarLegendWeekOff = Color(0xFF61717B);
  static const Color calendarLegendHoliday = Color(0xFF2097A5);
  static const Color calendarLegendSandwichLeave = Color(0xFF9B8150);
  static const Color attendancePresent = Color(0xFF20A05A);
  static const Color attendanceAbsent = Color(0xFFD83D45);
  static const Color employeeCalendarLeave = Color(0xFF1976D2);
  static const Color employeeCalendarHoliday = Color(0xFF7E57C2);
  static const Color attendanceLeave = Color(0xFF8C59D5);
  static const Color attendanceHalfDay = Color(0xFFE0A000);
  static const Color attendanceWeekOff = Color(0xFF60717A);
  static const Color attendanceHoliday = Color(0xFF2097A5);
}

// vi-VN formatting helpers (DESIGN-SYSTEM §3.3): 65.000 ₫ · Elo 1.420 · +18 / −12 · Thứ Năm, 19/11
import 'package:intl/intl.dart';

final _int = NumberFormat.decimalPattern('vi_VN');

String fmtInt(num n) => _int.format(n.round());
String fmtMoney(num n) => '${_int.format(n.round())} ₫';
String fmtElo(num n) => _int.format(n.round());
String fmtSigned(num n) => n > 0 ? '+${_int.format(n)}' : (n < 0 ? '−${_int.format(n.abs())}' : '0');
String fmtPercent(num ratio) => '${(ratio * 100).round()}%';

const _weekdays = ['Thứ Hai', 'Thứ Ba', 'Thứ Tư', 'Thứ Năm', 'Thứ Sáu', 'Thứ Bảy', 'Chủ Nhật'];
const _weekdaysShort = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];
String fmtWeekday(DateTime d) => _weekdays[d.weekday - 1];
String fmtWeekdayShort(DateTime d) => _weekdaysShort[d.weekday - 1];
String fmtDate(DateTime d) => DateFormat('dd/MM').format(d);
String fmtDateFull(DateTime d) => DateFormat('dd/MM/yyyy').format(d);
String fmtTime(DateTime d) => DateFormat('HH:mm').format(d);
String fmtTimeRange(DateTime a, DateTime b) => '${fmtTime(a)} – ${fmtTime(b)}';

import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../../l10n/l10n_x.dart';

/// "Hoy", "Ayer" o "Lun, 14 dic".
String dayTitle(BuildContext context, DateTime day, DateTime today) {
  final l = context.l10n;
  if (day == today) return l.habitsToday;
  if (day == DateTime(today.year, today.month, today.day - 1)) {
    return l.habitsYesterday;
  }
  final text = shortDate(context, day);
  return text[0].toUpperCase() + text.substring(1);
}

/// "lun, 14 dic" (es) / "Mon, Dec 14" (en).
String shortDate(BuildContext context, DateTime day) => DateFormat.MMMEd(
  Localizations.localeOf(context).toString(),
).format(day).replaceAll('.', '');

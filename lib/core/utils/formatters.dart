import 'package:intl/intl.dart';

abstract final class Formatters {
  static final NumberFormat _etbFormat = NumberFormat('#,##0.##', 'en_US');

  static String etb(num amount, {bool isRent = false, String? rentPeriod}) {
    final formatted = '${_etbFormat.format(amount)} ETB';
    if (isRent) {
      final period = (rentPeriod == null || rentPeriod.isEmpty) ? 'day' : rentPeriod;
      return '$formatted / $period';
    }
    return formatted;
  }

  static String compactNumber(num value) {
    if (value >= 1000000) {
      return '${(value / 1000000).toStringAsFixed(1)}M';
    }
    if (value >= 1000) {
      return '${(value / 1000).toStringAsFixed(1)}K';
    }
    return value.toStringAsFixed(0);
  }

  static String dateShort(DateTime? dt) {
    if (dt == null) return '';
    return DateFormat('MMM d, y').format(dt.toLocal());
  }

  static String dateTimeShort(DateTime? dt) {
    if (dt == null) return '';
    return DateFormat('MMM d, h:mm a').format(dt.toLocal());
  }
}

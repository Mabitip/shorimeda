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

  static String relativeTime(DateTime? dt) {
    if (dt == null) return '';
    final now = DateTime.now();
    final local = dt.toLocal();
    final diff = now.difference(local);
    if (diff.inSeconds < 45) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays == 1) return 'Yesterday';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return DateFormat('MMM d').format(local);
  }
}

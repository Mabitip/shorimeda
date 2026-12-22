/// Defensive JSON extraction helpers so minor Next.js response variations
/// (e.g. numeric strings, camelCase vs snake_case) never crash model parsing.
abstract final class JsonHelpers {
  static String str(Map<String, dynamic> json, List<String> keys, [String fallback = '']) {
    for (final key in keys) {
      final value = json[key];
      if (value != null) {
        final s = value.toString().trim();
        if (s.isNotEmpty) return s;
      }
    }
    return fallback;
  }

  static String? strOrNull(Map<String, dynamic> json, List<String> keys) {
    for (final key in keys) {
      final value = json[key];
      if (value != null) {
        final s = value.toString().trim();
        if (s.isNotEmpty) return s;
      }
    }
    return null;
  }

  static double dbl(Map<String, dynamic> json, List<String> keys, [double fallback = 0]) {
    for (final key in keys) {
      final value = json[key];
      if (value is num) return value.toDouble();
      if (value is String) {
        final parsed = double.tryParse(value.trim());
        if (parsed != null) return parsed;
      }
    }
    return fallback;
  }

  static int integer(Map<String, dynamic> json, List<String> keys, [int fallback = 0]) {
    for (final key in keys) {
      final value = json[key];
      if (value is int) return value;
      if (value is num) return value.toInt();
      if (value is String) {
        final parsed = int.tryParse(value.trim());
        if (parsed != null) return parsed;
      }
    }
    return fallback;
  }

  static bool boolean(Map<String, dynamic> json, List<String> keys, [bool fallback = false]) {
    for (final key in keys) {
      final value = json[key];
      if (value is bool) return value;
      if (value is num) return value != 0;
      if (value is String) {
        final lower = value.trim().toLowerCase();
        if (lower == 'true' || lower == '1') return true;
        if (lower == 'false' || lower == '0') return false;
      }
    }
    return fallback;
  }

  static DateTime? dateTime(Map<String, dynamic> json, List<String> keys) {
    for (final key in keys) {
      final value = json[key];
      if (value is String && value.trim().isNotEmpty) {
        final parsed = DateTime.tryParse(value.trim());
        if (parsed != null) return parsed;
      }
      if (value is int) {
        return DateTime.fromMillisecondsSinceEpoch(
          value > 1000000000000 ? value : value * 1000,
        );
      }
    }
    return null;
  }

  static List<String> stringList(Map<String, dynamic> json, List<String> keys) {
    for (final key in keys) {
      final value = json[key];
      if (value is List) {
        return value
            .map((e) {
              if (e is String) return e;
              if (e is Map && e['url'] != null) return e['url'].toString();
              if (e is Map && e['name'] != null) return e['name'].toString();
              return e?.toString() ?? '';
            })
            .where((e) => e.isNotEmpty)
            .toList();
      }
      if (value is String && value.isNotEmpty) {
        return value
            .split(',')
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList();
      }
    }
    return const [];
  }

  static Map<String, dynamic> unwrapData(dynamic raw) {
    if (raw is Map<String, dynamic>) {
      if (raw['data'] is Map<String, dynamic>) {
        return raw['data'] as Map<String, dynamic>;
      }
      return raw;
    }
    return const {};
  }
}

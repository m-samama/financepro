import 'dart:core';

class SortingUtils {
  static List<Map<String, dynamic>> applySorting(
    List<Map<String, dynamic>> accounts,
    String sortOption,
  ) {
    final sorted = List<Map<String, dynamic>>.from(accounts);

    switch (sortOption) {
      case 'Balance ↑':
        sorted.sort((a, b) => _getBalance(a).compareTo(_getBalance(b)));
        break;
      case 'Balance ↓':
        sorted.sort((a, b) => _getBalance(b).compareTo(_getBalance(a)));
        break;
      // Interest sorting temporarily disabled for debugging
      case 'Due Soonest':
        sorted.sort((a, b) => _compareDates(_getDueDate(a), _getDueDate(b)));
        break;
      case 'Due Latest':
        sorted.sort((a, b) => _compareDates(_getDueDate(b), _getDueDate(a)));
        break;
      case 'Most Overdue':
        sorted.sort((a, b) {
          final ao = _isOverdue(a);
          final bo = _isOverdue(b);
          if (ao && !bo) return -1;
          if (!ao && bo) return 1;
          if (ao && bo) {
            return _compareDates(_getDueDate(a), _getDueDate(b));
          }
          return 0;
        });
        break;
      default:
        // No sorting
        break;
    }

    return sorted;
  }

  static double _getBalance(Map<String, dynamic> account) {
    final val = account['currentBalance'];
    if (val is num) return val.toDouble();
    if (val is String) return double.tryParse(val) ?? 0.0;
    return 0.0;
  }

  // Interest helpers removed while debugging interest sorting issues

  static DateTime? _getDueDate(Map<String, dynamic> account) {
    final epoch = account['nextPaymentDateEpoch'];
    if (epoch is int) return DateTime.fromMillisecondsSinceEpoch(epoch);
    if (epoch is num) return DateTime.fromMillisecondsSinceEpoch(epoch.toInt());

    final iso = account['nextPaymentDate'];
    if (iso is String && iso.isNotEmpty) {
      try {
        return DateTime.parse(iso);
      } catch (_) {}
    }
    return null;
  }

  static bool _isOverdue(Map<String, dynamic> account) {
    final now = DateTime.now();
    final due = _getDueDate(account);
    if (due != null) return due.isBefore(now);
    final flag = account['isOverdue'];
    if (flag is bool) return flag;
    if (flag is String) return flag.toLowerCase().trim() == 'true';
    if (flag is num) return flag != 0;
    return false;
  }

  static int _compareDates(DateTime? a, DateTime? b) {
    if (a == null && b == null) return 0;
    if (a == null) return 1; // nulls last
    if (b == null) return -1;
    return a.compareTo(b);
  }
}



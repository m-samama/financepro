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
      case 'Interest ↑': {
        final withInterest = sorted.where((acc) => _getTypeLower(acc) != 'bank account').toList();
        final bankAccounts = sorted.where((acc) => _getTypeLower(acc) == 'bank account').toList();
        withInterest.sort((a, b) => _getInterestRate(a).compareTo(_getInterestRate(b)));
        sorted
          ..clear()
          ..addAll(withInterest)
          ..addAll(bankAccounts);
        break;
      }
      case 'Interest ↓': {
        final withInterest = sorted.where((acc) => _getTypeLower(acc) != 'bank account').toList();
        final bankAccounts = sorted.where((acc) => _getTypeLower(acc) == 'bank account').toList();
        withInterest.sort((a, b) => _getInterestRate(b).compareTo(_getInterestRate(a)));
        sorted
          ..clear()
          ..addAll(withInterest)
          ..addAll(bankAccounts);
        break;
      }
      case 'Due Soonest': {
        // Isolate non-bank accounts; classify by due date and explicit overdue flag
        final nonBank = sorted.where((acc) => _getTypeLower(acc) != 'bank account').toList();
        final bankAccounts = sorted.where((acc) => _getTypeLower(acc) == 'bank account').toList();

        final now = DateTime.now();
        final upcoming = <Map<String, dynamic>>[]; // dueDate >= now
        final overdue = <Map<String, dynamic>>[];  // due (or flagged) < now
        final undated = <Map<String, dynamic>>[];  // no due date and not flagged overdue

        for (final acc in nonBank) {
          final dt = _getDueDate(acc);
          final flaggedOverdue = _isOverdue(acc);
          if (dt == null) {
            // If explicitly flagged overdue without a date, treat as overdue
            if (flaggedOverdue) {
              overdue.add(acc);
            } else {
              undated.add(acc);
            }
          } else if (dt.isBefore(now) || flaggedOverdue) {
            overdue.add(acc);
          } else {
            upcoming.add(acc);
          }
        }

        // Sort upcoming by earliest due date first
        upcoming.sort((a, b) => _getDueDate(a)!.compareTo(_getDueDate(b)!));
        // Sort overdue by earliest due date first (most overdue first)
        overdue.sort((a, b) => _getDueDate(a)!.compareTo(_getDueDate(b)!));
        // undated left in original relative order

        // Final order: upcoming → undated → banks → overdue (overdue isolated at the end)
        sorted
          ..clear()
          ..addAll(upcoming)
          ..addAll(undated)
          ..addAll(bankAccounts)
          ..addAll(overdue);
        break;
      }
      case 'Due Latest': {
        // Isolate non-bank accounts with due dates, and separate overdue/undated
        final nonBank = sorted.where((acc) => _getTypeLower(acc) != 'bank account').toList();
        final bankAccounts = sorted.where((acc) => _getTypeLower(acc) == 'bank account').toList();

        final now = DateTime.now();
        final upcoming = <Map<String, dynamic>>[]; // dueDate >= now
        final overdue = <Map<String, dynamic>>[];  // dueDate < now
        final undated = <Map<String, dynamic>>[];  // dueDate == null

        for (final acc in nonBank) {
          final dt = _getDueDate(acc);
          if (dt == null) {
            undated.add(acc);
          } else if (dt.isBefore(now)) {
            overdue.add(acc);
          } else {
            upcoming.add(acc);
          }
        }

        // Farthest out due date first for upcoming
        upcoming.sort((a, b) => _getDueDate(b)!.compareTo(_getDueDate(a)!));
        // For overdue, keep descending as well (least overdue first within the group)
        overdue.sort((a, b) => _getDueDate(b)!.compareTo(_getDueDate(a)!));

        sorted
          ..clear()
          ..addAll(upcoming)
          ..addAll(undated)
          ..addAll(overdue)
          ..addAll(bankAccounts);
        break;
      }
      case 'Most Overdue': {
        // Group non-bank accounts by overdue status and isolate banks
        final nonBank = sorted.where((acc) => _getTypeLower(acc) != 'bank account').toList();
        final bankAccounts = sorted.where((acc) => _getTypeLower(acc) == 'bank account').toList();

        final now = DateTime.now();
        final overdue = <Map<String, dynamic>>[];   // due < now or flagged overdue
        final upcoming = <Map<String, dynamic>>[];  // due >= now
        final undated = <Map<String, dynamic>>[];   // no due date and not flagged

        for (final acc in nonBank) {
          final dt = _getDueDate(acc);
          final flaggedOverdue = _isOverdue(acc);
          if (dt == null) {
            if (flaggedOverdue) {
              overdue.add(acc);
            } else {
              undated.add(acc);
            }
          } else if (dt.isBefore(now) || flaggedOverdue) {
            overdue.add(acc);
          } else {
            upcoming.add(acc);
          }
        }

        // Most overdue first: earliest due date first
        overdue.sort((a, b) => _getDueDate(a)!.compareTo(_getDueDate(b)!));
        // For upcoming, keep soonest first so farthest out (least overdue) ends up last
        upcoming.sort((a, b) => _getDueDate(a)!.compareTo(_getDueDate(b)!));

        sorted
          ..clear()
          ..addAll(overdue)
          ..addAll(upcoming)
          ..addAll(undated)
          ..addAll(bankAccounts);
        break;
      }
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

  static String _getTypeLower(Map<String, dynamic> account) {
    return (account['type'] as String?)?.toLowerCase().trim() ?? '';
  }

  static double _getInterestRate(Map<String, dynamic> account) {
    final rate = account['interestRate'];
    if (rate is num) return rate.toDouble();
    if (rate is String) return double.tryParse(rate) ?? 0.0;
    return 0.0;
  }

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



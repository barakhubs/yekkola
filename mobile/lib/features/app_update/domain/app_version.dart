/// Compares "major.minor.patch" versions (a build suffix like "+12" or "-staging" is ignored); a missing or
/// unreadable part counts as 0. Negative: [a] is older than [b].
int compareVersions(String a, String b) {
  List<int> parts(String v) {
    final core = v.trim().split(RegExp(r'[+\-\s]')).first;
    final numbers = core.split('.').map((p) => int.tryParse(p) ?? 0).toList();
    return [for (var i = 0; i < 3; i++) i < numbers.length ? numbers[i] : 0];
  }

  final (x, y) = (parts(a), parts(b));
  for (var i = 0; i < 3; i++) {
    if (x[i] != y[i]) return x[i].compareTo(y[i]);
  }
  return 0;
}

/// What the launch check decided (architecture §9 "Min app version").
class UpdateStatus {
  const UpdateStatus({required this.required, this.storeUrl});

  static const ok = UpdateStatus(required: false);

  /// This app is older than the minimum the platform still accepts: only the update screen shows.
  final bool required;

  /// Where the update button goes (the store listing), when staff set one.
  final String? storeUrl;
}

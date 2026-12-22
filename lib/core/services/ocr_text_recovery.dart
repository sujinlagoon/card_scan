/// Limited post-OCR recovery for non-contact words. Never guesses a person's
/// spelling, an email address, a web domain, a phone number or address digits.
/// The original recognizer output is retained separately for verification.
class OcrTextRecovery {
  static final _genericHeader = RegExp(
    r'^(?:business\s+car(?:d)?(?:\s+(?:design|template|mockup|sample))?|visiting\s+card(?:\s+(?:design|template|sample))?)$',
    caseSensitive: false,
  );
  static final _qualifiedRole = RegExp(
    r'^((?:(?:senior|junior|assistant|associate|regional|general|project|product|sales|marketing|operations|business|account|accounts|finance|technical|software|civil|mechanical|electrical|design|branch|service|customer|human|resources|hr|team|area|production|quality|site|office|store|plant)\s+){1,3})([A-Za-z0-9]{5,12})$',
    caseSensitive: false,
  );
  static const _roleWords = [
    'manager', 'director', 'engineer', 'coordinator', 'executive',
    'consultant', 'specialist', 'supervisor', 'designer', 'developer',
    'analyst', 'architect', 'officer', 'technician', 'representative',
    'accountant',
  ];

  String repairIdentityText(String original) {
    final lines = <String>[];
    for (final line in original.split(RegExp(r'[\r\n]+'))) {
      final trimmed = line.trim().replaceAll(RegExp(r'\s+'), ' ');
      // Template/screenshot headings are not person names or company names.
      if (trimmed.isEmpty || _genericHeader.hasMatch(trimmed)) {
        continue;
      }
      final match = _qualifiedRole.firstMatch(trimmed);
      if (match == null) {
        // Keep all actual contact characters exactly as recognized.
        lines.add(trimmed);
        continue;
      }
      final token = match.group(2)!;
      final lower = token.toLowerCase();
      if (_roleWords.contains(lower)) {
        lines.add(trimmed);
        continue;
      }
      final limit = token.length >= 7 ? 2 : 1;
      String? best;
      var distance = limit + 1;
      var tied = false;
      for (final role in _roleWords) {
        final edits = _editDistance(lower, role);
        if (edits < distance) {
          best = role;
          distance = edits;
          tied = false;
        } else if (edits == distance) {
          tied = true;
        }
      }
      if (best == null || tied || distance > limit) {
        lines.add(trimmed);
        continue;
      }
      final corrected = token == token.toUpperCase()
          ? best.toUpperCase()
          : token == token.toLowerCase()
              ? best
              : best[0].toUpperCase() + best.substring(1);
      lines.add('${match.group(1)}$corrected');
    }
    return lines.join('\n');
  }

  int _editDistance(String a, String b) {
    var previous = List<int>.generate(b.length + 1, (i) => i);
    for (var i = 1; i <= a.length; i++) {
      final row = List<int>.filled(b.length + 1, 0);
      row[0] = i;
      for (var j = 1; j <= b.length; j++) {
        final insert = row[j - 1] + 1;
        final delete = previous[j] + 1;
        final substitute = previous[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1);
        var minimum = insert < delete ? insert : delete;
        if (substitute < minimum) minimum = substitute;
        row[j] = minimum;
      }
      previous = row;
    }
    return previous.last;
  }
}

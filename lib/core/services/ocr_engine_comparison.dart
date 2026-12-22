import '../../models/business_card_model.dart';

/// The engines' confidence scales are not calibrated against one another.
/// Compare actual structured values instead of treating confidence as truth.
class OcrEngineComparison {
  const OcrEngineComparison({required this.agreements, required this.conflicts});

  final Map<String, String> agreements;
  final List<String> conflicts;

  static String _plain(String value) =>
      value.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();

  static String _phones(BusinessCardModel card) {
    final numbers = [
      card.primaryPhone, card.secondaryPhone,
    ].map((s) => s.replaceAll(RegExp(r'[^0-9+]'), ''))
        .where((s) => s.isNotEmpty).toSet().toList()..sort();
    return numbers.join('|');
  }

  static Map<String, String> values(BusinessCardModel card) => {
    'Name': _plain(card.fullName),
    'Designation': _plain(card.designation),
    'Company': _plain(card.companyName),
    'Phone': _phones(card),
    'Email': _plain(card.email),
    'Website': _plain(card.website),
    'Address': _plain(card.address),
  };

  static OcrEngineComparison compare(BusinessCardModel mlKit, BusinessCardModel paddle) {
    final left = values(mlKit);
    final right = values(paddle);
    final agreement = <String, String>{};
    final conflict = <String>[];
    for (final entry in left.entries) {
      final other = right[entry.key] ?? '';
      // Absence is not a conflicting claim. Keep an extracted value if the
      // other engine could not read it, but do not call it corroborated.
      if (entry.value.isEmpty || other.isEmpty) continue;
      if (entry.value == other) {
        agreement[entry.key] = entry.value;
      } else {
        conflict.add(entry.key);
      }
    }
    return OcrEngineComparison(agreements: agreement, conflicts: conflict);
  }

  double agreementBonus(BusinessCardModel card) {
    final actual = values(card);
    var bonus = 0.0;
    for (final entry in agreements.entries) {
      if (actual[entry.key] == entry.value) {
        bonus += (entry.key == 'Phone' || entry.key == 'Email') ? 5 : 2;
      }
    }
    return bonus;
  }
}

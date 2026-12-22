/// Structured representation of a scanned business card and its raw OCR text.
class BusinessCardModel {
  const BusinessCardModel({
    this.fullName = '',
    this.designation = '',
    this.companyName = '',
    this.primaryPhone = '',
    this.secondaryPhone = '',
    this.email = '',
    this.website = '',
    this.address = '',
    this.rawText = '',
    this.frontImagePath,
    this.backImagePath,
    this.ocrEngineSummary = '',
    this.ocrReviewFields = const [],
  });

  final String fullName;
  final String designation;
  final String companyName;
  final String primaryPhone;
  final String secondaryPhone;
  final String email;
  final String website;
  final String address;
  final String rawText;
  final String? frontImagePath;
  final String? backImagePath;
  final String ocrEngineSummary;
  final List<String> ocrReviewFields;

  bool get hasAnyStructuredField =>
      fullName.isNotEmpty ||
      designation.isNotEmpty ||
      companyName.isNotEmpty ||
      primaryPhone.isNotEmpty ||
      secondaryPhone.isNotEmpty ||
      email.isNotEmpty ||
      website.isNotEmpty ||
      address.isNotEmpty;

  BusinessCardModel copyWith({
    String? fullName,
    String? designation,
    String? companyName,
    String? primaryPhone,
    String? secondaryPhone,
    String? email,
    String? website,
    String? address,
    String? rawText,
    String? frontImagePath,
    String? backImagePath,
    String? ocrEngineSummary,
    List<String>? ocrReviewFields,
  }) {
    return BusinessCardModel(
      fullName: fullName ?? this.fullName,
      designation: designation ?? this.designation,
      companyName: companyName ?? this.companyName,
      primaryPhone: primaryPhone ?? this.primaryPhone,
      secondaryPhone: secondaryPhone ?? this.secondaryPhone,
      email: email ?? this.email,
      website: website ?? this.website,
      address: address ?? this.address,
      rawText: rawText ?? this.rawText,
      frontImagePath: frontImagePath ?? this.frontImagePath,
      backImagePath: backImagePath ?? this.backImagePath,
      ocrEngineSummary: ocrEngineSummary ?? this.ocrEngineSummary,
      ocrReviewFields: ocrReviewFields ?? this.ocrReviewFields,
    );
  }

  /// Formats non-empty fields into a clean plain-text block for clipboard copy.
  String toFormattedSummary() {
    final lines = <String>[
      if (fullName.trim().isNotEmpty) 'Name: ${fullName.trim()}',
      if (designation.trim().isNotEmpty) 'Title: ${designation.trim()}',
      if (companyName.trim().isNotEmpty) 'Company: ${companyName.trim()}',
      if (primaryPhone.trim().isNotEmpty) 'Phone: ${primaryPhone.trim()}',
      if (secondaryPhone.trim().isNotEmpty)
        'Secondary Phone: ${secondaryPhone.trim()}',
      if (email.trim().isNotEmpty) 'Email: ${email.trim()}',
      if (website.trim().isNotEmpty) 'Website: ${website.trim()}',
      if (address.trim().isNotEmpty) 'Address: ${address.trim()}',
    ];
    return lines.join('\n');
  }

  Map<String, String?> toMap() {
    return <String, String?>{
      'fullName': fullName,
      'designation': designation,
      'companyName': companyName,
      'primaryPhone': primaryPhone,
      'secondaryPhone': secondaryPhone,
      'email': email,
      'website': website,
      'address': address,
      'rawText': rawText,
      'frontImagePath': frontImagePath,
      'backImagePath': backImagePath,
    };
  }
}

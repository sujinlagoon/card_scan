import 'package:cunning_document_scanner/cunning_document_scanner.dart';
import 'package:flutter/foundation.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import '../../models/business_card_model.dart';

/// Isolated on-device service handling document edge-detection scanning,
/// ML Kit text recognition, and deterministic regex/heuristic field parsing.
class OcrService {
  static final RegExp _emailRegex = RegExp(
    r'[a-zA-Z0-9._%+\-]+@[a-zA-Z0-9.\-]+\.[a-zA-Z]{2,}',
  );

  static final RegExp _urlWithSchemeRegex = RegExp(
    r'https?:\/\/[^\s,;<>]+',
    caseSensitive: false,
  );

  static final RegExp _domainRegex = RegExp(
    r'(?:www\.)?[a-zA-Z0-9\-]+(?:\.[a-zA-Z0-9\-]+)*\.(?:com|org|net|io|co|ai|dev|app|tech|info|biz|edu|gov|me|in|uk|us|de|fr|ca|au|sg|ae|co\.[a-z]{2}|com\.[a-z]{2})(?:\/[^\s,;<>]*)?',
    caseSensitive: false,
  );

  static final RegExp _phoneCandidateRegex = RegExp(
    r'(?:\+?\d{1,3}[\s\-\.]?)?(?:\(?\d{2,5}\)?[\s\-\.]?){1,4}\d{2,5}',
  );

  static final RegExp _labelPrefixRegex = RegExp(
    r'^(?:e-?mail|mail|mob(?:ile)?|tel(?:ephone)?|ph(?:one)?|cell|office|direct|fax|web(?:site)?|url|addr(?:ess)?|m|t|o|p|e|w)\s*[:.\-]\s*',
    caseSensitive: false,
  );

  static final RegExp _designationKeywordsRegex = RegExp(
    r'\b(?:ceo|cto|cfo|coo|cmo|cio|ciso|vp|svp|evp|avp|vice\s+president|president|founder|co-founder|cofounder|director|managing\s+director|partner|principal|head\s+of|team\s+lead|tech\s+lead|lead|manager|senior|sr\.?|junior|jr\.?|engineer|developer|architect|designer|consultant|analyst|specialist|coordinator|executive|officer|associate|advisor|strategist|supervisor|accountant|attorney|advocate|doctor|professor|head)\b',
    caseSensitive: false,
  );

  static final RegExp _companyKeywordsRegex = RegExp(
    r'\b(?:inc\.?|llc|l\.l\.c\.?|ltd\.?|limited|pvt\.?|corp\.?|corporation|co\.?|group|technologies|technology|tech|solutions|systems|services|labs|studio|studios|enterprises|holdings|partners|consulting|digital|global|international|software|ventures|associates|healthcare|pharma|industries|logistics|bank|agency|media)\b',
    caseSensitive: false,
  );

  static final RegExp _addressKeywordsRegex = RegExp(
    r'\b(?:street|st\.?|avenue|ave\.?|road|rd\.?|boulevard|blvd\.?|lane|ln\.?|drive|dr\.?|suite|ste\.?|floor|flr\.?|fl\.?|building|bldg\.?|tower|park|plaza|square|sq\.?|sector|block|phase|nagar|marg|cross|main|highway|hwy|p\.?o\.?\s*box|apt|unit|level)\b',
    caseSensitive: false,
  );

  static final RegExp _postalCodeRegex = RegExp(
    r'(?:\b\d{5}(?:-\d{4})?\b|\b\d{3}\s?\d{3}\b|\b[A-Z]{1,2}\d[A-Z\d]?\s*\d[A-Z]{2}\b|\b[A-Z]\d[A-Z]\s*\d[A-Z]\d\b)',
    caseSensitive: false,
  );

  /// Opens the native document scanner (ML Kit on Android, VisionKit on iOS)
  /// to capture, perspective-correct, and crop a single business card side.
  ///
  /// Returns `null` if the user cancels.
  Future<String?> scanCardSide() async {
    final ScanResult? result = await CunningDocumentScanner.scanDocuments(
      noOfPages: 1,
      scannerSource: ScannerSource.cameraAndGallery,
      output: ScanOutput.images,
      androidScannerMode: AndroidScannerMode.full,
      iosScannerOptions: IosScannerOptions(
        imageFormat: IosImageFormat.jpg,
        jpgCompressionQuality: 0.92,
      ),
    );

    if (result == null || result.images.isEmpty) {
      return null;
    }
    return result.images.first;
  }

  /// Removes temporary files cached by the document scanner plugin.
  Future<void> cleanScannerCache() async {
    try {
      await CunningDocumentScanner.cleanCache();
    } catch (error) {
      debugPrint('Failed to clean scanner cache: $error');
    }
  }

  /// Runs on-device ML Kit OCR on the front (and optional back) card image
  /// and parses the combined text into a structured [BusinessCardModel].
  Future<BusinessCardModel> processCardImages({
    required String frontImagePath,
    String? backImagePath,
  }) async {
    final textRecognizer = TextRecognizer(
      script: TextRecognitionScript.latin,
    );

    try {
      final frontInput = InputImage.fromFilePath(frontImagePath);
      final frontResult = await textRecognizer.processImage(frontInput);
      final frontText = frontResult.text.trim();

      String backText = '';
      if (backImagePath != null && backImagePath.trim().isNotEmpty) {
        final backInput = InputImage.fromFilePath(backImagePath);
        final backResult = await textRecognizer.processImage(backInput);
        backText = backResult.text.trim();
      }

      return parseBusinessCardText(
        frontText: frontText,
        backText: backText,
        frontImagePath: frontImagePath,
        backImagePath: backImagePath,
      );
    } finally {
      await textRecognizer.close();
    }
  }

  /// Pure deterministic parser converting raw front/back OCR text into
  /// structured business card fields. Exposed for direct unit testing.
  BusinessCardModel parseBusinessCardText({
    required String frontText,
    String backText = '',
    String? frontImagePath,
    String? backImagePath,
  }) {
    final trimmedFront = frontText.trim();
    final trimmedBack = backText.trim();
    final combinedRawText = _formatRawText(trimmedFront, trimmedBack);

    final frontLines = _splitCleanLines(trimmedFront);
    final backLines = _splitCleanLines(trimmedBack);
    final allLines = <String>[...frontLines, ...backLines];

    if (allLines.isEmpty) {
      return BusinessCardModel(
        rawText: combinedRawText,
        frontImagePath: frontImagePath,
        backImagePath: backImagePath,
      );
    }

    final email = _extractEmail(allLines);
    final website = _extractWebsite(allLines, email: email);
    final phones = _extractPhones(allLines);
    final primaryPhone = phones.isNotEmpty ? phones[0] : '';
    final secondaryPhone = phones.length > 1 ? phones[1] : '';

    final addressLines = _extractAddressLines(allLines);
    final address = _joinAddressLines(addressLines);

    final consumedLines = <String>{
      ...addressLines,
    };

    // Identify remaining candidate lines for name, designation, and company.
    final frontCandidates = _filterDescriptiveCandidates(
      frontLines,
      consumedLines: consumedLines,
    );
    final backCandidates = _filterDescriptiveCandidates(
      backLines,
      consumedLines: consumedLines,
    );
    final allCandidates = <String>[...frontCandidates, ...backCandidates];

    final emailDomainToken = _extractBrandTokenFromEmailOrWeb(email, website);

    String designation = '';
    String companyName = '';
    String fullName = '';

    // 1. Handle combined "Name | Title" or "Name - Title" lines if present.
    final expandedCandidates = <String>[];
    for (final line in allCandidates) {
      if (line.contains('|') && !_looksLikeCompany(line, emailDomainToken)) {
        final parts = line
            .split('|')
            .map((part) => part.trim())
            .where((part) => part.isNotEmpty)
            .toList();
        if (parts.length == 2 &&
            (_looksLikeDesignation(parts[1]) || _looksLikeName(parts[0]))) {
          expandedCandidates.addAll(parts);
          continue;
        }
      }
      expandedCandidates.add(line);
    }

    // 2. Extract designation.
    for (final line in expandedCandidates) {
      if (_looksLikeDesignation(line) &&
          !_looksLikeCompany(line, emailDomainToken)) {
        designation = _stripLabelPrefix(line);
        break;
      }
    }

    // 3. Extract company name (prefer explicit company keywords or domain match).
    for (final line in expandedCandidates) {
      final cleaned = _stripLabelPrefix(line);
      if (cleaned == designation) continue;
      if (_looksLikeCompany(cleaned, emailDomainToken)) {
        companyName = cleaned;
        break;
      }
    }

    // 4. Extract full name (prefer front candidates that are human names).
    for (final line in expandedCandidates) {
      final cleaned = _stripLabelPrefix(line);
      if (cleaned == designation || cleaned == companyName) continue;
      if (_looksLikeName(cleaned)) {
        fullName = cleaned;
        break;
      }
    }

    // 5. Fallback for designation if a line matched both company & title keywords.
    if (designation.isEmpty) {
      for (final line in expandedCandidates) {
        final cleaned = _stripLabelPrefix(line);
        if (cleaned == fullName || cleaned == companyName) continue;
        if (_looksLikeDesignation(cleaned)) {
          designation = cleaned;
          break;
        }
      }
    }

    // 6. Fallback for company name (e.g. concise brand header with no suffix).
    if (companyName.isEmpty) {
      for (final line in expandedCandidates) {
        final cleaned = _stripLabelPrefix(line);
        if (cleaned == fullName || cleaned == designation) continue;
        if (_isPlausibleCompanyFallback(cleaned)) {
          companyName = cleaned;
          break;
        }
      }
    }

    return BusinessCardModel(
      fullName: fullName,
      designation: designation,
      companyName: companyName,
      primaryPhone: primaryPhone,
      secondaryPhone: secondaryPhone,
      email: email,
      website: website,
      address: address,
      rawText: combinedRawText,
      frontImagePath: frontImagePath,
      backImagePath: backImagePath,
    );
  }

  String _formatRawText(String frontText, String backText) {
    if (frontText.isEmpty && backText.isEmpty) {
      return '';
    }
    if (backText.isEmpty) {
      return frontText;
    }
    if (frontText.isEmpty) {
      return backText;
    }
    return '--- Front Side ---\n$frontText\n\n--- Back Side ---\n$backText';
  }

  List<String> _splitCleanLines(String text) {
    if (text.isEmpty) return const <String>[];
    return text
        .split(RegExp(r'\r?\n'))
        .map((line) => line.replaceAll(RegExp(r'\s+'), ' ').trim())
        .where((line) => line.isNotEmpty)
        .toList();
  }

  String _stripLabelPrefix(String line) {
    return line.replaceFirst(_labelPrefixRegex, '').trim();
  }

  String _extractEmail(List<String> lines) {
    for (final line in lines) {
      final match = _emailRegex.firstMatch(line);
      if (match != null) {
        return match.group(0)!.trim();
      }
    }
    return '';
  }

  String _extractWebsite(List<String> lines, {required String email}) {
    for (final line in lines) {
      // Remove email substrings so email domains do not trigger false websites.
      final sanitized = line.replaceAll(_emailRegex, ' ').trim();
      if (sanitized.isEmpty) continue;

      final schemeMatch = _urlWithSchemeRegex.firstMatch(sanitized);
      if (schemeMatch != null) {
        return _cleanTrailingUrlPunctuation(schemeMatch.group(0)!);
      }

      final domainMatch = _domainRegex.firstMatch(sanitized);
      if (domainMatch != null) {
        final candidate = _cleanTrailingUrlPunctuation(domainMatch.group(0)!);
        if (email.isEmpty ||
            !email.toLowerCase().endsWith('@${candidate.toLowerCase()}')) {
          return candidate;
        }
        // If line explicitly says "Web: company.com" or starts with www., keep it.
        if (RegExp(r'^(?:web|url|www\.)', caseSensitive: false)
                .hasMatch(sanitized) ||
            candidate.toLowerCase().startsWith('www.')) {
          return candidate;
        }
        return candidate;
      }
    }
    return '';
  }

  String _cleanTrailingUrlPunctuation(String url) {
    return url.replaceAll(RegExp(r'[.,;:)\]]+$'), '').trim();
  }

  List<String> _extractPhones(List<String> lines) {
    final results = <String>[];
    final seenNormalized = <String>{};

    for (final line in lines) {
      // Skip lines that are clearly street addresses with ZIP/PIN codes unless
      // they explicitly start with a phone label or contain a `+` phone prefix.
      final hasPhoneLabel = RegExp(
        r'\b(?:mob(?:ile)?|tel(?:ephone)?|ph(?:one)?|cell|office|direct|call|whatsapp|m|t|p)\s*[:.\-]',
        caseSensitive: false,
      ).hasMatch(line);

      if (!hasPhoneLabel &&
          _addressKeywordsRegex.hasMatch(line) &&
          !line.contains('+')) {
        continue;
      }

      // Split dual-number lines such as "M: +91 98765 43210 / O: 022 4000 1234"
      final segments = line.split(RegExp(r'[/|;,]'));
      for (final segment in segments) {
        final cleanedSegment = segment.replaceAll(_emailRegex, ' ');
        for (final match in _phoneCandidateRegex.allMatches(cleanedSegment)) {
          final rawCandidate = match.group(0)!.trim();
          final digitsOnly = rawCandidate.replaceAll(RegExp(r'\D'), '');

          // Valid phone numbers typically have 7 to 15 digits.
          if (digitsOnly.length < 7 || digitsOnly.length > 15) {
            continue;
          }

          // Reject year ranges like 2020-2025 or 1998 - 2024.
          if (RegExp(r'^(?:19|20)\d{2}[\s\-]+(?:19|20)\d{2}$')
              .hasMatch(rawCandidate)) {
            continue;
          }

          // Reject standalone 7-8 digit sequences without separators or '+' if
          // they sit inside an address line without a phone label.
          if (!hasPhoneLabel &&
              !rawCandidate.contains('+') &&
              !rawCandidate.contains('-') &&
              !rawCandidate.contains('(') &&
              !rawCandidate.contains(' ') &&
              digitsOnly.length < 8) {
            continue;
          }

          final normalizedKey = digitsOnly.length > 10
              ? digitsOnly.substring(digitsOnly.length - 10)
              : digitsOnly;

          if (seenNormalized.add(normalizedKey)) {
            results.add(rawCandidate);
          }
          if (results.length >= 2) {
            return results;
          }
        }
      }
    }

    return results;
  }

  List<String> _extractAddressLines(List<String> lines) {
    final addressIndices = <int>{};

    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      if (_emailRegex.hasMatch(line) || _urlWithSchemeRegex.hasMatch(line)) {
        continue;
      }
      if (_looksLikePurePhoneLine(line)) {
        continue;
      }

      final hasExplicitAddrLabel = RegExp(
        r'^(?:addr(?:ess)?|location|office|hq)\s*[:.\-]',
        caseSensitive: false,
      ).hasMatch(line);

      final hasAddressKeyword = _addressKeywordsRegex.hasMatch(line);
      final hasPostalCode = _postalCodeRegex.hasMatch(line);
      final hasCityStateComma = RegExp(
        r'^[A-Za-z.\s]+,\s*[A-Za-z.\s]{2,}(?:\s+\d{4,6})?$',
      ).hasMatch(line);

      if (hasExplicitAddrLabel ||
          hasAddressKeyword ||
          hasPostalCode ||
          hasCityStateComma) {
        addressIndices.add(i);
      }
    }

    if (addressIndices.isEmpty) {
      return const <String>[];
    }

    // Bridge single-line gaps between two address lines (e.g. street -> city/area -> zip).
    final sorted = addressIndices.toList()..sort();
    for (var k = 0; k < sorted.length - 1; k++) {
      if (sorted[k + 1] - sorted[k] == 2) {
        final middleIndex = sorted[k] + 1;
        final middleLine = lines[middleIndex];
        if (!_emailRegex.hasMatch(middleLine) &&
            !_looksLikePurePhoneLine(middleLine) &&
            !_looksLikeDesignation(middleLine)) {
          addressIndices.add(middleIndex);
        }
      }
    }

    final finalSorted = addressIndices.toList()..sort();
    return finalSorted.map((index) => lines[index]).toList();
  }

  String _joinAddressLines(List<String> addressLines) {
    if (addressLines.isEmpty) return '';
    return addressLines
        .map((line) => _stripLabelPrefix(line).replaceAll(RegExp(r',$'), ''))
        .where((line) => line.isNotEmpty)
        .join(', ');
  }

  List<String> _filterDescriptiveCandidates(
    List<String> lines, {
    required Set<String> consumedLines,
  }) {
    final candidates = <String>[];
    for (final line in lines) {
      if (consumedLines.contains(line)) continue;
      if (_emailRegex.hasMatch(line)) continue;
      if (_urlWithSchemeRegex.hasMatch(line)) continue;
      if (_domainRegex.hasMatch(line) && !line.contains(' ')) continue;
      if (_looksLikePurePhoneLine(line)) continue;
      if (line.startsWith('@')) continue;

      final stripped = _stripLabelPrefix(line);
      if (stripped.isEmpty) continue;
      candidates.add(stripped);
    }
    return candidates;
  }

  bool _looksLikePurePhoneLine(String line) {
    final stripped = _stripLabelPrefix(line);
    if (stripped.isEmpty) return false;
    final digits = stripped.replaceAll(RegExp(r'\D'), '');
    final letters = stripped.replaceAll(RegExp(r'[^a-zA-Z]'), '');
    if (digits.length >= 7 && letters.length <= 4) {
      return true;
    }
    if (RegExp(
      r'^(?:mob(?:ile)?|tel(?:ephone)?|ph(?:one)?|cell|fax)\s*[:.\-]',
      caseSensitive: false,
    ).hasMatch(line)) {
      return digits.length >= 7;
    }
    return false;
  }

  String _extractBrandTokenFromEmailOrWeb(String email, String website) {
    String host = '';
    if (email.contains('@')) {
      host = email.split('@').last.toLowerCase();
    } else if (website.isNotEmpty) {
      host = website
          .toLowerCase()
          .replaceFirst(RegExp(r'^https?:\/\/'), '')
          .replaceFirst(RegExp(r'^www\.'), '')
          .split('/')
          .first;
    }
    if (host.isEmpty) return '';
    final segments = host.split('.');
    if (segments.isEmpty) return '';
    final root = segments.first;
    const genericProviders = <String>{
      'gmail',
      'yahoo',
      'outlook',
      'hotmail',
      'icloud',
      'proton',
      'protonmail',
      'live',
      'msn',
    };
    if (genericProviders.contains(root) || root.length < 3) {
      return '';
    }
    return root;
  }

  bool _looksLikeDesignation(String line) {
    return _designationKeywordsRegex.hasMatch(line);
  }

  bool _looksLikeCompany(String line, String domainToken) {
    if (_companyKeywordsRegex.hasMatch(line)) {
      return true;
    }
    if (domainToken.isNotEmpty) {
      final normalizedLine =
          line.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
      if (normalizedLine.contains(domainToken)) {
        return true;
      }
    }
    return false;
  }

  bool _looksLikeName(String line) {
    if (line.length < 3 || line.length > 45) return false;
    if (RegExp(r'\d').hasMatch(line)) return false;
    if (line.contains('@') || line.contains('http') || line.contains('/')) {
      return false;
    }
    final words = line.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    if (words.isEmpty || words.length > 4) return false;
    // Require predominantly alphabetic name characters.
    return RegExp(r"^[A-Za-z.\-'\s]+$").hasMatch(line);
  }

  bool _isPlausibleCompanyFallback(String line) {
    if (line.length < 2 || line.length > 50) return false;
    if (line.contains('@') || _looksLikePurePhoneLine(line)) return false;
    return true;
  }
}

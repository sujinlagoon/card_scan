import '../../models/business_card_model.dart';

/// Conservative, deterministic parsing of OCR text. Empty fields stay empty
/// when there is not enough evidence; the review screen remains editable.
class BusinessCardParser {
  static final _email = RegExp(
    r'[A-Z0-9._%+\-]+\s*@\s*[A-Z0-9\-]+(?:\s*\.\s*[A-Z0-9\-]+)*\s*\.\s*[A-Z]{2,63}\b',
    caseSensitive: false,
  );
  static final _website = RegExp(
    r'(?<![\w@.])(?:https?://)?(?:[a-z0-9](?:[a-z0-9-]*[a-z0-9])?\.)+(?:[a-z]{2,63})(?::\d{2,5})?(?:/[^\s,;<>]*)?(?![\w.])',
    caseSensitive: false,
  );
  static final _knownTld = RegExp(
    r'^(?:[a-z]{2}|com|org|net|info|biz|tech|cloud|online|digital|website|shop|store|solutions|company|design|agency|app|dev|travel|education|services|global|museum|name|pro)$',
    caseSensitive: false,
  );
  static final _phone = RegExp(r'(?<![\w+])(?:\+|00)?(?:\(\d{1,5}\)|\d)[\d() .\-]{5,35}\d(?!\w)');
  static final _phoneLabel = RegExp(
    r'\b(?:mobile|mob|cell|phone|ph|tel(?:ephone)?|direct|office|call|whatsapp|wa|fax|m|t|p|o|f)\s*[:.\-]?\s*(?=\+|\d|\()',
    caseSensitive: false,
  );
  static final _nonPhoneLabel = RegExp(
    r'\b(?:fax|f|gstin|gst|cin|pan|reg(?:istration)?|license|licence|account|a/c|ifsc|est(?:ablished)?|pin|zip|postal code)\s*[:.\-]?\s*(?=\+|\d|\(|[A-Z]{2}\d)',
    caseSensitive: false,
  );
  static final _role = RegExp(
    r'\b(?:ceo|cto|cfo|coo|cmo|cio|ciso|md|vp|svp|evp|avp|president|founder|co[- ]?founder|director|proprietor|owner|partner|principal|head|lead|manager|engineer(?:ing)?|developer|architect|designer|consultant|analyst|specialist|coordinator|executive|officer|advisor|adviser|strategist|supervisor|accountant|attorney|advocate|doctor|professor|dentist|agent|representative|technician|recruiter|chairman|chairperson)\b',
    caseSensitive: false,
  );
  static final _legal = RegExp(
    r'\b(?:pvt\.?\s*(?:ltd\.?|limited)|private\s+limited|ltd\.?|limited|inc\.?|llc|llp|corp\.?|corporation|gmbh|plc|pte\.?\s*ltd\.?|co\.?\s*kg)\b',
    caseSensitive: false,
  );
  static final _business = RegExp(
    r'\b(?:technologies|technology|tech|solutions|systems|services|labs|studios?|enterprises|holdings|partners|consulting|digital|global|international|software|ventures|associates|healthcare|pharma|industries|logistics|bank|agency|media|group|traders|exports|imports|construction|hospital|clinic|school|university|engineering|works|company)\b',
    caseSensitive: false,
  );
  static final _addressWord = RegExp(
    r'\b(?:street|avenue|road|boulevard|lane|drive|suite|floor|building|tower|park|plaza|square|sector|block|phase|nagar|marg|cross|main|highway|p\.?\s*o\.?\s*box|apt|unit|level|colony|district|layout|complex|industrial estate)\b',
    caseSensitive: false,
  );
  static final _shortAddress = RegExp(
    r'\b(?:st|rd|ave|ln|blvd|flr|bldg|ste|hwy)\.?\b',
    caseSensitive: false,
  );
  static final _postal = RegExp(
    r'(?:\b\d{5}(?:-\d{4})?\b|\b\d{3}\s?\d{3}\b|\b[A-Z]{1,2}\d[A-Z\d]?\s*\d[A-Z]{2}\b|\b[A-Z]\d[A-Z]\s*\d[A-Z]\d\b)',
    caseSensitive: false,
  );
  static final _personLabel = RegExp(r'^(?:full\s+name|contact\s+person|name)\s*[:\-]\s*', caseSensitive: false);
  static final _roleLabel = RegExp(r'^(?:designation|job\s+title|title|position|role)\s*[:\-]\s*', caseSensitive: false);
  static final _companyLabel = RegExp(r'^(?:company(?:\s+name)?|organisation|organization|firm|business)\s*[:\-]\s*', caseSensitive: false);
  static final _addressLabel = RegExp(r'^(?:address|addr|location|office\s+address|registered\s+office|hq)\s*[:\-]\s*', caseSensitive: false);
  static final _genericMail = {'gmail', 'googlemail', 'yahoo', 'outlook', 'hotmail', 'icloud', 'proton', 'protonmail', 'live', 'msn', 'rediffmail', 'aol', 'mail', 'ymail'};
  static final _tagline = RegExp(
    r'\b(?:welcome|quality|excellence|innovation|innovating|your trusted|we provide|we deliver|since|established|follow us|connect with us|all rights reserved|scan (?:me|qr)|contact us|visit us|thank you|speciali[sz]ing|authorized dealer)\b',
    caseSensitive: false,
  );
  static final _honorific = RegExp(r'^(?:mr|mrs|ms|miss|dr|prof|shri|sri|er)\.?\s+', caseSensitive: false);

  BusinessCardModel parse({
    required String frontText,
    String backText = '',
    String? frontImagePath,
    String? backImagePath,
  }) {
    final front = _lines(frontText);
    final back = _lines(backText);
    final lines = [...front, ...back];
    final email = _firstEmail(lines);
    final website = _firstWebsite(lines);
    final phones = _phones(lines);
    final addresses = <dynamic>{
      ..._addresses(front),
      ..._addresses(back),
    }.toList();

    final candidates = <_Candidate>[];
    for (var side = 0; side < 2; side++) {
      final sideLines = side == 0 ? front : back;
      for (var i = 0; i < sideLines.length; i++) {
        final line = sideLines[i];
        if (addresses.contains(line)) continue;
        if (_email.hasMatch(line) || _websites(line).isNotEmpty ||
            _phone.hasMatch(line) || _nonPhoneLabel.hasMatch(line) ||
            line.startsWith('@') ||
            RegExp(r'^(?:e-?mail|website|web|mobile|tel|phone|fax|address)\s*[:.\-]?$', caseSensitive: false).hasMatch(line)) {
          continue;
        }
        if (_tagline.hasMatch(line) && !_personLabel.hasMatch(line) &&
            !_companyLabel.hasMatch(line) && !_roleLabel.hasMatch(line)) {
          continue;
        }
        for (final part in _splitIdentity(line)) {
          candidates.add(_Candidate(part, side, i));
        }
      }
    }

    String designation = '';
    _Candidate? roleLine;
    var bestRole = 0;
    for (final c in candidates) {
      final t = c.text;
      final explicit = _roleLabel.hasMatch(t);
      if (!explicit && (!_role.hasMatch(t) || _legal.hasMatch(t) ||
          _companyLabel.hasMatch(t) || _personLabel.hasMatch(t))) {
        continue;
      }
      // "Engineering Solutions" is usually a company, not a title.
      if (!explicit && RegExp(r'\b(?:solutions|services|systems|technologies|industries)\s*$', caseSensitive: false).hasMatch(t)) continue;
      final score = (explicit ? 30 : 12) + (c.side == 0 ? 2 : 0);
      if (score > bestRole) {
        designation = t.replaceFirst(_roleLabel, '').trim();
        roleLine = c;
        bestRole = score;
      }
    }

    final brand = _brandToken(website, email);
    _Candidate? companyLine;
    String company = '';
    var bestCompany = 0;
    for (final c in candidates) {
      if (c == roleLine || _personLabel.hasMatch(c.text) || _roleLabel.hasMatch(c.text)) continue;
      final t = c.text;
      final explicit = _companyLabel.hasMatch(t);
      final brandMatch = brand.isNotEmpty && _key(t).contains(brand) &&
          (email.isEmpty || _key(email.split('@').first) != _key(t));
      final legal = _legal.hasMatch(t);
      final business = _business.hasMatch(t) && !_role.hasMatch(t);
      if (!explicit && !legal && !brandMatch && !business) continue;
      if (!explicit && !legal && _role.hasMatch(t)) continue;
      final score = (explicit ? 45 : 0) + (legal ? 20 : 0) +
          (brandMatch ? 16 : 0) + (business ? 9 : 0) + (c.side == 0 ? 1 : 0);
      if (score > bestCompany) {
        companyLine = c;
        company = t.replaceFirst(_companyLabel, '').trim();
        bestCompany = score;
      }
    }

    final emailLocal = email.isEmpty ? '' : email.split('@').first;
    _Candidate? nameLine;
    var name = '';
    var bestName = 0;
    for (final c in candidates) {
      if (c == roleLine || c == companyLine || _companyLabel.hasMatch(c.text) || _roleLabel.hasMatch(c.text)) continue;
      final explicit = _personLabel.hasMatch(c.text);
      final t = c.text.replaceFirst(_personLabel, '').trim();
      if (!explicit && (!_looksLikeName(t) || _role.hasMatch(t) ||
          _legal.hasMatch(t) || _business.hasMatch(t))) {
        continue;
      }
      final words = t.replaceFirst(_honorific, '').split(RegExp(r'\s+'));
      final local = _key(emailLocal);
      final nameKey = _key(t.replaceFirst(_honorific, ''));
      final matchesEmail = local.length >= 3 && (local == nameKey ||
          words.any((w) => _key(w).length >= 3 && local.contains(_key(w))));
      final nearRole = roleLine != null && c.side == roleLine.side &&
          (c.index - roleLine.index).abs() <= 1;
      // Unlabelled single-word brands and taglines are not automatically names.
      if (!explicit && words.length == 1 && !matchesEmail && !nearRole) continue;
      if (!explicit && companyLine == null && roleLine == null && !matchesEmail &&
          !(phones.isNotEmpty && candidates.length == 1 && words.length >= 2)) {
        continue;
      }
      final score = (explicit ? 50 : 0) + (matchesEmail ? 24 : 0) +
          (nearRole ? 12 : 0) + (c.side == 0 ? 4 : 0) +
          (_honorific.hasMatch(t) ? 6 : 0) +
          (words.length >= 2 ? 4 : 0) +
          (t != t.toUpperCase() ? 2 : 0);
      if (score > bestName) {
        nameLine = c;
        name = t;
        bestName = score;
      }
    }

    // A compact uppercase logo/header may be a brand when a separate
    // person and role are already identified. Do not assign a random line.
    if (company.isEmpty && nameLine != null && roleLine != null) {
      for (final c in candidates) {
        if (c == nameLine || c == roleLine || c.side != 0 ||
            c.index > nameLine.index || c.text.length < 3 ||
            c.text.length > 40 || c.text != c.text.toUpperCase() ||
            !RegExp(r'[A-Z]').hasMatch(c.text) ||
            RegExp(r'\d').hasMatch(c.text)) {
          continue;
        }
        company = c.text;
        break;
      }
    }

    return BusinessCardModel(
      fullName: name, designation: designation, companyName: company,
      primaryPhone: phones.isEmpty ? '' : phones.first,
      secondaryPhone: phones.length < 2 ? '' : phones[1],
      email: email, website: website,
      address: addresses.map((s) => s.replaceFirst(_addressLabel, '').replaceFirst(RegExp(r',$'), '').trim()).join(', '),
      rawText: _raw(frontText, backText),
      frontImagePath: frontImagePath, backImagePath: backImagePath,
    );
  }

  String _raw(String front, String back) {
    final f = front.trim(), b = back.trim();
    if (f.isEmpty) return b;
    if (b.isEmpty) return f;
    return '--- Front Side ---\n$f\n\n--- Back Side ---\n$b';
  }

  List<String> _lines(String text) => text
      .replaceAll(RegExp(r'[\u2010-\u2014\u2212]'), '-')
      .split(RegExp(r'[\r\n]+|\s*\|\s*|\s+•\s+'))
      .map((s) => s.replaceAll(RegExp(r'\s+'), ' ').trim())
      .where((s) => s.isNotEmpty).toList();

  List<String> _splitIdentity(String line) {
    final parts = line.split(RegExp(r'\s*\|\s*|\s+-\s+|\s+•\s+'));
    if (parts.length > 1 && parts.any((p) => _role.hasMatch(p) ||
        _roleLabel.hasMatch(p) || _personLabel.hasMatch(p) || _companyLabel.hasMatch(p))) {
      return parts.map((p) => p.trim()).where((p) => p.isNotEmpty).toList();
    }
    return [line];
  }

  String _firstEmail(List<String> lines) {
    // Recover OCR-inserted spaces around the @ and domain dots.
    for (final line in lines) {
      final match = _email.firstMatch(line);
      if (match != null) return match.group(0)!.replaceAll(RegExp(r'\s+'), '');
    }
    return '';
  }

  List<String> _websites(String line) {
    final cleaned = line.replaceAll(_email, ' ').replaceAll(RegExp(r'\bwww\s*\.\s*', caseSensitive: false), 'www.');
    final result = <String>[];
    for (final m in _website.allMatches(cleaned)) {
      final url = m.group(0)!.replaceFirst(RegExp(r'[.,;:)\]]+$'), '');
      final host = url.replaceFirst(RegExp(r'^https?://', caseSensitive: false), '').split('/').first.split(':').first;
      if (!_knownTld.hasMatch(host.split('.').last) &&
          !url.toLowerCase().startsWith('http') && !host.toLowerCase().startsWith('www.')) {
        continue;
      }
      result.add(url);
    }
    return result;
  }

  String _firstWebsite(List<String> lines) {
    String bare = '';
    for (final l in lines) {
      for (final url in _websites(l)) {
        if (url.toLowerCase().startsWith('http') || url.toLowerCase().startsWith('www.') ||
            RegExp(r'\b(?:web(?:site)?|url)\s*[:.]', caseSensitive: false).hasMatch(l)) {
          return url;
        }
        if (bare.isEmpty) bare = url;
      }
    }
    return bare;
  }

  List<String> _phones(List<String> lines) {
    final values = <({String display, String key, int rank})>[];
    for (final line in lines) {
      final contactLine = line.replaceAll(_email, ' ').replaceAll(_website, ' ');
      final pieces = contactLine.split(RegExp(r'[/|;,•]'));
      for (final piece in pieces) {
        // Split "Mobile ... Tel ... Fax ..." even without punctuation separators.
        final labels = _phoneLabel.allMatches(piece).toList();
        final chunks = <String>[];
        if (labels.isEmpty) {
          chunks.add(piece);
        } else {
          if (labels.first.start > 0) chunks.add(piece.substring(0, labels.first.start));
          for (var i = 0; i < labels.length; i++) {
            chunks.add(piece.substring(labels[i].start,
                i + 1 < labels.length ? labels[i + 1].start : piece.length));
          }
        }
        for (final chunk in chunks) {
          if (_nonPhoneLabel.hasMatch(chunk)) continue;
          final label = _phoneLabel.firstMatch(chunk);
          final isLabelled = label != null;
          final addressLike = _isAddress(line) || _addressLabel.hasMatch(line);
          if (!isLabelled && addressLike && !chunk.contains('+')) continue;
          if (!isLabelled && RegExp(r'\b(?:no\.?|gstin|cin|pan|pin|zip|reg|est)\b', caseSensitive: false).hasMatch(chunk)) continue;
          for (final m in _phone.allMatches(chunk)) {
            final raw = m.group(0)!.trim();
            final digits = raw.replaceAll(RegExp(r'\D'), '');
            if (digits.length < (isLabelled ? 7 : 8) || digits.length > 15) continue;
            if (RegExp(r'^(?:19|20)\d{2}[ -]+(?:19|20)\d{2}$').hasMatch(raw) ||
                RegExp(r'^\d{4}-\d{2}-\d{2}$|^\d{2}-\d{2}-\d{4}$').hasMatch(raw)) {
              continue;
            }
            if (!isLabelled && !raw.startsWith('+') &&
                RegExp(r'[A-Za-z]').hasMatch(chunk.replaceRange(m.start, m.end, ''))) {
              continue;
            }
            final key = raw.startsWith('00') ? digits.substring(2) : digits;
            final mobile = label != null && RegExp(r'^(?:m(?:ob(?:ile)?)?|cell|whatsapp|wa)\b', caseSensitive: false).hasMatch(label.group(0)!);
            final rank = mobile ? 3 : (isLabelled ? 2 : 1);
            final duplicate = values.indexWhere((v) => v.key == key ||
                // Deduplicate Indian local and +91 forms only (no arbitrary last-10 truncation).
                (key.length == 12 && key.startsWith('91') && v.key.length == 10 && key.substring(2) == v.key) ||
                (v.key.length == 12 && v.key.startsWith('91') && key.length == 10 && v.key.substring(2) == key));
            if (duplicate < 0) {
              values.add((display: raw, key: key, rank: rank));
            } else if (rank > values[duplicate].rank ||
                (rank == values[duplicate].rank && raw.startsWith('+') && !values[duplicate].display.startsWith('+'))) {
              values[duplicate] = (display: raw, key: key, rank: rank);
            }
          }
        }
      }
    }
    // Stable priority without relying on sort stability.
    return [for (final rank in [3, 2, 1]) ...values.where((v) => v.rank == rank).map((v) => v.display)];
  }

  bool _isAddress(String line) {
    if (_addressLabel.hasMatch(line)) return true;
    if (_email.hasMatch(line) || _websites(line).isNotEmpty ||
        _phoneLabel.hasMatch(line) || _legal.hasMatch(line)) {
      return false;
    }
    if (RegExp(r'^(?:pin|zip|postal code)\s*[:.\-]?\s*\d{5,6}$', caseSensitive: false).hasMatch(line)) return true;
    if (_nonPhoneLabel.hasMatch(line)) return false;
    final hasDigit = RegExp(r'\d').hasMatch(line);
    if (_role.hasMatch(line) && !hasDigit) return false;
    if (_addressWord.hasMatch(line) && (hasDigit || line.contains(',') ||
        RegExp(r'\b(?:road|street|avenue|lane|nagar|marg|colony|layout|floor|sector)\s*$', caseSensitive: false).hasMatch(line))) {
      return true;
    }
    if (_shortAddress.hasMatch(line) && (hasDigit || line.contains(','))) return true;
    if (_postal.hasMatch(line) && RegExp(r'[A-Za-z]').hasMatch(line)) return true;
    if (_postal.hasMatch(line) && RegExp(r'^\d{5,6}$').hasMatch(line)) return true;
    return false;
  }

  List<String> _addresses(List<String> lines) {
    final indices = <int>{};
    for (var i = 0; i < lines.length; i++) {
      final l = lines[i];
      if (_isAddress(l) && !_personLabel.hasMatch(l) && !_companyLabel.hasMatch(l) && !_roleLabel.hasMatch(l)) indices.add(i);
    }
    final anchors = indices.toList()..sort();
    for (var i = 0; i < anchors.length - 1; i++) {
      if (anchors[i + 1] - anchors[i] == 2) {
        final j = anchors[i] + 1;
        final l = lines[j];
        if (!_email.hasMatch(l) && _websites(l).isEmpty && !_phone.hasMatch(l) &&
            !_role.hasMatch(l) && !_business.hasMatch(l) && !_legal.hasMatch(l) &&
            !_personLabel.hasMatch(l) && !_companyLabel.hasMatch(l) &&
            (l.contains(',') || !_looksLikeName(l))) {
          indices.add(j);
        }
      }
    }
    // Include directly adjacent city/state/country continuations after an
    // address anchor, but avoid freely consuming person/company lines.
    for (final i in anchors) {
      final j = i + 1;
      if (j >= lines.length) continue;
      final l = lines[j];
      if (_email.hasMatch(l) || _websites(l).isNotEmpty || _phone.hasMatch(l) ||
          _role.hasMatch(l) || _business.hasMatch(l) || _legal.hasMatch(l) ||
          _personLabel.hasMatch(l) || _companyLabel.hasMatch(l)) {
        continue;
      }
      if (RegExp(r'^(?:india|usa|united states|united kingdom|uk|canada|australia|singapore|uae|tamil nadu|karnataka|maharashtra|kerala|delhi)$', caseSensitive: false).hasMatch(l) ||
          RegExp(r'^[A-Za-z .-]+,\s*[A-Za-z .-]+$').hasMatch(l)) {
        indices.add(j);
      }
    }
    return (indices.toList()..sort()).map((i) => lines[i]).toList();
  }

  String _key(String s) => s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

  String _brandToken(String website, String email) {
    final host = website.isNotEmpty
        ? website.toLowerCase().replaceFirst(RegExp(r'^https?://'), '').replaceFirst(RegExp(r'^www\.'), '').split('/').first
        : (email.contains('@') ? email.split('@').last.toLowerCase() : '');
    final parts = host.split('.');
    if (parts.length < 2) return '';
    final index = parts.length >= 3 && parts.last.length == 2 &&
        {'co', 'com', 'net', 'org'}.contains(parts[parts.length - 2])
        ? parts.length - 3 : parts.length - 2;
    final root = _key(parts[index]);
    return root.length < 3 || _genericMail.contains(root) ? '' : root;
  }

  bool _looksLikeName(String line) {
    final t = line.replaceFirst(_honorific, '');
    final words = t.split(RegExp(r'\s+'));
    return t.length >= 2 && t.length <= 60 && words.length <= 5 &&
        RegExp(r"^[A-Za-zÀ-ÖØ-öø-ÿĀ-ž .'-]+$").hasMatch(t) &&
        RegExp(r'[A-Za-zÀ-ÖØ-öø-ÿĀ-ž]').hasMatch(t) &&
        !_tagline.hasMatch(t);
  }
}

class _Candidate {
  const _Candidate(this.text, this.side, this.index);
  final String text;
  final int side;
  final int index;
}

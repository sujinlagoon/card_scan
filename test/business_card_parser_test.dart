import 'package:card_scanner/core/services/business_card_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final parser = BusinessCardParser();

  test('explicit identity labels and role with company-like vocabulary', () {
    final card = parser.parse(frontText: '''
Name: Priya S.
Designation: Senior Solutions Architect
Company: Nexora Technologies Pvt. Ltd.
Mobile: +91 98765 43210
Email: priya @ nexora . co . in
Website: www.nexora.co.in
''');
    expect(card.fullName, 'Priya S.');
    expect(card.designation, 'Senior Solutions Architect');
    expect(card.companyName, 'Nexora Technologies Pvt. Ltd.');
    expect(card.primaryPhone, '+91 98765 43210');
    expect(card.email, 'priya@nexora.co.in');
    expect(card.website, 'www.nexora.co.in');
  });

  test('keeps initials, hyphenated name and name/title on same line', () {
    final card = parser.parse(frontText: '''
ALPHA LABS
M. Ananya-Rao - Product Manager
ananya@alphalabs.com
''');
    expect(card.fullName, 'M. Ananya-Rao');
    expect(card.designation, 'Product Manager');
    expect(card.companyName, 'ALPHA LABS');
    expect(card.website, isEmpty);
  });

  test('deduplicates Indian local and international forms, excludes fax and PIN', () {
    final card = parser.parse(
      frontText: '''
Ravi Kumar
Director
Orion Solutions
Tel: 044 2345 6789 Mobile: +91 98765 43210 Fax: 044 2345 0000
GSTIN: 33ABCDE1234A1Z5
No. 12, Gandhi Road
Chennai 600001
''',
      backText: '''
M: 98765 43210
PIN: 600001
''',
    );
    expect(card.primaryPhone, '+91 98765 43210');
    expect(card.secondaryPhone, '044 2345 6789');
    expect(card.address, contains('Gandhi Road'));
    expect(card.address, contains('Chennai 600001'));
    expect(card.fullName, 'Ravi Kumar');
    expect(card.companyName, 'Orion Solutions');
  });

  test('same-domain printed website is allowed but email alone is not a website', () {
    final without = parser.parse(frontText: 'hello@example.co.uk');
    final withWeb = parser.parse(frontText: 'hello@example.co.uk\nexample.co.uk');
    expect(without.website, isEmpty);
    expect(withWeb.website, 'example.co.uk');
  });

  test('two international numbers sharing last ten digits remain distinct', () {
    final card = parser.parse(frontText: 'Tel: +1 212 555 0199 / Tel: +44 212 555 0199');
    expect(card.primaryPhone, '+1 212 555 0199');
    expect(card.secondaryPhone, '+44 212 555 0199');
  });

  test('company-only card does not invent person, title or phone', () {
    final card = parser.parse(frontText: '''
NEXORA TECHNOLOGIES PVT. LTD.
Quality and Excellence
support@nexora.com
www.nexora.com
''');
    expect(card.companyName, 'NEXORA TECHNOLOGIES PVT. LTD.');
    expect(card.fullName, isEmpty);
    expect(card.designation, isEmpty);
    expect(card.primaryPhone, isEmpty);
  });

  test('person with simple phone-only card is still recognized', () {
    final card = parser.parse(frontText: 'John David\n+91 9876543210');
    expect(card.fullName, 'John David');
    expect(card.primaryPhone, '+91 9876543210');
    expect(card.companyName, isEmpty);
  });

  test('honorific and surname Park are not street-address signals', () {
    final card = parser.parse(frontText: '''
Dr. Daniel Park
Consultant
North Clinic
daniel@northclinic.example
10 Avenue Road
''');
    expect(card.fullName, 'Dr. Daniel Park');
    expect(card.companyName, 'North Clinic');
    expect(card.address, '10 Avenue Road');
  });

  test('pipe-separated identity and contact fields remain independent', () {
    final card = parser.parse(frontText:
        'Name: R. Kumar | Company: Apex Labs | Title: CEO | Mobile: +91 9876543210');
    expect(card.fullName, 'R. Kumar');
    expect(card.companyName, 'Apex Labs');
    expect(card.designation, 'CEO');
    expect(card.primaryPhone, '+91 9876543210');
  });

  test('explicit empty OCR stays empty', () {
    final card = parser.parse(frontText: '   ');
    expect(card.rawText, isEmpty);
    expect(card.hasAnyStructuredField, isFalse);
  });
}

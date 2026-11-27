/// Centralized UI copy and validation messages for the offline card scanner.
abstract final class AppStrings {
  static const String appName = 'CardVault';
  static const String appSubtitle = 'Offline Business Card Scanner';

  // Login
  static const String loginTitle = 'Workspace Sign In';
  static const String loginSubtitle =
      'Sign in with your corporate email or employee ID to start scanning.';
  static const String emailOrIdLabel = 'Email or Employee ID';
  static const String emailOrIdHint = 'alex.mercer@company.com or EMP-1042';
  static const String passwordLabel = 'Password';
  static const String passwordHint = 'Enter your password';
  static const String signIn = 'Sign In';
  static const String signingIn = 'Signing in...';
  static const String offlineModeBadge = 'ON-DEVICE OFFLINE MODE';
  static const String emailOrIdRequired =
      'Please enter your email or employee ID.';
  static const String passwordRequired = 'Please enter your password.';
  static const String signOut = 'Sign Out';

  // Scanner
  static const String scanScreenTitle = 'Scan Business Card';
  static const String scanInstructions =
      'Capture the front side (required). Add the back side if contact details continue on the reverse.';
  static const String frontSideTitle = 'Front Side';
  static const String frontSideRequired = 'Required';
  static const String backSideTitle = 'Back Side';
  static const String backSideOptional = 'Optional';
  static const String tapToScanFront = 'Tap to scan front';
  static const String tapToScanBack = 'Tap to scan back (optional)';
  static const String autoCropHint = 'Auto edge-detect & crop';
  static const String retake = 'Retake';
  static const String remove = 'Remove';
  static const String captured = 'Captured';
  static const String pending = 'Not scanned';
  static const String extractDetails = 'Extract Contact Details';
  static const String processingCard = 'Extracting text on-device...';
  static const String resetScan = 'Clear';
  static const String scanFrontFirstError =
      'Please scan the front side of the business card first.';
  static const String scanCancelledMessage = 'Scan cancelled.';
  static const String scanFailedMessage =
      'Unable to launch document scanner. Check camera permissions.';
  static const String ocrFailedMessage =
      'Could not extract text from the scanned image. Please try again.';
  static const String noTextDetectedMessage =
      'No readable text detected on the card. You can still enter details manually.';

  // Details
  static const String detailsScreenTitle = 'Card Details';
  static const String detailsHeaderTitle = 'Verify Extracted Details';
  static const String detailsHeaderSubtitle =
      'Review, edit, or copy any field below. All processing remains on-device.';
  static const String fullNameLabel = 'Full Name';
  static const String designationLabel = 'Designation / Title';
  static const String companyLabel = 'Company Name';
  static const String primaryPhoneLabel = 'Primary Phone';
  static const String secondaryPhoneLabel = 'Secondary Phone';
  static const String emailLabel = 'Email';
  static const String websiteLabel = 'Website';
  static const String addressLabel = 'Address';
  static const String rawTextTitle = 'Raw Scanned Text';
  static const String rawTextEmpty = 'No raw text captured.';
  static const String copy = 'Copy';
  static const String copyAll = 'Copy Summary';
  static const String copiedSuffix = 'copied to clipboard';
  static const String nothingToCopy = 'Field is empty.';
  static const String doneScanNext = 'Done / Scan Next';
}

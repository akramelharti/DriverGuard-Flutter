// Phone-number helpers.

/// `+212 600-000000` / `212600000000` -> `+212600000000`
/// (port of `normalizePhone` in `AuthScreen.tsx`).
String normalizePhone(String raw) => '+${raw.replaceAll(RegExp(r'[^\d]'), '')}';

/// E.164-ish check used by the auth form (8–15 digits after the `+`).
bool isValidPhone(String normalized) =>
    RegExp(r'^\+\d{8,15}$').hasMatch(normalized);

/// Strips the cosmetic separators users type in contacts ("+212 600 000000",
/// "(06) 00-00.00.00") so SmsManager / the dialer receive a clean number.
String sanitizeDialable(String raw) =>
    raw.replaceAll(RegExp(r'[\s\-().]'), '');

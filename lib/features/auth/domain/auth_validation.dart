abstract final class AuthValidation {
  static final _emailPattern = RegExp(r'^[^\s@]+@[^\s@.]+(?:\.[^\s@.]+)+$');
  static final _blankName = RegExp(
    r'^[\s\p{Z}\u000B\u0085\uFEFF]*$',
    unicode: true,
  );

  static String? email(String? input) {
    final value = input?.trim() ?? '';
    if (value.isEmpty) return 'Enter your email.';
    return value.length <= 254 && _emailPattern.hasMatch(value)
        ? null
        : 'Enter a valid email address.';
  }

  static String? name(String? input) {
    final value = input?.trim() ?? '';
    if (_blankName.hasMatch(value)) return 'Enter your name.';
    return value.runes.length > 80 ? 'Use at most 80 characters.' : null;
  }

  static String? password(String? value) {
    if (value == null || value.isEmpty) return 'Enter your password.';
    return value.length < 6 ? 'Use at least 6 characters.' : null;
  }
}

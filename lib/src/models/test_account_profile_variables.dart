part of 'test_account_profile_model.dart';

Map<String, String> _buildAccountVariableMap(TestAccountProfileModel profile) {
  final Map<String, String> vars = <String, String>{};
  void put(String key, String value) {
    if (value.isNotEmpty) {
      vars[key.toUpperCase()] = value;
    }
  }

  for (final String k in const <String>[
    'USERNAME',
    'USER',
    'LOGIN_USER',
    'LOGIN_USERNAME',
    'PHONE',
    'EMAIL',
    'ACCOUNT',
  ]) {
    put(k, profile.username.trim());
  }

  for (final String k in const <String>[
    'PASSWORD',
    'PASS',
    'PWD',
    'LOGIN_PASSWORD',
  ]) {
    put(k, profile.password);
  }

  for (final String k in const <String>[
    'TENANT_CODE',
    'TAX_CODE',
    'TAX',
    'MST',
    'COMPANY_CODE',
    'STORE_CODE',
    'TENANT',
  ]) {
    put(k, profile.tenantCode.trim());
  }

  put('ROLE', profile.role.trim());
  put('ENV', profile.environment.trim());
  put('ENVIRONMENT', profile.environment.trim());

  for (final MapEntry<String, String> e in profile.extraVariables.entries) {
    final String key = e.key.trim();
    if (key.isNotEmpty) {
      vars[key.toUpperCase()] = e.value;
    }
  }
  return vars;
}

({String resolved, List<String> missingVariables}) _resolveAccountTemplate(
  TestAccountProfileModel profile,
  String raw, {
  Map<String, String> fallbackVariables = const <String, String>{},
}) {
  if (raw.isEmpty || (!raw.contains(r'${') && !raw.contains('{{'))) {
    return (resolved: raw, missingVariables: const <String>[]);
  }

  final Map<String, String> lookup = <String, String>{};
  for (final MapEntry<String, String> e in fallbackVariables.entries) {
    lookup[e.key.trim().toUpperCase()] = e.value;
  }
  lookup.addAll(profile.toVariableMap());

  final List<String> missing = <String>[];
  final String out = raw.replaceAllMapped(
    TestAccountProfileModel.placeholderPattern,
    (Match m) {
      final String varName = (m.group(1) ?? m.group(2) ?? '').trim();
      final String? val = lookup[varName.toUpperCase()];
      if (val == null || val.isEmpty) {
        if (!missing.contains(varName)) {
          missing.add(varName);
        }
        return m.group(0) ?? '';
      }
      return val;
    },
  );
  return (resolved: out, missingVariables: missing);
}

String _parameterizeAccountValue(
  TestAccountProfileModel profile,
  String raw, {
  bool isMaskedPassword = false,
}) {
  if (isMaskedPassword) {
    return r'${PASSWORD}';
  }
  if (raw.isEmpty) return raw;
  if (raw == '***') return r'${PASSWORD}';
  if (profile.password.isNotEmpty && raw == profile.password) {
    return r'${PASSWORD}';
  }
  if (profile.username.trim().isNotEmpty &&
      raw.trim() == profile.username.trim()) {
    return r'${USERNAME}';
  }
  if (profile.tenantCode.trim().isNotEmpty &&
      raw.trim() == profile.tenantCode.trim()) {
    return r'${TENANT_CODE}';
  }
  for (final MapEntry<String, String> e in profile.extraVariables.entries) {
    final String k = e.key.trim();
    final String v = e.value;
    if (k.isNotEmpty && v.length >= 3 && raw == v) {
      return '\${${k.toUpperCase()}}';
    }
  }
  return raw;
}

String _formatAccountExtraVariables(Map<String, String> extraVariables) {
  if (extraVariables.isEmpty) return '';
  return extraVariables.entries
      .map((MapEntry<String, String> e) => '${e.key}=${e.value}')
      .join('\n');
}

Map<String, String> _parseAccountExtraVariables(String raw) {
  final Map<String, String> out = <String, String>{};
  for (final String line in raw.split(RegExp(r'\r?\n'))) {
    final String trimmed = line.trim();
    if (trimmed.isEmpty || trimmed.startsWith('#')) continue;
    final int eq = trimmed.indexOf('=');
    if (eq <= 0) continue;
    final String key = trimmed.substring(0, eq).trim().toUpperCase();
    final String val = trimmed.substring(eq + 1).trim();
    if (key.isNotEmpty) {
      out[key] = val;
    }
  }
  return Map<String, String>.unmodifiable(out);
}

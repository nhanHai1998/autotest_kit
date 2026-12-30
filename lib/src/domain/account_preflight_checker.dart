import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/storage/storage_src.dart';

/// Result of checking whether the currently active test account & live
/// environment satisfy the requirements of the cases about to be replayed.
class AccountPreflightResult {
  const AccountPreflightResult.ok()
      : hasMismatch = false,
        reasons = const <String>[],
        requiredSummary = '',
        matchingAccounts = const <TestAccountProfileModel>[];

  const AccountPreflightResult.mismatch({
    required this.reasons,
    required this.requiredSummary,
    required this.matchingAccounts,
  }) : hasMismatch = true;

  final bool hasMismatch;
  final List<String> reasons;
  final String requiredSummary;
  final List<TestAccountProfileModel> matchingAccounts;
}

/// Pure, silent-when-matched pre-flight validator comparing target test cases'
/// requirements (`environment`, `requiredRole`, `businessType`) against the
/// currently active [TestAccountProfileModel] and live API environment.
class AccountPreflightChecker {
  const AccountPreflightChecker._();

  static AccountPreflightResult check({
    required List<SavedTestCaseModel> cases,
    required TestAccountProfileModel? activeAccount,
    required List<TestAccountProfileModel> allAccounts,
    String liveEnvironment = '',
  }) {
    if (cases.isEmpty) return const AccountPreflightResult.ok();

    final Set<String> reqEnvs = <String>{};
    final Set<String> reqRoles = <String>{};
    final Set<String> reqBiz = <String>{};

    for (final SavedTestCaseModel c in cases) {
      final String env = SavedTestCaseModel.normalizeEnvironment(c.environment);
      if (env.isNotEmpty) reqEnvs.add(env);
      final String role = c.requiredRole.trim();
      if (role.isNotEmpty) reqRoles.add(role);
      final String biz = c.businessType.trim();
      if (biz.isNotEmpty && biz.toLowerCase() != 'chung') {
        reqBiz.add(biz);
      }
    }

    // No explicit account/env/role/business constraints -> run immediately.
    if (reqEnvs.isEmpty && reqRoles.isEmpty && reqBiz.isEmpty) {
      return const AccountPreflightResult.ok();
    }

    final List<String> reasons = <String>[];
    final String activeEnv = SavedTestCaseModel.normalizeEnvironment(
      activeAccount != null && activeAccount.environment.isNotEmpty
          ? activeAccount.environment
          : liveEnvironment,
    );
    final String activeRole = activeAccount?.role.trim() ?? '';
    final String activeHay =
        '${activeAccount?.label ?? ''} ${activeAccount?.role ?? ''} ${activeAccount?.tenantCode ?? ''}'
            .toLowerCase();

    if (reqEnvs.isNotEmpty) {
      if (activeEnv.isEmpty) {
        reasons.add(
          'Case cần môi trường [${reqEnvs.join(', ')}] — hãy kiểm tra đúng server trước khi chạy.',
        );
      } else if (!reqEnvs.contains(activeEnv)) {
        reasons.add(
          'Case cần môi trường [${reqEnvs.join(', ')}], nhưng máy đang ở [$activeEnv].',
        );
      }
    }

    if (reqRoles.isNotEmpty) {
      final bool roleMatched = activeRole.isNotEmpty &&
          reqRoles.any(
            (String r) =>
                activeRole.toLowerCase().contains(r.toLowerCase()) ||
                r.toLowerCase().contains(activeRole.toLowerCase()),
          );
      if (!roleMatched) {
        final String curDesc = activeAccount == null
            ? 'chưa chọn tài khoản test'
            : (activeRole.isNotEmpty
                ? 'quyền "$activeRole"'
                : 'tài khoản "${activeAccount.label}" chưa ghi quyền');
        reasons.add(
          'Case yêu cầu quyền "${reqRoles.join(', ')}", hiện tại $curDesc.',
        );
      }
    }

    if (reqBiz.isNotEmpty && activeAccount != null) {
      final bool bizMatched = reqBiz.any(
        (String b) => activeHay.contains(b.toLowerCase()),
      );
      if (!bizMatched) {
        reasons.add(
          'Case thuộc loại hình "${reqBiz.join(', ')}", tài khoản đang chọn là "${activeAccount.label}".',
        );
      }
    }

    if (reasons.isEmpty) return const AccountPreflightResult.ok();

    final List<String> summaryParts = <String>[
      if (reqEnvs.isNotEmpty) 'Môi trường ${reqEnvs.join('/')}',
      if (reqRoles.isNotEmpty) 'Quyền ${reqRoles.join('/')}',
      if (reqBiz.isNotEmpty) 'Loại hình ${reqBiz.join('/')}',
    ];

    final List<TestAccountProfileModel> matching =
        allAccounts.where((TestAccountProfileModel acc) {
      if (activeAccount != null && acc.id == activeAccount.id) return false;
      final String accEnv =
          SavedTestCaseModel.normalizeEnvironment(acc.environment);
      if (reqEnvs.isNotEmpty && accEnv.isNotEmpty && !reqEnvs.contains(accEnv)) {
        return false;
      }
      if (reqRoles.isNotEmpty) {
        final String r = acc.role.trim().toLowerCase();
        if (r.isEmpty ||
            !reqRoles.any(
              (String req) =>
                  r.contains(req.toLowerCase()) ||
                  req.toLowerCase().contains(r),
            )) {
          return false;
        }
      }
      if (reqBiz.isNotEmpty) {
        final String hay =
            '${acc.label} ${acc.role} ${acc.tenantCode}'.toLowerCase();
        if (!reqBiz.any((String b) => hay.contains(b.toLowerCase()))) {
          return false;
        }
      }
      return true;
    }).toList();

    return AccountPreflightResult.mismatch(
      reasons: List<String>.unmodifiable(reasons),
      requiredSummary: summaryParts.join(' · '),
      matchingAccounts: List<TestAccountProfileModel>.unmodifiable(matching),
    );
  }
}

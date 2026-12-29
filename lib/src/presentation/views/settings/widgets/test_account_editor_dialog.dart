import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';

/// Modal dialog for creating or editing a [TestAccountProfileModel] stored
/// locally on this QA device (never committed to Git).
class TestAccountEditorDialog extends StatefulWidget {
  const TestAccountEditorDialog({super.key, this.initial});

  final TestAccountProfileModel? initial;

  static Future<TestAccountProfileModel?> show(
    BuildContext context, {
    TestAccountProfileModel? initial,
  }) {
    return showAutoTestDialog<TestAccountProfileModel>(
      context: context,
      builder: (_) => TestAccountEditorDialog(initial: initial),
    );
  }

  @override
  State<TestAccountEditorDialog> createState() =>
      _TestAccountEditorDialogState();
}

class _TestAccountEditorDialogState extends State<TestAccountEditorDialog> {
  late final TextEditingController _labelCtrl;
  late final TextEditingController _roleCtrl;
  late final TextEditingController _envCtrl;
  late final TextEditingController _userCtrl;
  late final TextEditingController _passCtrl;
  late final TextEditingController _tenantCtrl;
  late final TextEditingController _extraCtrl;
  bool _obscurePassword = true;
  String _error = '';

  @override
  void initState() {
    super.initState();
    final TestAccountProfileModel? init = widget.initial;
    _labelCtrl = TextEditingController(text: init?.label ?? '');
    _roleCtrl = TextEditingController(text: init?.role ?? '');
    _envCtrl = TextEditingController(text: init?.environment ?? '');
    _userCtrl = TextEditingController(text: init?.username ?? '');
    _passCtrl = TextEditingController(text: init?.password ?? '');
    _tenantCtrl = TextEditingController(text: init?.tenantCode ?? '');
    _extraCtrl = TextEditingController(
      text: init?.formatExtraVariablesText() ?? '',
    );
  }

  @override
  void dispose() {
    _labelCtrl.dispose();
    _roleCtrl.dispose();
    _envCtrl.dispose();
    _userCtrl.dispose();
    _passCtrl.dispose();
    _tenantCtrl.dispose();
    _extraCtrl.dispose();
    super.dispose();
  }

  void _onSave() {
    final String username = _userCtrl.text.trim();
    final String password = _passCtrl.text;
    if (username.isEmpty && password.isEmpty) {
      setState(() {
        _error = 'Vui lòng nhập ít nhất Tài khoản hoặc Mật khẩu.';
      });
      return;
    }
    final String label = _labelCtrl.text.trim().isNotEmpty
        ? _labelCtrl.text.trim()
        : (username.isNotEmpty ? username : 'Tài khoản test');

    final TestAccountProfileModel saved = TestAccountProfileModel(
      id: widget.initial?.id ??
          'acc_${DateTime.now().microsecondsSinceEpoch}',
      label: label,
      role: _roleCtrl.text.trim(),
      environment: _envCtrl.text.trim(),
      username: username,
      password: password,
      tenantCode: _tenantCtrl.text.trim(),
      extraVariables: TestAccountProfileModel.parseExtraVariablesText(
        _extraCtrl.text,
      ),
    );
    Navigator.of(context).pop(saved);
  }

  @override
  Widget build(BuildContext context) {
    final bool isEdit = widget.initial != null;
    return AutoTestDialog(
      title: isEdit ? 'Sửa tài khoản kiểm thử' : 'Thêm tài khoản kiểm thử',
      subtitle: 'Lưu an toàn cục bộ trên thiết bị, không đẩy lên Git',
      icon: CupertinoIcons.person_crop_circle_fill,
      iconColor: AutoTestColors.primary,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
              if (_error.isNotEmpty) ...<Widget>[
                Text(
                  _error,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AutoTestColors.danger,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
              ],
              TextField(
                controller: _labelCtrl,
                decoration: autoTestInputDecoration(
                  label: 'Tên gợi nhớ',
                  hint: 'VD: Thu ngân 1 (Staging), Chủ quán Dev...',
                  prefixIcon: Icons.label_outline_rounded,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  Expanded(
                    child: TextField(
                      controller: _roleCtrl,
                      decoration: autoTestInputDecoration(
                        label: 'Vai trò (tuỳ chọn)',
                        hint: 'Thu ngân / Admin',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _envCtrl,
                      decoration: autoTestInputDecoration(
                        label: 'Môi trường',
                        hint: 'dev / staging',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _userCtrl,
                decoration: autoTestInputDecoration(
                  label: r'Tài khoản / SĐT (${USERNAME})',
                  hint: '0987654321 hoặc tester1@company.vn',
                  prefixIcon: Icons.person_outline_rounded,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _passCtrl,
                obscureText: _obscurePassword,
                decoration: autoTestInputDecoration(
                  label: r'Mật khẩu (${PASSWORD})',
                  hint: 'Chỉ lưu cục bộ trên máy này, không đẩy lên Git',
                  prefixIcon: Icons.lock_outline_rounded,
                  suffixIcon: IconButton(
                    onPressed: () =>
                        setState(() => _obscurePassword = !_obscurePassword),
                    icon: Icon(
                      _obscurePassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      size: 18,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _tenantCtrl,
                decoration: autoTestInputDecoration(
                  label: r'Mã cửa hàng / MST (${TENANT_CODE} · tuỳ chọn)',
                  hint: 'VD: 0101234567 hoặc CH01',
                  prefixIcon: Icons.storefront_outlined,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _extraCtrl,
                maxLines: 3,
                decoration: autoTestInputDecoration(
                  label: 'Biến bổ sung (KEY=VALUE mỗi dòng · tuỳ chọn)',
                  hint: 'PIN=1234\nTABLE_NAME=Bàn 01',
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Bảo mật: Mật khẩu chỉ nằm trên máy của bạn. Khi đẩy test case lên GitLab/GitHub, toolkit tự đổi về \${USERNAME} / \${PASSWORD} để cả team chạy đồng thời an toàn.',
                style: TextStyle(
                  fontSize: 11.5,
                  color: AutoTestColors.inkMuted,
                  height: 1.35,
                ),
              ),
            ],
      ),
      actions: <Widget>[
        AutoTestButton(
          label: 'Huỷ',
          variant: AutoTestButtonVariant.secondary,
          size: AutoTestButtonSize.compact,
          onPressed: () => Navigator.of(context).pop(),
        ),
        AutoTestButton(
          label: 'Lưu tài khoản',
          variant: AutoTestButtonVariant.primary,
          size: AutoTestButtonSize.compact,
          onPressed: _onSave,
        ),
      ],
    );
  }
}

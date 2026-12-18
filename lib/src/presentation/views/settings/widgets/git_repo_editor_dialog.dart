import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';

/// Modal editor dialog allowing QA/Dev to configure GitLab (self-hosted or
/// gitlab.com) or GitHub repository credentials once on-device.
class GitRepoEditorDialog extends StatefulWidget {
  const GitRepoEditorDialog({super.key, required this.initial});

  final GitSuiteConfigModel initial;

  static Future<GitSuiteConfigModel?> show(
    BuildContext context, {
    required GitSuiteConfigModel initial,
  }) {
    return showDialog<GitSuiteConfigModel>(
      context: context,
      builder: (_) => GitRepoEditorDialog(initial: initial),
    );
  }

  @override
  State<GitRepoEditorDialog> createState() => _GitRepoEditorDialogState();
}

class _GitRepoEditorDialogState extends State<GitRepoEditorDialog> {
  late GitProviderType _provider;
  late final TextEditingController _baseUrlCtrl;
  late final TextEditingController _projectCtrl;
  late final TextEditingController _branchCtrl;
  late final TextEditingController _dirCtrl;
  late final TextEditingController _tokenCtrl;
  bool _obscureToken = true;
  String _error = '';

  @override
  void initState() {
    super.initState();
    _provider = widget.initial.provider;
    _baseUrlCtrl = TextEditingController(text: widget.initial.baseUrl);
    _projectCtrl = TextEditingController(text: widget.initial.projectPath);
    _branchCtrl = TextEditingController(
      text: widget.initial.branch.isNotEmpty ? widget.initial.branch : 'main',
    );
    _dirCtrl = TextEditingController(text: widget.initial.directoryPath);
    _tokenCtrl = TextEditingController(text: widget.initial.accessToken);
  }

  @override
  void dispose() {
    _baseUrlCtrl.dispose();
    _projectCtrl.dispose();
    _branchCtrl.dispose();
    _dirCtrl.dispose();
    _tokenCtrl.dispose();
    super.dispose();
  }

  void _onProviderChanged(GitProviderType next) {
    if (_provider == next) return;
    setState(() {
      _provider = next;
      final String cur = _baseUrlCtrl.text.trim();
      if (next == GitProviderType.github &&
          (cur.isEmpty || cur == 'https://gitlab.com')) {
        _baseUrlCtrl.text = 'https://api.github.com';
      } else if (next == GitProviderType.gitlab &&
          (cur.isEmpty || cur == 'https://api.github.com')) {
        _baseUrlCtrl.text = 'https://gitlab.com';
      }
    });
  }

  void _submit() {
    final String url = _baseUrlCtrl.text.trim();
    final String project = _projectCtrl.text.trim();
    final String branch = _branchCtrl.text.trim();
    if (url.isEmpty || !url.startsWith('http')) {
      setState(() => _error = 'Nhập URL host hợp lệ (bắt đầu bằng https://).');
      return;
    }
    if (project.isEmpty) {
      setState(
        () => _error = _provider == GitProviderType.gitlab
            ? 'Nhập Project ID (VD: 123) hoặc đường dẫn nhóm/repo.'
            : 'Nhập tên repo dạng owner/repo.',
      );
      return;
    }
    if (branch.isEmpty) {
      setState(() => _error = 'Nhập tên nhánh (VD: main hoặc dev).');
      return;
    }

    Navigator.of(context).pop(
      GitSuiteConfigModel(
        provider: _provider,
        baseUrl: url,
        projectPath: project,
        branch: branch,
        directoryPath: _dirCtrl.text.trim(),
        accessToken: _tokenCtrl.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isGitLab = _provider == GitProviderType.gitlab;
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text(
        'Kết nối kho Test Case Git',
        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              CupertinoSlidingSegmentedControl<GitProviderType>(
                groupValue: _provider,
                backgroundColor: const Color(0xFFE5E5EA),
                thumbColor: AutoTestColors.surface,
                onValueChanged: (GitProviderType? v) {
                  if (v != null) _onProviderChanged(v);
                },
                children: const <GitProviderType, Widget>{
                  GitProviderType.gitlab: Padding(
                    padding: EdgeInsets.symmetric(vertical: 7),
                    child: Text(
                      'GitLab (Nội bộ / Cloud)',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  GitProviderType.github: Padding(
                    padding: EdgeInsets.symmetric(vertical: 7),
                    child: Text(
                      'GitHub',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _baseUrlCtrl,
                decoration: autoTestInputDecoration(
                  label: isGitLab ? 'GitLab Host URL' : 'GitHub API URL',
                  hint: isGitLab
                      ? 'https://gitlab.company.com'
                      : 'https://api.github.com',
                  prefixIcon: Icons.dns_outlined,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _projectCtrl,
                decoration: autoTestInputDecoration(
                  label: isGitLab ? 'Project ID hoặc Path' : 'Repository',
                  hint: isGitLab
                      ? 'VD: 245 hoặc mobile/easy_pos_autotest'
                      : 'VD: org/easy_pos_autotest',
                  prefixIcon: Icons.folder_special_outlined,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  Expanded(
                    child: TextField(
                      controller: _branchCtrl,
                      decoration: autoTestInputDecoration(
                        label: 'Nhánh (Branch)',
                        hint: 'main / dev',
                        prefixIcon: Icons.call_split_rounded,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _dirCtrl,
                      decoration: autoTestInputDecoration(
                        label: 'Thư mục Case',
                        hint: 'flows hoặc cases',
                        prefixIcon: Icons.folder_open_outlined,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _tokenCtrl,
                obscureText: _obscureToken,
                decoration: autoTestInputDecoration(
                  label: isGitLab
                      ? 'GitLab Access Token (PRIVATE-TOKEN)'
                      : 'GitHub Token (nếu Private)',
                  hint: isGitLab ? 'glpat-...' : 'ghp_...',
                  prefixIcon: Icons.key_outlined,
                ).copyWith(
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscureToken
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      size: 18,
                    ),
                    onPressed: () =>
                        setState(() => _obscureToken = !_obscureToken),
                  ),
                ),
              ),
              if (_error.isNotEmpty) ...<Widget>[
                const SizedBox(height: 8),
                Text(
                  _error,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AutoTestColors.danger,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Huỷ'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: AutoTestColors.primary,
          ),
          onPressed: _submit,
          child: const Text('Lưu kết nối'),
        ),
      ],
    );
  }
}

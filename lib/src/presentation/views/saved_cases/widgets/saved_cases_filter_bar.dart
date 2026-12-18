import 'package:flutter/cupertino.dart';

import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/views/saved_cases/controllers/saved_cases_controller.dart';

/// Filter segmented control + search box + quick "Chọn lỗi" button for
/// `SavedCasesPage`.
class SavedCasesFilterBar extends StatelessWidget {
  const SavedCasesFilterBar({
    super.key,
    required this.filter,
    required this.totalCount,
    required this.failedCount,
    required this.passedCount,
    required this.onFilterChanged,
    required this.onSearchChanged,
    required this.onSelectOnlyFailed,
  });

  final SavedCaseFilter filter;
  final int totalCount;
  final int failedCount;
  final int passedCount;
  final ValueChanged<SavedCaseFilter> onFilterChanged;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onSelectOnlyFailed;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        SizedBox(
          width: double.infinity,
          child: CupertinoSlidingSegmentedControl<SavedCaseFilter>(
            groupValue: filter,
            backgroundColor: const Color(0xFFE5E5EA),
            thumbColor: AutoTestColors.surface,
            onValueChanged: (SavedCaseFilter? v) {
              if (v != null) onFilterChanged(v);
            },
            children: <SavedCaseFilter, Widget>{
              SavedCaseFilter.all: Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Text(
                  'Tất cả ($totalCount)',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AutoTestColors.ink,
                  ),
                ),
              ),
              SavedCaseFilter.failed: Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Text(
                  'Đang lỗi ($failedCount)',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AutoTestColors.danger,
                  ),
                ),
              ),
              SavedCaseFilter.passed: Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Text(
                  'Đã đạt ($passedCount)',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AutoTestColors.success,
                  ),
                ),
              ),
            },
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: <Widget>[
            Expanded(
              child: CupertinoSearchTextField(
                placeholder: 'Tìm theo tên case, mã TC hoặc màn hình...',
                onChanged: onSearchChanged,
              ),
            ),
            if (failedCount > 0) ...<Widget>[
              const SizedBox(width: 8),
              CupertinoButton(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                minimumSize: const Size(0, 34),
                color: AutoTestColors.dangerSoft,
                borderRadius: BorderRadius.circular(10),
                onPressed: onSelectOnlyFailed,
                child: const Text(
                  'Chọn lỗi',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AutoTestColors.danger,
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

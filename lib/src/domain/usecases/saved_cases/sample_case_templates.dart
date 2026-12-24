import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/recorder/recorder_src.dart';
import 'package:autotest_kit/src/storage/storage_src.dart';
import 'fork_saved_case_usecase.dart';

/// Ready-made template journeys for the most common screens. They follow the
/// [KeyNamingRule] so, once the Dev wraps the widgets with the same Keys, they
/// run as-is; if the app uses other Keys, fix them with "Bổ sung Key" / "Sửa
/// bước" (no need to record again). Combine them with the journey composer.
class AutoTestSampleTemplates {
  const AutoTestSampleTemplates._();

  /// Stable ids so installing twice never duplicates a template.
  static const String idPrefix = 'sample_tpl_';

  static List<SavedTestCaseModel> build() => <SavedTestCaseModel>[
        _login(),
        _search(),
        _order(),
        _payment(),
        _productCreate(),
        _scrollList(),
      ];

  static SavedTestCaseModel _tpl({
    required String slug,
    required String title,
    required String route,
    required String expected,
    required List<RecordedStepModel> steps,
  }) {
    return SavedTestCaseModel(
      id: '$idPrefix$slug',
      caseCode: 'MAU_$slug',
      title: 'Mẫu · $title',
      expectedResult: expected,
      createdAtIso: '2026-12-24T00:00:00Z',
      route: route,
      groupName: kAutoTestTemplateGroup,
      steps: List<RecordedStepModel>.unmodifiable(
        <RecordedStepModel>[
          for (var i = 0; i < steps.length; i++)
            steps[i].copyWith(stepIndex: i + 1),
        ],
      ),
    );
  }

  static RecordedStepModel _step(
    RecordedActionType type,
    String route, {
    String label = '',
    String text = '',
    bool masked = false,
    String dir = '',
    AssertRuleType rule = AssertRuleType.visible,
    String expected = '',
    String note = '',
    bool useKey = true,
  }) {
    final String key = !useKey
        ? ''
        : KeyNamingRule.suggest(
            route: route,
            kind: KeyNamingRule.kindOf(type),
            label: label,
          );
    return RecordedStepModel(
      stepIndex: 0,
      timestampIso: '',
      actionType: type,
      route: route,
      semanticsId: key,
      fallbackLabel: label,
      textValue: text,
      masked: masked,
      swipeDirection: dir,
      assertRule: rule,
      expectedValue: expected,
      note: note,
    );
  }

  static const RecordedActionType _tap = RecordedActionType.tap;
  static const RecordedActionType _input = RecordedActionType.input;
  static const RecordedActionType _assert = RecordedActionType.assertPin;

  static SavedTestCaseModel _login() => _tpl(
        slug: 'dang_nhap',
        title: 'Đăng nhập',
        route: '/login',
        expected: 'Vào được màn Trang chủ',
        steps: <RecordedStepModel>[
          _step(_input, '/login',
              label: 'Tên đăng nhập',
              text: r'${USERNAME}',
              note: 'Mẫu: đổi Key/nhãn cho đúng màn của app'),
          _step(_input, '/login',
              label: 'Mật khẩu', text: r'${PASSWORD}', masked: true),
          _step(_tap, '/login', label: 'Đăng nhập'),
          _step(_assert, '/home', label: 'Trang chủ', expected: 'Trang chủ'),
        ],
      );

  static SavedTestCaseModel _search() => _tpl(
        slug: 'tim_kiem',
        title: 'Tìm kiếm sản phẩm',
        route: '/products',
        expected: 'Kết quả hiển thị đúng sản phẩm đã tìm',
        steps: <RecordedStepModel>[
          _step(_input, '/products', label: 'Tìm kiếm', text: 'Cà phê'),
          _step(RecordedActionType.dismissKeyboard, '/products',
              useKey: false),
          _step(_assert, '/products',
              label: 'Cà phê', expected: 'Cà phê'),
        ],
      );

  static SavedTestCaseModel _order() => _tpl(
        slug: 'tao_don',
        title: 'Tạo đơn bán hàng',
        route: '/order',
        expected: 'Đơn có món đã chọn và tổng tiền đúng',
        steps: <RecordedStepModel>[
          _step(_tap, '/order', label: 'Thêm món'),
          _step(_tap, '/order', label: 'Cà phê sữa'),
          _step(_tap, '/order', label: 'Tăng số lượng'),
          _step(_assert, '/order',
              label: 'Tổng tiền', expected: 'Tổng tiền'),
          _step(_tap, '/order', label: 'Thanh toán'),
        ],
      );

  static SavedTestCaseModel _payment() => _tpl(
        slug: 'thanh_toan',
        title: 'Thanh toán tiền mặt',
        route: '/payment',
        expected: 'Thanh toán thành công, đơn hoàn tất',
        steps: <RecordedStepModel>[
          _step(_tap, '/payment', label: 'Tiền mặt'),
          _step(_input, '/payment', label: 'Khách đưa', text: '100000'),
          _step(_tap, '/payment', label: 'Xác nhận'),
          _step(_assert, '/payment',
              label: 'Hoàn tất', expected: 'Hoàn tất'),
        ],
      );

  static SavedTestCaseModel _productCreate() => _tpl(
        slug: 'them_san_pham',
        title: 'Thêm sản phẩm mới',
        route: '/product_create',
        expected: 'Sản phẩm mới xuất hiện trong danh sách',
        steps: <RecordedStepModel>[
          _step(_input, '/product_create',
              label: 'Tên sản phẩm', text: r'SP_${RUN_ID}'),
          _step(_input, '/product_create', label: 'Giá bán', text: '10000'),
          _step(RecordedActionType.dismissKeyboard, '/product_create',
              useKey: false),
          _step(_tap, '/product_create', label: 'Lưu'),
          _step(_assert, '/products',
              label: r'SP_${RUN_ID}', expected: r'SP_${RUN_ID}'),
        ],
      );

  static SavedTestCaseModel _scrollList() => _tpl(
        slug: 'cuon_danh_sach',
        title: 'Cuộn danh sách dài rồi mở chi tiết',
        route: '/orders',
        expected: 'Mở đúng chi tiết dù mục nằm dưới màn hình',
        steps: <RecordedStepModel>[
          _step(RecordedActionType.swipe, '/orders',
              dir: 'UP',
              useKey: false,
              note: 'Không cần cuộn tay: replay tự cuộn tìm mục ở bước sau'),
          _step(_tap, '/orders', label: 'Chi tiết đơn'),
          _step(_assert, '/order_detail',
              label: 'Chi tiết đơn hàng', expected: 'Chi tiết đơn hàng'),
        ],
      );
}

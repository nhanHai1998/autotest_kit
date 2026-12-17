import 'package:autotest_kit/autotest_kit.dart';

/// Example domain-specific [AutoTestPayloadValidator] for POS bill creation,
/// update, and payment endpoints.
///
/// Catches silent data bugs even when the backend responds with HTTP 200 OK:
/// - Order-level monetary invariants (`amount`, `discountAmount`, `totalPreTax`,
///   `vatAmount`, `discountVatAmount`, `totalAmount`, `payment`).
/// - Product line invariants (`productName`, `productCode`, unique sequential
///   `position`, preventing `id == productId`).
/// - Child line invariants (`toppings[]`, `combos[]`, `voucherProducts[]`:
///   `childType`, `isTopping`, `warehouseId != null`, `productProductUnitId >= 1`).
class PosBillPayloadValidator implements AutoTestPayloadValidator {
  const PosBillPayloadValidator({
    this.billPathMarkers = const <String>[
      '/bill/create',
      '/bill/update',
      '/bill/complete',
      '/bill/payment',
    ],
    this.moneyTolerance = 2.0,
  });

  final List<String> billPathMarkers;
  final double moneyTolerance;

  @override
  String get name => 'PosBillPayloadValidator';

  @override
  bool matches({required String method, required String path}) {
    final String upper = method.toUpperCase();
    if (upper != 'POST' && upper != 'PUT' && upper != 'PATCH') {
      return false;
    }
    final String lower = path.toLowerCase();
    for (final String marker in billPathMarkers) {
      if (lower.contains(marker.toLowerCase())) {
        return true;
      }
    }
    return false;
  }

  @override
  List<PayloadViolationModel> validate(AutoTestPayloadContext context) {
    final Object? raw = context.requestBody;
    if (raw is! Map<Object?, Object?>) {
      return const <PayloadViolationModel>[];
    }

    final List<PayloadViolationModel> errors = <PayloadViolationModel>[];

    // 1. Order-level monetary balance.
    final double amount = _num(raw['amount']);
    final double discountAmount = _num(raw['discountAmount']);
    final double totalPreTax = _num(raw['totalPreTax']);
    final double vatAmount = _num(raw['vatAmount']);
    final double discountVatAmount = _num(raw['discountVatAmount']);
    final double totalAmount = _num(raw['totalAmount']);

    if (raw.containsKey('totalPreTax')) {
      final double expectedPreTax = amount - discountAmount;
      if ((totalPreTax - expectedPreTax).abs() > moneyTolerance) {
        errors.add(
          PayloadViolationModel(
            ruleId: 'BILL_PRETAX_BALANCE',
            fieldPath: 'totalPreTax',
            message:
                'Lệch tổng trước thuế: totalPreTax ($totalPreTax) != amount - discountAmount ($expectedPreTax)',
            actualValue: '$totalPreTax',
            expectedValue: '$expectedPreTax',
          ),
        );
      }
    }

    if (raw.containsKey('totalAmount') && raw.containsKey('totalPreTax')) {
      final double expectedTotal = totalPreTax + vatAmount - discountVatAmount;
      if ((totalAmount - expectedTotal).abs() > moneyTolerance) {
        errors.add(
          PayloadViolationModel(
            ruleId: 'BILL_TOTAL_BALANCE',
            fieldPath: 'totalAmount',
            message:
                'Lệch tổng thanh toán: totalAmount ($totalAmount) != totalPreTax + vat - discountVat ($expectedTotal)',
            actualValue: '$totalAmount',
            expectedValue: '$expectedTotal',
          ),
        );
      }
    }

    // 2. Payment balance (when present).
    final Object? rawPayment = raw['payment'];
    if (rawPayment is Map<Object?, Object?> && raw.containsKey('totalAmount')) {
      final double payAmt = _num(rawPayment['amount']);
      final double refund = _num(rawPayment['refund']);
      final double debt = _num(rawPayment['debt']);
      final double netPaid = payAmt - refund + debt;
      if ((netPaid - totalAmount).abs() > moneyTolerance) {
        errors.add(
          PayloadViolationModel(
            ruleId: 'BILL_PAYMENT_BALANCE',
            fieldPath: 'payment.amount',
            message:
                'Lệch cân đối thanh toán: payment.amount - refund + debt ($netPaid) != totalAmount ($totalAmount)',
            actualValue: '$netPaid',
            expectedValue: '$totalAmount',
          ),
        );
      }
    }

    // 3. Product lines & nested child lines.
    final Object? rawProducts = raw['products'];
    if (rawProducts is List<Object?>) {
      final Set<int> seenPositions = <int>{};
      for (var i = 0; i < rawProducts.length; i++) {
        final Object? item = rawProducts[i];
        if (item is! Map<Object?, Object?>) continue;
        final String basePath = 'products[$i]';
        final String pName = (item['productName'] ?? '').toString().trim();
        final String pCode = (item['productCode'] ?? '').toString().trim();

        if (pName.isEmpty) {
          errors.add(
            PayloadViolationModel(
              ruleId: 'PRODUCT_NAME_EMPTY',
              fieldPath: '$basePath.productName',
              message: '$basePath: productName rỗng',
              actualValue: '""',
              expectedValue: 'non-empty',
            ),
          );
        }
        if (pCode.isEmpty) {
          errors.add(
            PayloadViolationModel(
              ruleId: 'PRODUCT_CODE_EMPTY',
              fieldPath: '$basePath.productCode',
              message: '$basePath ($pName): productCode rỗng',
              actualValue: '""',
              expectedValue: 'non-empty',
            ),
          );
        }

        // Prevent sending id == productId on new lines.
        final Object? lineId = item['id'];
        final Object? prodId = item['productId'];
        if (lineId != null && prodId != null && lineId == prodId) {
          errors.add(
            PayloadViolationModel(
              ruleId: 'PRODUCT_ID_EQUALS_PRODUCT_ID',
              fieldPath: '$basePath.id',
              message:
                  '$basePath ($pName): gửi nhầm id == productId ($lineId)',
              actualValue: '$lineId',
              expectedValue: 'null hoặc billProductId thật',
            ),
          );
        }

        final Object? posObj = item['position'];
        final int pos = posObj is num ? posObj.toInt() : -1;
        if (pos < 1 || !seenPositions.add(pos)) {
          errors.add(
            PayloadViolationModel(
              ruleId: 'PRODUCT_POSITION_INVALID',
              fieldPath: '$basePath.position',
              message: '$basePath ($pName): position=$posObj bị thiếu hoặc trùng',
              actualValue: '$posObj',
              expectedValue: 'số nguyên dương không trùng',
            ),
          );
        }

        _validateChildList(
          errors: errors,
          children: item['toppings'],
          parentPath: '$basePath.toppings',
          parentPos: pos,
          seenPositions: seenPositions,
          expectedChildType: 1,
          expectedIsTopping: true,
          requireWarehouse: true,
        );
        _validateChildList(
          errors: errors,
          children: item['combos'],
          parentPath: '$basePath.combos',
          parentPos: pos,
          seenPositions: seenPositions,
          expectedChildType: 4,
          expectedIsTopping: false,
          requireWarehouse: true,
        );
        _validateVoucherChildren(
          errors: errors,
          children: item['voucherProducts'],
          parentPath: '$basePath.voucherProducts',
        );
      }
    }

    return errors;
  }

  void _validateChildList({
    required List<PayloadViolationModel> errors,
    required Object? children,
    required String parentPath,
    required int parentPos,
    required Set<int> seenPositions,
    required int expectedChildType,
    required bool expectedIsTopping,
    required bool requireWarehouse,
  }) {
    if (children is! List<Object?>) return;
    for (var i = 0; i < children.length; i++) {
      final Object? item = children[i];
      if (item is! Map<Object?, Object?>) continue;
      final String p = '$parentPath[$i]';
      final String name = (item['productName'] ?? p).toString();

      if (item['childType'] != expectedChildType) {
        errors.add(
          PayloadViolationModel(
            ruleId: 'CHILD_TYPE_MISMATCH',
            fieldPath: '$p.childType',
            message:
                '$name: childType=${item['childType']} != $expectedChildType',
            actualValue: '${item['childType']}',
            expectedValue: '$expectedChildType',
          ),
        );
      }
      final bool isTopping = item['isTopping'] == true;
      if (isTopping != expectedIsTopping) {
        errors.add(
          PayloadViolationModel(
            ruleId: 'CHILD_IS_TOPPING_MISMATCH',
            fieldPath: '$p.isTopping',
            message: '$name: isTopping=$isTopping != $expectedIsTopping',
            actualValue: '$isTopping',
            expectedValue: '$expectedIsTopping',
          ),
        );
      }
      final Object? ppuid = item['productProductUnitId'];
      if (ppuid is! num || ppuid.toInt() < 1) {
        errors.add(
          PayloadViolationModel(
            ruleId: 'CHILD_PPUID_INVALID',
            fieldPath: '$p.productProductUnitId',
            message: '$name: productProductUnitId=$ppuid phải >= 1',
            actualValue: '$ppuid',
            expectedValue: '>= 1',
          ),
        );
      }
      if (requireWarehouse && item['warehouseId'] == null) {
        errors.add(
          PayloadViolationModel(
            ruleId: 'CHILD_WAREHOUSE_MISSING',
            fieldPath: '$p.warehouseId',
            message: '$name: thiếu warehouseId (BE sẽ không trừ kho)',
            actualValue: 'null',
            expectedValue: 'non-null warehouseId',
          ),
        );
      }
      final Object? posObj = item['position'];
      final int pos = posObj is num ? posObj.toInt() : -1;
      if (pos <= parentPos || !seenPositions.add(pos)) {
        errors.add(
          PayloadViolationModel(
            ruleId: 'CHILD_POSITION_INVALID',
            fieldPath: '$p.position',
            message:
                '$name: position=$posObj phải > parent ($parentPos) và không trùng',
            actualValue: '$posObj',
            expectedValue: '> $parentPos',
          ),
        );
      }
    }
  }

  void _validateVoucherChildren({
    required List<PayloadViolationModel> errors,
    required Object? children,
    required String parentPath,
  }) {
    if (children is! List<Object?>) return;
    for (var i = 0; i < children.length; i++) {
      final Object? item = children[i];
      if (item is! Map<Object?, Object?>) continue;
      final String p = '$parentPath[$i]';
      final String name = (item['productName'] ?? p).toString();
      if (item['voucherId'] == null) {
        errors.add(
          PayloadViolationModel(
            ruleId: 'VOUCHER_ID_MISSING',
            fieldPath: '$p.voucherId',
            message: '$name: dòng voucherProducts thiếu voucherId',
            actualValue: 'null',
            expectedValue: 'non-null voucherId',
          ),
        );
      }
      if (item['feature'] == 2 && _num(item['vatAmount']).abs() > moneyTolerance) {
        errors.add(
          PayloadViolationModel(
            ruleId: 'VOUCHER_GIFT_VAT_NONZERO',
            fieldPath: '$p.vatAmount',
            message: '$name: dòng quà tặng (feature=2) phải có vatAmount == 0',
            actualValue: '${item['vatAmount']}',
            expectedValue: '0',
          ),
        );
      }
    }
  }

  double _num(Object? value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? 0.0;
    return 0.0;
  }
}

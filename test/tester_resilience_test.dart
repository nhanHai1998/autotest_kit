import 'package:autotest_kit/src/replay/replay_target_resolver.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ReplayTargetResolver cross-device Phone<->Tablet suffix matching', () {
    test('extractActionSuffix parses canonical action suffixes', () {
      expect(
        ReplayTargetResolver.extractActionSuffix(
          'product_productmanagement_inp_common_field_productname',
        ),
        '_inp_common_field_productname',
      );
      expect(
        ReplayTargetResolver.extractActionSuffix(
          'product_proddetail_btn_common_action_save',
        ),
        '_btn_common_action_save',
      );
      expect(
        ReplayTargetResolver.extractActionSuffix(
          '(?:product_productmanagement|product_proddetail)_btn_common_action_save',
        ),
        isNull,
      );
    });

    test('matches Tablet master-detail key with Phone detail route key in same module', () {
      expect(
        ReplayTargetResolver.matchesCrossDeviceSuffix(
          candidateId: 'product_proddetail_inp_common_field_productname',
          recordedId: 'product_productmanagement_inp_common_field_productname',
        ),
        isTrue,
      );
      expect(
        ReplayTargetResolver.matchesCrossDeviceSuffix(
          candidateId: 'product_productgroupdetail_btn_common_action_update',
          recordedId: 'product_productgroup_btn_common_action_update',
        ),
        isTrue,
      );
      expect(
        ReplayTargetResolver.matchesCrossDeviceSuffix(
          candidateId: 'sheet_product_filter_btn_common_action_apply',
          recordedId: 'product_filterproduct_btn_common_action_apply',
        ),
        isTrue,
      );
    });

    test('blocks cross-module mismatches for safety', () {
      expect(
        ReplayTargetResolver.matchesCrossDeviceSuffix(
          candidateId: 'customer_detail_btn_common_action_save',
          recordedId: 'product_proddetail_btn_common_action_save',
        ),
        isFalse,
      );
      expect(
        ReplayTargetResolver.matchesCrossDeviceSuffix(
          candidateId: 'product_proddetail_btn_common_action_delete',
          recordedId: 'product_proddetail_btn_common_action_save',
        ),
        isFalse,
      );
    });
  });
}

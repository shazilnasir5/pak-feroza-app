// Phone-link scan latency (build #7, item 2): the desktop Scan card
// must pick a phone scan up within ~half a second, not up to 2s.
import 'package:flutter_test/flutter_test.dart';
import 'package:na_traders/phone_link_common.dart';

void main() {
  test('phone-link poll interval is 500ms (was 2s in build #6)', () {
    expect(kPhoneLinkPollInterval, const Duration(milliseconds: 500));
  });
}

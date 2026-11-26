import 'package:badminton_hub/core/areas.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('codes used by the backend seed and the onboarding picker have names', () {
    expect(areaName('hcm_q7'), 'Quận 7');
    expect(areaName('hcm_q10'), 'Quận 10');
    expect(areaName('hcm_tan_binh'), 'Tân Bình');
    expect(areaName('hcm_phu_nhuan'), 'Phú Nhuận');
    expect(areaName('hcm_binh_thanh'), 'Bình Thạnh');
    expect(areaName('hcm_thu_duc'), 'Thủ Đức');
    expect(areaName(' HCM_Q3 '), 'Quận 3');
  });

  test('unknown numbered districts still read "Quận n"; anything else unknown is hidden (null), never the code', () {
    expect(areaName('hn_q9'), 'Quận 9');
    expect(areaName('ha-dong'), isNull);
    expect(areaName(''), isNull);
    expect(areaName(null), isNull);
  });

  test('reverse lookup for name pickers', () {
    expect(areaCodeOf('Quận 7'), 'hcm_q7');
    expect(areaCodeOf('Bình Thạnh'), 'hcm_binh_thanh');
    expect(areaCodeOf('Sao Hỏa'), isNull);
  });
}

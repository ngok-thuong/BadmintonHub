import 'package:badminton_hub/core/ui/shuttle3d.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final v in ShuttleVariant.values) {
    testWidgets('shuttle $v', (t) async {
      await t.binding.setSurfaceSize(const Size(360, 360));
      await t.pumpWidget(MaterialApp(home: ColoredBox(color: const Color(0xFF0B1026), child: SizedBox(width: 360, height: 360, child: Shuttle3D(variant: v)))));
      for (var i = 0; i < 120; i++) { await t.pump(const Duration(milliseconds: 16)); }
      await expectLater(find.byType(Shuttle3D), matchesGoldenFile('shuttle_${v.name}.png'));
    });
  }
}

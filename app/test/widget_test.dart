import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:openwasd_app/main.dart';
import 'package:openwasd_app/models/openwasd_models.dart';
import 'package:openwasd_app/services/engine_client.dart';

void main() {
  testWidgets('OpenWASD renders Stadia preset, shift layers, and interactive test pad',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final client = EngineClient(autoConnect: false);
    addTearDown(client.dispose);

    await tester.pumpWidget(OpenWasdApp(client: client));
    await tester.pumpAndSettle();

    // Verify branding, Stadia preset, and Apply Remap button
    expect(find.text('OpenWASD'), findsOneWidget);
    expect(find.text('APPLY REMAP'), findsOneWidget);
    expect(find.textContaining('Google Stadia'), findsWidgets);

    // Toggle Remap Active
    await tester.tap(find.text('APPLY REMAP'));
    await tester.pumpAndSettle();
    expect(find.text('REMAP ACTIVE'), findsOneWidget);

    // Navigate to Sticks screen
    await tester.tap(find.text('Sticks'));
    await tester.pumpAndSettle();
    expect(find.text('Analog Sticks & Triggers'), findsOneWidget);
    expect(find.text('Instant Hair-Trigger Mode'), findsNWidgets(2));

    // Navigate to Profiles screen
    await tester.tap(find.text('Profiles'));
    await tester.pumpAndSettle();
    expect(find.text('Profiles & Presets'), findsOneWidget);

    // Navigate to Devices screen and test simulated Stadia Assistant -> Shift Layer 1
    await tester.tap(find.text('Devices'));
    await tester.pumpAndSettle();
    expect(find.text('Controllers & OS Driver Setup'), findsOneWidget);
    expect(find.text('Interactive Stadia / Universal Test Pad'), findsOneWidget);

    // Hold Assistant + A in simulated mode -> should activate Layer 1 and Mouse Left Click!
    client.updateSimulatedInput(
      const ControllerInputState(buttons: {LogicalButton.assistant, LogicalButton.south}),
    );
    await tester.pumpAndSettle();
    expect(client.outputFrame.activeLayer, 1);
    expect(client.outputFrame.heldMouseButtons.contains('left'), isTrue);
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:openwasd_app/main.dart';
import 'package:openwasd_app/models/openwasd_models.dart';
import 'package:openwasd_app/services/engine_client.dart';

void main() {
  testWidgets('OpenWASD shows detected BT controller, target profile picker, and live Xbox 360 conversion',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final client = EngineClient(autoConnect: false);
    addTearDown(client.dispose);

    // Simulate a real Google Stadia Bluetooth controller connected
    client.devices = [
      const DeviceInfo(
        id: 'hid:stadia-bt-1',
        name: 'Google Stadia Controller',
        vendorId: 0x18D1,
        productId: 0x9400,
        kind: 'google_stadia',
        connection: 'bluetooth',
        connected: true,
        isSimulated: false,
      ),
      client.devices.first,
    ];
    client.selectedDeviceId = 'hid:stadia-bt-1';

    await tester.pumpWidget(OpenWasdApp(client: client));
    await tester.pumpAndSettle();

    // Step 1: Connected Google Stadia Bluetooth controller is displayed clearly
    expect(find.text('OpenWASD'), findsOneWidget);
    expect(find.text('Google Stadia Controller'), findsWidgets);
    expect(find.text('BLUETOOTH'), findsOneWidget);
    expect(find.text('VID:PID 18D1:9400'), findsOneWidget);

    // Step 2: Xbox 360 target profile is shown & selected by default
    expect(find.text('Xbox 360 Controller'), findsOneWidget);
    expect(find.text('START CONVERTING'), findsOneWidget);

    // Start converting to Virtual Xbox 360
    await tester.tap(find.text('START CONVERTING'));
    await tester.pumpAndSettle();
    expect(find.textContaining('ACTIVE: CONVERTING TO VIRTUAL XBOX 360'), findsOneWidget);

    // Live input monitor reflects A button pressed on Stadia -> Xbox A output
    client.updateSimulatedInput(
      const ControllerInputState(buttons: {LogicalButton.south}),
    );
    await tester.pumpAndSettle();
    expect(client.outputFrame.gamepadButtons.contains(LogicalButton.south), isTrue);
  });

  testWidgets('Shows waiting message when no physical controller is plugged in',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final client = EngineClient(autoConnect: false);
    addTearDown(client.dispose);

    await tester.pumpWidget(OpenWasdApp(client: client));
    await tester.pumpAndSettle();

    expect(find.text('No controller detected yet'), findsOneWidget);
    expect(find.text('Test with Virtual Pad'), findsOneWidget);
  });
}

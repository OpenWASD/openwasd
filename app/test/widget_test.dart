import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:openwasd_app/main.dart';
import 'package:openwasd_app/models/openwasd_models.dart';
import 'package:openwasd_app/services/engine_client.dart';

void main() {
  testWidgets('Target boxes are greyed out and unclickable when no input device is connected',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(884, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final client = EngineClient(autoConnect: false);
    addTearDown(client.dispose);

    await tester.pumpWidget(OpenWasdApp(client: client));
    await tester.pumpAndSettle();

    expect(find.text('NO INPUT'), findsOneWidget);
    expect(find.text('Connect input'), findsNWidgets(3));
    expect(find.byKey(const ValueKey('window_minimize_btn')), findsOneWidget);
    expect(find.byKey(const ValueKey('window_close_btn')), findsOneWidget);

    // Tapping a greyed-out target square while no input is connected must do nothing
    await tester.tap(find.text('Xbox 360\nController'));
    await tester.pumpAndSettle();
    expect(client.remapEnabled, isFalse);
  });

  testWidgets('Single connected Stadia BT controller renders square boxes, converts on click, and stops globally',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(884, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final client = EngineClient(autoConnect: false);
    addTearDown(client.dispose);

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

    // Detected Stadia BT box + target square boxes visible with no scrolling
    expect(find.text('BLUETOOTH'), findsOneWidget);
    expect(find.text('Google Stadia Controller'), findsWidgets);
    expect(find.text('Xbox 360\nController'), findsOneWidget);
    expect(find.text('DualShock\nController'), findsOneWidget);
    expect(find.text('Switch\nController'), findsOneWidget);
    expect(find.text('Stopped'), findsOneWidget);

    // Clicking Xbox 360 square starts converting immediately
    await tester.tap(find.text('Xbox 360\nController'));
    await tester.pumpAndSettle();
    expect(client.remapEnabled, isTrue);
    expect(client.activeProfile.id, 'preset-xbox360');
    expect(find.text('Stop Converting'), findsOneWidget);

    // Clicking Switch square switches immediately while staying active
    await tester.tap(find.text('Switch\nController'));
    await tester.pumpAndSettle();
    expect(client.remapEnabled, isTrue);
    expect(client.activeProfile.id, 'preset-switch');

    // Global Stop button halts converting
    await tester.tap(find.text('Stop Converting'));
    await tester.pumpAndSettle();
    expect(client.remapEnabled, isFalse);
    expect(find.text('Stopped'), findsOneWidget);
  });

  testWidgets('Input square turns into a dropdown when 2 or more physical controllers are connected',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(884, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final client = EngineClient(autoConnect: false);
    addTearDown(client.dispose);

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
      const DeviceInfo(
        id: 'hid:ds5-usb-1',
        name: 'Sony DualSense Controller',
        vendorId: 0x054C,
        productId: 0x0CE6,
        kind: 'dual_sense',
        connection: 'usb',
        connected: true,
        isSimulated: false,
      ),
      client.devices.first,
    ];
    client.selectedDeviceId = 'hid:stadia-bt-1';

    await tester.pumpWidget(OpenWasdApp(client: client));
    await tester.pumpAndSettle();

    expect(find.text('2 DETECTED'), findsOneWidget);
    expect(find.byKey(const ValueKey('multi_device_dropdown')), findsOneWidget);
  });

  testWidgets('Pressing buttons does not shift controller outline height, and Stop clears active input',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(884, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final client = EngineClient(autoConnect: false);
    addTearDown(client.dispose);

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

    // Start converting to Xbox 360
    await tester.tap(find.text('Xbox 360\nController'));
    await tester.pumpAndSettle();

    final outlineFinder = find.byType(Image).last;
    final rectBefore = tester.getRect(outlineFinder);

    // Simulate multiple simultaneous pressed buttons
    client.inputState = const ControllerInputState(
      buttons: {LogicalButton.south, LogicalButton.assistant, LogicalButton.capture},
    );
    client.outputFrame = const VirtualOutputFrame(
      gamepadButtons: {LogicalButton.south},
    );
    client.notifyListeners();
    await tester.pumpAndSettle();

    final rectDuringPress = tester.getRect(outlineFinder);
    expect(rectDuringPress.top, equals(rectBefore.top));
    expect(rectDuringPress.height, equals(rectBefore.height));
    expect(find.text('Assistant'), findsOneWidget);
    expect(find.text('Capture'), findsOneWidget);

    // Clicking Stop Converting clears active input badges and stops showing input on outline
    await tester.tap(find.text('Stop Converting'));
    await tester.pumpAndSettle();

    expect(client.remapEnabled, isFalse);
    expect(client.inputState.buttons, isEmpty);
    expect(client.outputFrame.gamepadButtons, isEmpty);
    expect(find.text('Assistant'), findsNothing);
    expect(find.text('Capture'), findsNothing);
    expect(tester.getRect(outlineFinder).height, equals(rectBefore.height));
  });

  testWidgets('Dark/Light slider replaces Scan button and switches to website-matched Light theme',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(884, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final client = EngineClient(autoConnect: false);
    addTearDown(client.dispose);

    await tester.pumpWidget(OpenWasdApp(client: client));
    await tester.pumpAndSettle();

    // Scan button is replaced by the theme slider; defaults to Dark mode
    expect(find.text('Scan'), findsNothing);
    final slider = find.byKey(const ValueKey('theme_mode_slider'));
    expect(slider, findsOneWidget);

    var scaffoldCtx = tester.element(find.byType(Scaffold));
    expect(Theme.of(scaffoldCtx).brightness, Brightness.dark);

    // Toggle to Light mode (website palette: warm white canvas & Signal Orange accent)
    await tester.tap(slider);
    await tester.pumpAndSettle();

    scaffoldCtx = tester.element(find.byType(Scaffold));
    expect(Theme.of(scaffoldCtx).brightness, Brightness.light);
    expect(Theme.of(scaffoldCtx).scaffoldBackgroundColor, const Color(0xFFF6F6F4));
    expect(Theme.of(scaffoldCtx).colorScheme.primary, const Color(0xFFF45100));

    // Toggle back to Dark mode
    await tester.tap(slider);
    await tester.pumpAndSettle();

    scaffoldCtx = tester.element(find.byType(Scaffold));
    expect(Theme.of(scaffoldCtx).brightness, Brightness.dark);
  });
}

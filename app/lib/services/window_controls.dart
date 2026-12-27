import 'package:flutter/services.dart';

/// Thin bridge to native desktop window controls (minimize, close, frameless drag).
class WindowControls {
  static const _channel = MethodChannel('openwasd/window');

  static Future<void> minimize() async {
    try {
      await _channel.invokeMethod<void>('minimize');
    } on MissingPluginException {
      // Safe no-op in widget tests or platforms without custom window chrome.
    }
  }

  static Future<void> close() async {
    try {
      await _channel.invokeMethod<void>('close');
    } on MissingPluginException {
      // Safe no-op in widget tests or platforms without custom window chrome.
    }
  }

  static Future<void> startDrag() async {
    try {
      await _channel.invokeMethod<void>('startDrag');
    } on MissingPluginException {
      // Safe no-op in widget tests or platforms without custom window chrome.
    }
  }
}

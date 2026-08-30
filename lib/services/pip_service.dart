import 'dart:async';
import 'package:flutter/services.dart';

class PipService {
  static const MethodChannel _channel = MethodChannel('com.genoin.hdtv/pip');

  static Function(bool isInPip)? _onPipModeChangedListener;
  static Function(String action)? _onPipActionListener;

  static void init({
    Function(bool isInPip)? onPipModeChanged,
    Function(String action)? onPipAction,
  }) {
    _onPipModeChangedListener = onPipModeChanged;
    _onPipActionListener = onPipAction;

    _channel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'onPipModeChanged':
          final bool isInPip = call.arguments as bool? ?? false;
          if (_onPipModeChangedListener != null) {
            _onPipModeChangedListener!(isInPip);
          }
          break;
        case 'onPipAction':
          final String action = call.arguments as String? ?? '';
          if (_onPipActionListener != null) {
            _onPipActionListener!(action);
          }
          break;
      }
    });
  }

  static Future<bool> isPipSupported() async {
    try {
      final bool supported = await _channel.invokeMethod('isPipSupported') ?? false;
      return supported;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> isPipActive() async {
    try {
      final bool active = await _channel.invokeMethod('isPipActive') ?? false;
      return active;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> enterPipMode({int width = 16, int height = 9, bool isPlaying = true}) async {
    try {
      final bool success = await _channel.invokeMethod('enterPipMode', {
            'width': width,
            'height': height,
            'isPlaying': isPlaying,
          }) ??
          false;
      return success;
    } catch (_) {
      return false;
    }
  }

  static Future<void> updatePlaybackState(bool isPlaying) async {
    try {
      await _channel.invokeMethod('updatePlaybackState', {
        'isPlaying': isPlaying,
      });
    } catch (_) {}
  }
}

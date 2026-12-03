import 'package:flutter/material.dart' show Brightness;
import 'package:flutter_test/flutter_test.dart';

import 'package:base_command/theme/app_theme.dart';

void main() {
  test('AppTheme exposes dark theme', () {
    expect(AppTheme.dark.brightness, Brightness.dark);
  });
}

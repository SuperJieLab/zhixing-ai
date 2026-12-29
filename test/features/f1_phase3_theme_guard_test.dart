import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('UI 代码不残留旧 AppTheme、私有颜色/字号/间距/圆角', () {
    final files = <File>[
      ...Directory('lib/features')
          .listSync(recursive: true)
          .whereType<File>()
          .where((file) => file.path.endsWith('.dart')),
      File('lib/app_shell.dart'),
      File('lib/core/ui/in_app_banner.dart'),
    ];
    expect(files, isNotEmpty);

    final checks = <String, RegExp>{
      'AppTheme reference': RegExp(r'AppTheme\.'),
      'numeric fontSize': RegExp(r'fontSize:\s*[0-9]'),
      'private Colors.*': RegExp(r'Colors\.(?!transparent\b)[A-Za-z]'),
      'Color(0x..)': RegExp(r'Color\(0x'),
      'Color.from*': RegExp(r'Color\.from[A-Za-z]*'),
      'numeric EdgeInsets': RegExp(r'EdgeInsets\.[A-Za-z]+\([^)]*[0-9]'),
      'EdgeInsetsDirectional': RegExp(r'EdgeInsetsDirectional'),
      'numeric SizedBox': RegExp(r'SizedBox\((?:height|width):\s*[0-9]'),
      'numeric BorderRadius': RegExp(r'BorderRadius\.(?:circular|only|vertical|horizontal)\([0-9]'),
      'numeric Radius': RegExp(r'Radius\.(?:circular|elliptical)\([0-9]'),
      'numeric letterSpacing': RegExp(r'letterSpacing:\s*[0-9]'),
    };

    final violations = <String>[];
    for (final file in files) {
      final lines = file.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        for (final check in checks.entries) {
          if (check.value.hasMatch(lines[i])) {
            violations.add('${file.path}:${i + 1}: ${check.key}: ${lines[i].trim()}');
          }
        }
      }
    }
    expect(violations, isEmpty, reason: violations.join('\n'));
  });

  test('旧 AppTheme 静态色板已经移除', () {
    final source = File('lib/core/ui/theme.dart').readAsStringSync();
    expect(source.contains('static const Color'), isFalse);
    expect(source.contains('Color(0x'), isFalse);
  });
}

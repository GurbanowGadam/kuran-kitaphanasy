import 'dart:async';

import 'package:kuran_kitaphanasy/reader/settings/reader_preferences.dart';

/// Most reader widget tests were written for left-right paging, the app's
/// default before 2026-11-29. They keep testing that mode explicitly; the real
/// default (top-to-bottom) is covered by page_turn_default_test.dart.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  defaultVerticalPages = false;
  await testMain();
}

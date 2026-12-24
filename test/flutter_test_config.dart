import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:leak_tracker_flutter_testing/leak_tracker_flutter_testing.dart';

/// Configuration shared by all the tests of this package.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  // Undisposed controllers, animations, images, etc. fail the test that created
  // them. Not in a browser: Flutter itself leaks something there each time that a
  // test looks at the pixels of a widget.
  if (!kIsWeb) LeakTesting.enable();
  LeakTesting.settings = LeakTesting.settings.withIgnored(
    createdByTestHelpers: true,
  );

  await testMain();
}

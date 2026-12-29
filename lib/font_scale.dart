import 'package:flutter/foundation.dart';

/// Multiplies every font size made with ts() (theme.dart). 1.0 = normal.
/// TEST: the slider on the Bus Timings screen changes this live (until the app is closed).
final ValueNotifier<double> kFontScale = ValueNotifier<double>(1.0);

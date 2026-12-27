import 'package:flutter/widgets.dart';

/// Whether the system asks for less motion. An iPhone's Reduce Motion is not
/// among what `MediaQuery.disableAnimations` tells of.
bool asksForLessMotion(BuildContext context) =>
    (MediaQuery.maybeDisableAnimationsOf(context) ?? false) ||
    WidgetsBinding
        .instance
        .platformDispatcher
        .accessibilityFeatures
        .reduceMotion;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Runs [then], which has widgets built again, for [state]: at once, or after
/// the frame while widgets are built, when none can be marked. An app may move
/// the camera then, as from the `dispose` of a panel that closes.
void whenBuilt(State state, VoidCallback then) {
  final scheduler = SchedulerBinding.instance;
  if (scheduler.schedulerPhase != SchedulerPhase.persistentCallbacks) {
    return then();
  }
  scheduler.addPostFrameCallback((_) {
    if (state.mounted) then();
  });
}

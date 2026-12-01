import 'dart:convert';

import 'package:digigym_backend_client/digigym_backend_client.dart';

/// Version 2 is deliberately not a version-1 history-details envelope. An older
/// app must retain an unreadable detailed draft rather than save it as legacy.
/// Instances are private working copies; the controller only publishes copies.
class WorkoutSessionDraft {
  final String ownerId;
  WorkoutFinalizationRequest activity;
  String? currentExerciseId;
  String phase;
  String remoteState;
  String? pendingJson;
  WorkoutFinalizationReceipt? receipt;
  final Map<String, ({String setId, String signature})> events;
  final Map<String, int> nextOrders;

  WorkoutSessionDraft({
    required this.ownerId,
    required this.activity,
    this.currentExerciseId,
    this.phase = 'paused',
    this.remoteState = 'none',
    this.pendingJson,
    this.receipt,
    Map<String, ({String setId, String signature})>? events,
    Map<String, int>? nextOrders,
  }) : events = events ?? {},
       nextOrders = nextOrders ?? {};

  Map<String, dynamic> toJson() => {
    'draftVersion': 2,
    'mode': 'detailed',
    'ownerId': ownerId,
    'activity': activity.toJson(),
    'currentExerciseId': currentExerciseId,
    'phase': phase,
    'remoteState': remoteState,
    'pendingJson': pendingJson,
    'receipt': receipt?.toJson(),
    'events': {
      for (final e in events.entries)
        e.key: {'setId': e.value.setId, 'signature': e.value.signature},
    },
    'nextOrders': nextOrders,
  };

  String encode() => jsonEncode(toJson());
  WorkoutSessionDraft copy() => WorkoutSessionDraft.decode(encode());
  factory WorkoutSessionDraft.decode(String value) {
    final j = jsonDecode(value) as Map<String, dynamic>;
    if (j['draftVersion'] != 2 || j['mode'] != 'detailed') {
      throw const FormatException('Unsupported workout draft');
    }
    return WorkoutSessionDraft(
      ownerId: j['ownerId'] as String,
      activity: WorkoutFinalizationRequest.fromJson(
        j['activity'] as Map<String, dynamic>,
      ),
      currentExerciseId: j['currentExerciseId'] as String?,
      phase: j['phase'] as String,
      remoteState: j['remoteState'] as String,
      pendingJson: j['pendingJson'] as String?,
      receipt: j['receipt'] == null
          ? null
          : WorkoutFinalizationReceipt.fromJson(
              j['receipt'] as Map<String, dynamic>,
            ),
      events: {
        for (final e in (j['events'] as Map<String, dynamic>).entries)
          e.key: (
            setId: e.value['setId'] as String,
            signature: e.value['signature'] as String,
          ),
      },
      nextOrders: {
        for (final e in (j['nextOrders'] as Map<String, dynamic>).entries)
          e.key: e.value as int,
      },
    );
  }
}

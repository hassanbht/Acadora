import 'dart:math';

/// Phase 2 (P1/§29) — who owns an offline command, and how command ids are made.
///
/// * The server's idempotency key (`sync_command_log.CommandId`) is a GUID. Commands used to get ids like
///   `att-<millis>`, which the server could not even deserialize, so no offline command was ever accepted.
/// * Every queued command remembers the user who recorded it. The outbox only replays commands of the user who
///   is signed in now: after a user switch, teacher A's unsent attendance is never sent with teacher B's token
///   (it waits until A signs in again). The owner id is local bookkeeping — the server always takes the actor
///   from the token and never from the payload.
class SyncOwnership {
  SyncOwnership._();

  /// Set by AuthController on every successful sign-in, cleared on logout / session expiry.
  static String? currentUserId;

  /// Local-only payload key; stripped before the command is sent to the server.
  static const String ownerPayloadKey = '__ownerUserId';

  static final Random _random = Random.secure();
  static final RegExp _guidPattern =
      RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$');

  /// RFC 4122 version-4 GUID (generated once per command; never regenerated on retry).
  static String newCommandId() {
    final b = List<int>.generate(16, (_) => _random.nextInt(256));
    b[6] = (b[6] & 0x0f) | 0x40;
    b[8] = (b[8] & 0x3f) | 0x80;
    String hex(int from, int to) =>
        b.sublist(from, to).map((x) => x.toRadixString(16).padLeft(2, '0')).join();
    return '${hex(0, 4)}-${hex(4, 6)}-${hex(6, 8)}-${hex(8, 10)}-${hex(10, 16)}';
  }

  static bool isGuid(String value) => _guidPattern.hasMatch(value);
}

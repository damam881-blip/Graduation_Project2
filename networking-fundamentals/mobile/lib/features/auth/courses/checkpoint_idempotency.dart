import 'dart:math';

/// Generates a lowercase UUID v4 idempotency key for checkpoint submissions.
///
/// The backend validates the key against the UUID v4 grammar, so the version
/// nibble is forced to `4` and the variant nibble to RFC 4122 (`8`-`b`).
String generateCheckpointIdempotencyKey({Random? random}) {
  return generateIdempotencyKey(random: random);
}

/// Generates a lowercase UUID v4 key for assessment mutations.
String generateIdempotencyKey({Random? random}) {
  final source = random ?? Random.secure();
  final bytes = List<int>.generate(16, (_) => source.nextInt(256));

  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;

  final hex = bytes
      .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
      .join();

  return '${hex.substring(0, 8)}-'
      '${hex.substring(8, 12)}-'
      '${hex.substring(12, 16)}-'
      '${hex.substring(16, 20)}-'
      '${hex.substring(20)}';
}

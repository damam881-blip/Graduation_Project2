/// Pure IPv4/CIDR arithmetic used by the offline subnet calculator.
///
/// Everything here is deterministic and network-free so the calculator behaves
/// identically with or without connectivity. Addresses are unsigned 32-bit
/// integers; Dart integers are wide enough on every supported platform.
library;

import 'dart:math' as math;

final RegExp _octetPattern = RegExp(r'^\d{1,3}$');

/// Invalid dotted-quad input. [code] is `octets` or `range`.
class Ipv4FormatException implements Exception {
  const Ipv4FormatException(this.code);

  final String code;

  @override
  String toString() => 'Ipv4FormatException($code)';
}

/// Invalid prefix length (outside `/0`..`/32`).
class PrefixRangeException implements Exception {
  const PrefixRangeException();

  @override
  String toString() => 'PrefixRangeException';
}

/// Parses `a.b.c.d` into a 32-bit integer.
int parseIpv4(String input) {
  final parts = input.trim().split('.');

  if (parts.length != 4) {
    throw const Ipv4FormatException('octets');
  }

  var result = 0;

  for (final part in parts) {
    if (!_octetPattern.hasMatch(part)) {
      throw const Ipv4FormatException('range');
    }

    final octet = int.parse(part);

    if (octet > 255) {
      throw const Ipv4FormatException('range');
    }

    result = (result << 8) | octet;
  }

  return result;
}

/// Formats a 32-bit integer as `a.b.c.d`.
String formatIpv4(int value) {
  final unsigned = value & 0xFFFFFFFF;
  return '${(unsigned >> 24) & 0xFF}.'
      '${(unsigned >> 16) & 0xFF}.'
      '${(unsigned >> 8) & 0xFF}.'
      '${unsigned & 0xFF}';
}

/// Formats a 32-bit integer as eight binary groups.
String formatBinary(int value) {
  final unsigned = value & 0xFFFFFFFF;
  return List<String>.generate(
    4,
    (index) => ((unsigned >> (24 - index * 8)) & 0xFF)
        .toRadixString(2)
        .padLeft(8, '0'),
    growable: false,
  ).join('.');
}

/// One IPv4 subnet with all derived boundary values.
class Ipv4Subnet {
  const Ipv4Subnet._(this.address, this.prefix);

  /// Builds a subnet for [address] and [prefix], validating the prefix.
  factory Ipv4Subnet(String address, int prefix) {
    if (prefix < 0 || prefix > 32) {
      throw const PrefixRangeException();
    }

    return Ipv4Subnet._(parseIpv4(address), prefix);
  }

  factory Ipv4Subnet.fromInt(int address, int prefix) {
    if (prefix < 0 || prefix > 32) {
      throw const PrefixRangeException();
    }

    return Ipv4Subnet._(address & 0xFFFFFFFF, prefix);
  }

  final int address;
  final int prefix;

  int get mask => prefix == 0 ? 0 : (0xFFFFFFFF << (32 - prefix)) & 0xFFFFFFFF;

  int get wildcard => ~mask & 0xFFFFFFFF;

  int get network => address & mask;

  int get broadcast => network | wildcard;

  int get totalAddresses => 1 << (32 - prefix);

  /// `/32` is a single host route and `/31` is a point-to-point link where both
  /// addresses are usable (RFC 3021). Other prefixes reserve network+broadcast.
  bool get isHostRoute => prefix == 32;

  bool get isPointToPoint => prefix == 31;

  int get usableHosts {
    if (isHostRoute) {
      return 1;
    }

    if (isPointToPoint) {
      return 2;
    }

    return totalAddresses - 2;
  }

  int get firstUsable => isPointToPoint || isHostRoute ? network : network + 1;

  int get lastUsable =>
      isPointToPoint || isHostRoute ? broadcast : broadcast - 1;

  String get networkIp => formatIpv4(network);

  String get broadcastIp => formatIpv4(broadcast);

  String get maskIp => formatIpv4(mask);

  String get wildcardIp => formatIpv4(wildcard);

  String get cidr => '$networkIp/$prefix';

  String get firstUsableIp => formatIpv4(firstUsable);

  String get lastUsableIp => formatIpv4(lastUsable);

  String get hostRange =>
      isHostRoute ? networkIp : '$firstUsableIp - $lastUsableIp';

  String get binaryAddress => formatBinary(address);

  String get binaryMask => formatBinary(mask);

  /// The broadcast label is not meaningful for a `/32` host route.
  String? get broadcastLabel => isHostRoute ? null : broadcastIp;
}

/// One requested subnet in a VLSM plan.
class VlsmRequest {
  const VlsmRequest({required this.name, required this.requiredHosts});

  final String name;
  final int requiredHosts;
}

/// One allocated subnet in a VLSM plan.
class VlsmAllocation {
  const VlsmAllocation({
    required this.name,
    required this.requestedHosts,
    required this.subnet,
  });

  final String name;
  final int requestedHosts;
  final Ipv4Subnet subnet;
}

/// A requested subnet cannot fit inside the base block.
class VlsmOverflowException implements Exception {
  const VlsmOverflowException(this.name, this.requiredHosts, this.baseCidr);

  final String name;
  final int requiredHosts;
  final String baseCidr;

  @override
  String toString() =>
      'VlsmOverflowException($name, $requiredHosts, $baseCidr)';
}

/// Allocates contiguous, aligned subnets from the base block (classic VLSM).
///
/// Each request gets `hosts + 2` addresses rounded up to the next power of two,
/// with a minimum block of four addresses (`/30`). Larger requests are placed
/// first, which is the standard greedy VLSM algorithm. Throws
/// [VlsmOverflowException] when a request cannot fit in the remaining space.
List<VlsmAllocation> planVlsm({
  required Ipv4Subnet base,
  required List<VlsmRequest> requests,
}) {
  if (requests.isEmpty) {
    throw ArgumentError.value(requests, 'requests', 'At least one subnet');
  }

  final ordered = List<VlsmRequest>.from(requests)
    ..sort((a, b) => b.requiredHosts.compareTo(a.requiredHosts));

  var cursor = base.network;
  final allocations = <VlsmAllocation>[];

  for (final request in ordered) {
    if (request.requiredHosts <= 0) {
      throw VlsmOverflowException(
        request.name,
        request.requiredHosts,
        base.cidr,
      );
    }

    final needed = math.max(4, request.requiredHosts + 2);
    var block = 4;
    var prefix = 30;

    while (block < needed) {
      block <<= 1;
      prefix -= 1;
    }

    if (prefix < base.prefix || cursor + block - 1 > base.broadcast) {
      throw VlsmOverflowException(
        request.name,
        request.requiredHosts,
        base.cidr,
      );
    }

    final subnet = Ipv4Subnet.fromInt(cursor, prefix);
    allocations.add(
      VlsmAllocation(
        name: request.name,
        requestedHosts: request.requiredHosts,
        subnet: subnet,
      ),
    );

    cursor += block;
  }

  return allocations;
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:networking_fundamentals/l10n/app_localizations.dart';

import '../../../main.dart';
import 'custom_bottom_nav_bar.dart';
import 'subnet_math.dart';

/// Offline IPv4/CIDR calculator with binary output and a VLSM planner.
///
/// All arithmetic lives in `subnet_math.dart`, where `/0`..`/32` boundaries,
/// `/31` point-to-point links, `/32` host routes and VLSM overflow are covered
/// by unit tests. The screen never shows results that do not match the current
/// inputs.
class SubnetCalculatorScreen extends StatefulWidget {
  const SubnetCalculatorScreen({super.key});

  @override
  State<SubnetCalculatorScreen> createState() => _SubnetCalculatorScreenState();
}

class _SubnetCalculatorScreenState extends State<SubnetCalculatorScreen> {
  final TextEditingController ipController = TextEditingController(
    text: '192.168.10.42',
  );
  final TextEditingController prefixController = TextEditingController(
    text: '24',
  );
  final TextEditingController vlsmController = TextEditingController(
    text: '100, 50, 20, 2',
  );

  late Ipv4Subnet _result;

  String? ipErrorText;
  String? prefixErrorText;
  String? vlsmErrorText;
  bool hasError = false;

  List<VlsmAllocation>? _vlsm;

  @override
  void initState() {
    super.initState();
    _result = Ipv4Subnet('192.168.10.42', 24);
  }

  @override
  void dispose() {
    ipController.dispose();
    prefixController.dispose();
    vlsmController.dispose();
    super.dispose();
  }

  void calculateSubnet() {
    final l10n = AppLocalizations.of(context)!;
    final rawPrefix = prefixController.text.replaceAll('/', '').trim();

    setState(() {
      ipErrorText = null;
      prefixErrorText = null;
      hasError = false;
      _vlsm = null;
      vlsmErrorText = null;
    });

    Ipv4Subnet subnet;

    try {
      final prefix = int.tryParse(rawPrefix);

      if (prefix == null) {
        setState(() {
          prefixErrorText = l10n.usePrefixBetween;
          hasError = true;
        });
        return;
      }

      subnet = Ipv4Subnet(ipController.text, prefix);
    } on Ipv4FormatException {
      setState(() {
        ipErrorText = l10n.eachOctetMustBeNumber;
        hasError = true;
      });
      return;
    } on PrefixRangeException {
      setState(() {
        prefixErrorText = l10n.usePrefixBetween;
        hasError = true;
      });
      return;
    }

    setState(() {
      _result = subnet;
    });
  }

  void planVlsmForCurrentBase() {
    final l10n = AppLocalizations.of(context)!;
    final parts = vlsmController.text
        .split(',')
        .map((part) => part.trim())
        .where((part) => part.isNotEmpty)
        .toList();

    if (parts.isEmpty) {
      setState(() {
        vlsmErrorText = l10n.vlsmNoSubnets;
        _vlsm = null;
      });
      return;
    }

    final hostCounts = <int>[];

    for (final part in parts) {
      final hosts = int.tryParse(part);

      if (hosts == null || hosts <= 0) {
        setState(() {
          vlsmErrorText = l10n.vlsmHostCountInvalid;
          _vlsm = null;
        });
        return;
      }

      hostCounts.add(hosts);
    }

    try {
      final allocations = planVlsm(
        base: _result,
        requests: [
          for (var index = 0; index < hostCounts.length; index++)
            VlsmRequest(
              name: l10n.vlsmSubnetLabel(index + 1),
              requiredHosts: hostCounts[index],
            ),
        ],
      );

      setState(() {
        _vlsm = allocations;
        vlsmErrorText = null;
      });
    } on VlsmOverflowException catch (error) {
      setState(() {
        _vlsm = null;
        vlsmErrorText = l10n.vlsmDoesNotFit(error.requiredHosts, _result.cidr);
      });
    }
  }

  Future<void> copyResults() async {
    final l10n = AppLocalizations.of(context)!;

    final buffer = StringBuffer()
      ..writeln('${l10n.networkAddress}: ${_result.cidr}')
      ..writeln('${l10n.subnetMaskLabel}: ${_result.maskIp}')
      ..writeln('${l10n.wildcardMask}: ${_result.wildcardIp}')
      ..writeln('${l10n.usableHostRange}: ${_result.hostRange}')
      ..writeln('${l10n.broadcastAddress}: ${_result.broadcastIp}')
      ..writeln(l10n.addressesCount(_result.totalAddresses))
      ..writeln(l10n.usableHostsCount(_result.usableHosts))
      ..writeln('${l10n.ipAddress4x8bits}: ${_result.binaryAddress}')
      ..writeln('${l10n.subnetMaskNetworkBits}: ${_result.binaryMask}');

    for (final allocation in _vlsm ?? const <VlsmAllocation>[]) {
      buffer.writeln(
        '${allocation.name}: ${allocation.subnet.cidr} '
        '(${l10n.vlsmRequiredHosts(allocation.requestedHosts)}, '
        '${allocation.subnet.hostRange})',
      );
    }

    try {
      await Clipboard.setData(ClipboardData(text: buffer.toString()));
    } catch (_) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10n.copyFailed),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(l10n.copiedResults),
        backgroundColor: Colors.green,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';

    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 20.0,
                vertical: 12.0,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.offlineNetworkToolkit,
                        style: const TextStyle(
                          fontSize: 8,
                          color: Colors.grey,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        l10n.subnetCalculator,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                  OutlinedButton(
                    onPressed: () => MyApp.maybeOf(context)?.changeLanguage(
                      isArabic ? const Locale('en') : const Locale('ar'),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Color(0xFF1E293B)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                    ),
                    child: Text(
                      isArabic ? 'EN' : 'العربية',
                      style: const TextStyle(
                        color: Color(0xFF0284C7),
                        fontSize: 11,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 20.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.green.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: Colors.green.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.offline_bolt,
                            color: Colors.green,
                            size: 14,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            l10n.offlineOnDevice,
                            style: const TextStyle(
                              fontSize: 9,
                              color: Colors.green,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      l10n.calculateIpv4Subnet,
                      style: const TextStyle(fontSize: 11, color: Colors.grey),
                    ),

                    const SizedBox(height: 16),

                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1E293B).withValues(alpha: 0.4),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: hasError
                              ? Colors.redAccent.withValues(alpha: 0.5)
                              : const Color(0xFF1E293B),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.ipv4Subnet,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            l10n.ipv4Address,
                            style: const TextStyle(
                              fontSize: 11,
                              color: Colors.grey,
                            ),
                          ),
                          const SizedBox(height: 4),

                          TextField(
                            controller: ipController,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                            ),
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              filled: true,
                              fillColor: const Color(0xFF0F172A),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: ipErrorText != null
                                    ? const BorderSide(color: Colors.redAccent)
                                    : BorderSide.none,
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: ipErrorText != null
                                    ? const BorderSide(color: Colors.redAccent)
                                    : BorderSide.none,
                              ),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                            ),
                          ),
                          if (ipErrorText != null) ...[
                            const SizedBox(height: 4),
                            Text(
                              ipErrorText!,
                              style: const TextStyle(
                                color: Colors.redAccent,
                                fontSize: 10,
                              ),
                            ),
                          ],

                          const SizedBox(height: 12),
                          Text(
                            l10n.prefixLengthCidr,
                            style: const TextStyle(
                              fontSize: 11,
                              color: Colors.grey,
                            ),
                          ),
                          const SizedBox(height: 4),

                          TextField(
                            controller: prefixController,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                            ),
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              filled: true,
                              fillColor: const Color(0xFF0F172A),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: prefixErrorText != null
                                    ? const BorderSide(color: Colors.redAccent)
                                    : BorderSide.none,
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: prefixErrorText != null
                                    ? const BorderSide(color: Colors.redAccent)
                                    : BorderSide.none,
                              ),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                            ),
                          ),
                          if (prefixErrorText != null) ...[
                            const SizedBox(height: 4),
                            Text(
                              prefixErrorText!,
                              style: const TextStyle(
                                color: Colors.redAccent,
                                fontSize: 10,
                              ),
                            ),
                          ],

                          const SizedBox(height: 16),
                          SizedBox(
                            width: double.infinity,
                            height: 40,
                            child: ElevatedButton(
                              key: const ValueKey('calculate-subnet'),
                              onPressed: calculateSubnet,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF0284C7),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                              child: Text(
                                l10n.calculateSubnet,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    if (hasError) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.redAccent.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Colors.redAccent.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.error_outline,
                              color: Colors.redAccent,
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                l10n.noResultsGenerated,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Colors.redAccent,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    const SizedBox(height: 16),

                    if (!hasError) ...[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            l10n.subnetResults,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          TextButton.icon(
                            onPressed: copyResults,
                            icon: const Icon(
                              Icons.copy,
                              size: 13,
                              color: Color(0xFF0284C7),
                            ),
                            label: Text(
                              l10n.copyAll,
                              style: const TextStyle(
                                fontSize: 11,
                                color: Color(0xFF0284C7),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1E293B).withValues(alpha: 0.5),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: const Color(0xFF0284C7)
                                .withValues(alpha: 0.3),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildResultRow(l10n.networkAddress, _result.cidr),
                            _buildResultRow(
                              l10n.subnetMaskLabel,
                              _result.maskIp,
                            ),
                            _buildResultRow(
                              l10n.wildcardMask,
                              _result.wildcardIp,
                            ),
                            _buildResultRow(
                              l10n.usableHostRange,
                              _result.hostRange,
                            ),
                            _buildResultRow(
                              l10n.broadcastAddress,
                              _result.broadcastLabel ?? l10n.notAvailableLabel,
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF0284C7)
                                        .withValues(alpha: 0.2),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    l10n.addressesCount(_result.totalAddresses),
                                    style: const TextStyle(
                                      fontSize: 10,
                                      color: Color(0xFF0284C7),
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.green.withValues(alpha: 0.2),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    l10n.usableHostsCount(_result.usableHosts),
                                    style: const TextStyle(
                                      fontSize: 10,
                                      color: Colors.green,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (_result.isPointToPoint) ...[
                              const SizedBox(height: 10),
                              Text(
                                l10n.pointToPointNotice,
                                style: const TextStyle(
                                  fontSize: 10,
                                  color: Colors.grey,
                                  height: 1.4,
                                ),
                              ),
                            ],
                            if (_result.isHostRoute) ...[
                              const SizedBox(height: 10),
                              Text(
                                l10n.hostRouteNotice,
                                style: const TextStyle(
                                  fontSize: 10,
                                  color: Colors.grey,
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),

                      const SizedBox(height: 16),

                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1E293B).withValues(alpha: 0.4),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: const Color(0xFF1E293B)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.binaryConversion,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              l10n.ipAddress4x8bits,
                              style: const TextStyle(
                                fontSize: 10,
                                color: Colors.grey,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _result.binaryAddress,
                              style: const TextStyle(
                                fontSize: 11,
                                color: Color(0xFF0284C7),
                                fontFamily: 'monospace',
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              l10n.subnetMaskNetworkBits,
                              style: const TextStyle(
                                fontSize: 10,
                                color: Colors.grey,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _result.binaryMask,
                              style: const TextStyle(
                                fontSize: 11,
                                color: Color(0xFF0284C7),
                                fontFamily: 'monospace',
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 16),

                      _buildVlsmSection(context, l10n),
                    ],

                    const SizedBox(height: 30),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: const CustomBottomNavBar(currentIndex: 1),
    );
  }

  Widget _buildVlsmSection(BuildContext context, AppLocalizations l10n) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B).withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF1E293B)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.vlsmPlanner,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            l10n.vlsmDescription(_result.cidr),
            style: const TextStyle(fontSize: 11, color: Colors.grey),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: vlsmController,
            style: const TextStyle(color: Colors.white, fontSize: 13),
            decoration: InputDecoration(
              hintText: l10n.vlsmHostsHint,
              hintStyle: const TextStyle(color: Colors.grey, fontSize: 12),
              filled: true,
              fillColor: const Color(0xFF0F172A),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide.none,
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
            ),
          ),
          if (vlsmErrorText != null) ...[
            const SizedBox(height: 6),
            Text(
              vlsmErrorText!,
              style: const TextStyle(color: Colors.redAccent, fontSize: 10),
            ),
          ],
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            height: 40,
            child: ElevatedButton(
              key: const ValueKey('plan-vlsm'),
              onPressed: planVlsmForCurrentBase,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0284C7),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: Text(
                l10n.planSubnets,
                style: const TextStyle(
                  fontSize: 13,
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          for (final allocation in _vlsm ?? const <VlsmAllocation>[]) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF0F172A),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFF1E293B)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        allocation.name,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        allocation.subnet.cidr,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0284C7),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${l10n.vlsmRequiredHosts(allocation.requestedHosts)} · '
                    '${l10n.usableHostsCount(allocation.subnet.usableHosts)}',
                    style: const TextStyle(fontSize: 10, color: Colors.grey),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${l10n.usableHostRange}: ${allocation.subnet.hostRange}',
                    style: const TextStyle(fontSize: 10, color: Colors.grey),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildResultRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 10, color: Colors.grey)),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:networking_fundamentals/features/auth/courses/subnet_calculator_screen.dart';
import 'package:networking_fundamentals/features/auth/courses/subnet_math.dart';
import 'package:networking_fundamentals/l10n/app_localizations.dart';

void main() {
  Future<void> pumpCalculator(WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(
        localizationsDelegates: [AppLocalizations.delegate],
        home: SubnetCalculatorScreen(),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> enterAndCalculate(
    WidgetTester tester, {
    required String ip,
    required String prefix,
  }) async {
    await tester.enterText(find.byType(TextField).at(0), ip);
    await tester.enterText(find.byType(TextField).at(1), prefix);
    await tester.tap(find.byKey(const ValueKey('calculate-subnet')));
    await tester.pumpAndSettle();
  }

  group('subnet arithmetic', () {
    test('covers /0 through /32 boundaries', () {
      final zero = Ipv4Subnet('0.0.0.0', 0);
      expect(zero.maskIp, '0.0.0.0');
      expect(zero.wildcardIp, '255.255.255.255');
      expect(zero.totalAddresses, 4294967296);
      expect(zero.broadcastIp, '255.255.255.255');
      expect(zero.hostRange, '0.0.0.1 - 255.255.255.254');

      final host = Ipv4Subnet('10.0.0.7', 32);
      expect(host.cidr, '10.0.0.7/32');
      expect(host.usableHosts, 1);
      expect(host.totalAddresses, 1);
      expect(host.hostRange, '10.0.0.7');
      expect(host.broadcastLabel, isNull);

      final link = Ipv4Subnet('192.168.1.0', 31);
      expect(link.totalAddresses, 2);
      expect(link.usableHosts, 2);
      expect(link.hostRange, '192.168.1.0 - 192.168.1.1');
    });

    test('derives network, broadcast and host range for /26', () {
      final subnet = Ipv4Subnet('192.168.10.42', 26);

      expect(subnet.cidr, '192.168.10.0/26');
      expect(subnet.maskIp, '255.255.255.192');
      expect(subnet.wildcardIp, '0.0.0.63');
      expect(subnet.broadcastIp, '192.168.10.63');
      expect(subnet.firstUsableIp, '192.168.10.1');
      expect(subnet.lastUsableIp, '192.168.10.62');
      expect(subnet.usableHosts, 62);
      expect(subnet.binaryAddress, '11000000.10101000.00001010.00101010');
      expect(subnet.binaryMask, '11111111.11111111.11111111.11000000');
    });

    test('rejects malformed octets and out-of-range prefixes', () {
      expect(() => parseIpv4('192.168.1'), throwsA(isA<Ipv4FormatException>()));
      expect(
        () => parseIpv4('192.168.1.256'),
        throwsA(isA<Ipv4FormatException>()),
      );
      expect(
        () => parseIpv4('192.168.1.-1'),
        throwsA(isA<Ipv4FormatException>()),
      );
      expect(
        () => parseIpv4('not.an.ip.address'),
        throwsA(isA<Ipv4FormatException>()),
      );
      expect(
        () => Ipv4Subnet('10.0.0.1', 33),
        throwsA(isA<PrefixRangeException>()),
      );
      expect(
        () => Ipv4Subnet('10.0.0.1', -1),
        throwsA(isA<PrefixRangeException>()),
      );
    });

    test('round-trips formatting', () {
      expect(formatIpv4(parseIpv4('203.0.113.9')), '203.0.113.9');
      expect(
        formatBinary(parseIpv4('1.2.3.4')),
        '00000001.00000010.00000011.00000100',
      );
    });

    test('plans VLSM greedily and reports overflow', () {
      final allocations = planVlsm(
        base: Ipv4Subnet('192.168.10.0', 24),
        requests: const [
          VlsmRequest(name: 'A', requiredHosts: 2),
          VlsmRequest(name: 'B', requiredHosts: 100),
          VlsmRequest(name: 'C', requiredHosts: 50),
        ],
      );

      expect(allocations.map((entry) => entry.name), ['B', 'C', 'A']);
      expect(allocations[0].subnet.cidr, '192.168.10.0/25');
      expect(allocations[1].subnet.cidr, '192.168.10.128/26');
      expect(allocations[2].subnet.cidr, '192.168.10.192/30');

      expect(
        () => planVlsm(
          base: Ipv4Subnet('192.168.10.0', 24),
          requests: const [VlsmRequest(name: 'Big', requiredHosts: 500)],
        ),
        throwsA(isA<VlsmOverflowException>()),
      );
    });
  });

  testWidgets('shows the default /24 result for the default address', (
    tester,
  ) async {
    await pumpCalculator(tester);

    expect(find.text('192.168.10.0/24'), findsOneWidget);
    expect(find.text('255.255.255.0'), findsOneWidget);
    expect(find.text('192.168.10.1 - 192.168.10.254'), findsOneWidget);
    expect(find.text('192.168.10.255'), findsOneWidget);
    expect(find.text('256 addresses'), findsOneWidget);
    expect(find.text('254 usable hosts'), findsOneWidget);
    expect(find.text('11000000.10101000.00001010.00101010'), findsOneWidget);
  });

  testWidgets('recalculates a different address and keeps one slash for /24', (
    tester,
  ) async {
    await pumpCalculator(tester);

    await enterAndCalculate(tester, ip: '10.20.30.40', prefix: '/24');

    expect(find.text('10.20.30.0/24'), findsOneWidget);
    expect(find.text('10.20.30.1 - 10.20.30.254'), findsOneWidget);
    expect(find.text('10.20.30.255'), findsOneWidget);
    expect(find.text('256 addresses'), findsOneWidget);
    expect(find.text('254 usable hosts'), findsOneWidget);
    expect(find.text('00001010.00010100.00011110.00101000'), findsOneWidget);
    expect(find.textContaining('//'), findsNothing);
  });

  testWidgets('rejects an invalid IP and hides the previous results', (
    tester,
  ) async {
    await pumpCalculator(tester);

    await enterAndCalculate(tester, ip: '999.1.1.1', prefix: '24');

    expect(
      find.text('Each octet must be a number from 0 to 255.'),
      findsOneWidget,
    );
    expect(find.text('Subnet results'), findsNothing);
    expect(
      find.textContaining('No results generated. Correct the IP address'),
      findsOneWidget,
    );
  });

  testWidgets('rejects an invalid prefix', (tester) async {
    await pumpCalculator(tester);

    await enterAndCalculate(tester, ip: '192.168.1.10', prefix: '33');

    expect(find.text('Use a prefix between /0 and /32.'), findsOneWidget);
    expect(find.text('Subnet results'), findsNothing);
  });

  testWidgets('handles /31 and /32 boundaries in the UI', (tester) async {
    await pumpCalculator(tester);

    await enterAndCalculate(tester, ip: '192.168.1.0', prefix: '31');

    expect(find.text('192.168.1.0/31'), findsOneWidget);
    expect(find.text('192.168.1.0 - 192.168.1.1'), findsOneWidget);
    expect(find.text('2 addresses'), findsOneWidget);
    expect(find.text('2 usable hosts'), findsOneWidget);
    expect(find.textContaining('RFC 3021'), findsOneWidget);

    await enterAndCalculate(tester, ip: '192.168.1.9', prefix: '32');

    expect(find.text('192.168.1.9/32'), findsOneWidget);
    expect(find.text('1 address'), findsOneWidget);
    expect(find.text('1 usable host'), findsOneWidget);
    expect(find.text('Not applicable'), findsOneWidget);
    expect(find.textContaining('host route'), findsOneWidget);
  });

  testWidgets('plans VLSM subnets for the current base block', (tester) async {
    await pumpCalculator(tester);

    await tester.tap(find.byKey(const ValueKey('plan-vlsm')));
    await tester.pumpAndSettle();

    expect(find.text('Subnet 1'), findsOneWidget);
    expect(find.text('192.168.10.0/25'), findsOneWidget);
    expect(find.text('192.168.10.128/26'), findsOneWidget);
    expect(find.text('192.168.10.192/27'), findsOneWidget);
    expect(find.text('192.168.10.224/30'), findsOneWidget);
    expect(find.textContaining('requested hosts'), findsWidgets);
  });

  testWidgets('reports a VLSM request that cannot fit', (tester) async {
    await pumpCalculator(tester);

    await tester.enterText(find.byType(TextField).at(2), '500');
    await tester.tap(find.byKey(const ValueKey('plan-vlsm')));
    await tester.pumpAndSettle();

    expect(
      find.text('500 hosts do not fit inside 192.168.10.0/24.'),
      findsOneWidget,
    );
  });

  testWidgets('copies the full result summary', (tester) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async => null,
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    await pumpCalculator(tester);

    await tester.tap(find.text('Copy all'));
    await tester.pumpAndSettle();

    expect(find.text('Results copied to the clipboard.'), findsOneWidget);
  });
}

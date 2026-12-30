import 'dart:async';
import 'dart:convert';
import 'dart:io';
import '../crypto/vault_crypto.dart';
import '../db/app_db.dart';

class DiscoveredPeer {
  final String roomId;
  final String ip;
  final int port;
  const DiscoveredPeer({
    required this.roomId,
    required this.ip,
    required this.port,
  });
}

/// Zero-server Local Wi-Fi / Hotspot Encrypted Delta Sync
/// Supports BOTH automatic UDP discovery (no IP typing needed!) AND manual IP:Port fallback.
class LanSyncService {
  static const int discoveryPort = 47892;

  HttpServer? _server;
  Timer? _beaconTimer;
  RawDatagramSocket? _beaconSock;

  bool get isHosting => _server != null;

  static Future<String?> getLocalIp() async {
    try {
      final ifaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLoopback: false,
      );
      for (final iface in ifaces) {
        for (final addr in iface.addresses) {
          if (!addr.isLoopback &&
              (addr.address.startsWith('192.168.') ||
                  addr.address.startsWith('10.') ||
                  addr.address.startsWith('172.'))) {
            return addr.address;
          }
        }
      }
      for (final iface in ifaces) {
        if (iface.addresses.isNotEmpty) return iface.addresses.first.address;
      }
    } catch (_) {}
    return null;
  }

  /// Starts a local encrypted HTTP sync server + UDP broadcast beacon so partner finds it automatically.
  Future<({String ip, int port})> startHost(
    AppDb db, {
    required String roomId,
    required String deviceId,
    required String syncSecret,
    void Function(int merged)? onSynced,
  }) async {
    await stopHost();
    final server = await HttpServer.bind(InternetAddress.anyIPv4, 0);
    _server = server;
    final ip = (await getLocalIp()) ?? '127.0.0.1';

    server.listen((HttpRequest req) async {
      try {
        if (req.method == 'POST' && req.uri.path == '/sync') {
          final body = await utf8.decoder.bind(req).join();
          final plain =
              await VaultCrypto.decryptWithPassword(body, syncSecret);
          final merged = await db.mergeIncomingJson(plain);
          final replyPlain = await db.exportSnapshotJson();
          final replyEnc =
              await VaultCrypto.encryptWithPassword(replyPlain, syncSecret);
          req.response
            ..statusCode = HttpStatus.ok
            ..headers.contentType = ContentType.json
            ..write(replyEnc);
          onSynced?.call(merged);
        } else if (req.method == 'GET' && req.uri.path == '/ping') {
          req.response
            ..statusCode = HttpStatus.ok
            ..headers.contentType = ContentType.json
            ..write(jsonEncode({'app': 'GoRich', 'roomId': roomId}));
        } else {
          req.response
            ..statusCode = HttpStatus.notFound
            ..write('Not found');
        }
      } catch (e) {
        req.response
          ..statusCode = HttpStatus.unauthorized
          ..write('Kunci ruang tidak cocok atau data rusak: $e');
      } finally {
        await req.response.close();
      }
    });

    // Start UDP broadcast beacon on local Wi-Fi / Hotspot
    try {
      final sock = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
      sock.broadcastEnabled = true;
      _beaconSock = sock;
      final beaconBytes = utf8.encode(jsonEncode({
        'app': 'GoRich',
        'roomId': roomId.toUpperCase(),
        'deviceId': deviceId,
        'ip': ip,
        'port': server.port,
      }));
      final subnetParts = ip.split('.');
      final subnetBcast = subnetParts.length == 4
          ? InternetAddress(
              '${subnetParts[0]}.${subnetParts[1]}.${subnetParts[2]}.255')
          : null;

      void sendBeacon() {
        try {
          sock.send(
              beaconBytes, InternetAddress('255.255.255.255'), discoveryPort);
          if (subnetBcast != null) {
            sock.send(beaconBytes, subnetBcast, discoveryPort);
          }
        } catch (_) {}
      }

      sendBeacon();
      _beaconTimer =
          Timer.periodic(const Duration(milliseconds: 900), (_) => sendBeacon());
    } catch (_) {
      // Manual IP:Port still works even if UDP broadcast is unavailable
    }

    return (ip: ip, port: server.port);
  }

  Future<void> stopHost() async {
    _beaconTimer?.cancel();
    _beaconTimer = null;
    _beaconSock?.close();
    _beaconSock = null;
    await _server?.close(force: true);
    _server = null;
  }

  /// Listens on local Wi-Fi / Hotspot for partner's GoRich UDP beacon matching [roomId].
  Future<DiscoveredPeer?> discoverPeer({
    required String roomId,
    required String myDeviceId,
    Duration timeout = const Duration(seconds: 5),
  }) async {
    RawDatagramSocket? sock;
    try {
      sock = await RawDatagramSocket.bind(
        InternetAddress.anyIPv4,
        discoveryPort,
        reuseAddress: true,
      );
      final completer = Completer<DiscoveredPeer?>();
      final timer = Timer(timeout, () {
        if (!completer.isCompleted) completer.complete(null);
      });

      sock.listen((event) {
        if (event != RawSocketEvent.read) return;
        final dg = sock?.receive();
        if (dg == null) return;
        try {
          final msg = jsonDecode(utf8.decode(dg.data)) as Map<String, dynamic>;
          if (msg['app'] == 'GoRich' &&
              (msg['roomId'] as String?)?.toUpperCase() ==
                  roomId.toUpperCase() &&
              msg['deviceId'] != myDeviceId) {
            final peerIp = (msg['ip'] as String?) ?? dg.address.address;
            final peerPort = msg['port'] as int?;
            if (peerPort != null && peerPort > 0 && !completer.isCompleted) {
              timer.cancel();
              completer.complete(DiscoveredPeer(
                roomId: roomId,
                ip: peerIp,
                port: peerPort,
              ));
            }
          }
        } catch (_) {}
      });

      final found = await completer.future;
      timer.cancel();
      return found;
    } catch (_) {
      return null;
    } finally {
      sock?.close();
    }
  }

  /// Connects directly to partner's device over local Wi-Fi / Hotspot and exchanges AES-256 encrypted snapshots.
  Future<int> syncWithPeer(
    AppDb db,
    String ip,
    int port,
    String syncSecret,
  ) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 8);
    try {
      final myJson = await db.exportSnapshotJson();
      final encPayload =
          await VaultCrypto.encryptWithPassword(myJson, syncSecret);
      final req = await client.postUrl(Uri.parse('http://$ip:$port/sync'));
      req.headers.contentType = ContentType.json;
      req.write(encPayload);
      final res = await req.close().timeout(const Duration(seconds: 12));
      final respBody = await utf8.decoder.bind(res).join();
      if (res.statusCode == HttpStatus.unauthorized) {
        throw Exception(
            'Kode Ruang / PIN tidak sama di kedua HP. Pastikan keduanya sudah Gabung ke Kode Ruang yang sama.');
      }
      if (res.statusCode != HttpStatus.ok) {
        throw Exception('Gagal sinkronisasi (HTTP ${res.statusCode})');
      }
      final partnerPlain =
          await VaultCrypto.decryptWithPassword(respBody, syncSecret);
      return await db.mergeIncomingJson(partnerPlain);
    } on SocketException catch (e) {
      throw Exception(
          'Tidak bisa menjangkau HP pasangan ($ip:$port). Pastikan kedua HP di Wi-Fi / Hotspot yang sama. (${e.message})');
    } finally {
      client.close();
    }
  }
}

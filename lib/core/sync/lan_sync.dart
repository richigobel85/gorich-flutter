import 'dart:convert';
import 'dart:io';
import '../crypto/vault_crypto.dart';
import '../db/app_db.dart';

/// Zero-server Local Wi-Fi (LAN) Encrypted Delta Sync
/// Works across Android <-> Android and Android <-> iOS on the same home Wi-Fi!
class LanSyncService {
  HttpServer? _server;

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

  /// Starts a temporary encrypted LAN sync listener on the device
  Future<({String ip, int port})> startHost(AppDb db, String roomKey) async {
    await stopHost();
    final server = await HttpServer.bind(InternetAddress.anyIPv4, 0);
    _server = server;
    final ip = (await getLocalIp()) ?? '127.0.0.1';

    server.listen((HttpRequest req) async {
      try {
        if (req.method == 'POST' && req.uri.path == '/sync') {
          final body = await utf8.decoder.bind(req).join();
          final plain = await VaultCrypto.decryptWithPassword(body, roomKey);
          await db.mergeIncomingJson(plain);
          final replyPlain = await db.exportSnapshotJson();
          final replyEnc =
              await VaultCrypto.encryptWithPassword(replyPlain, roomKey);
          req.response
            ..statusCode = HttpStatus.ok
            ..headers.contentType = ContentType.json
            ..write(replyEnc);
        } else {
          req.response
            ..statusCode = HttpStatus.ok
            ..write('GoRich LAN Sync Ready');
        }
      } catch (e) {
        req.response
          ..statusCode = HttpStatus.unauthorized
          ..write('Sync failed: $e');
      } finally {
        await req.response.close();
      }
    });

    return (ip: ip, port: server.port);
  }

  Future<void> stopHost() async {
    await _server?.close(force: true);
    _server = null;
  }

  /// Connects to partner's device over local Wi-Fi and exchanges encrypted deltas
  Future<int> syncWithPeer(
      AppDb db, String ip, int port, String roomKey) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
    try {
      final myJson = await db.exportSnapshotJson();
      final encPayload = await VaultCrypto.encryptWithPassword(myJson, roomKey);
      final req = await client.postUrl(Uri.parse('http://$ip:$port/sync'));
      req.headers.contentType = ContentType.json;
      req.write(encPayload);
      final res = await req.close();
      final respBody = await utf8.decoder.bind(res).join();
      if (res.statusCode != HttpStatus.ok) {
        throw Exception('Gagal sinkronisasi (HTTP ${res.statusCode})');
      }
      final partnerPlain =
          await VaultCrypto.decryptWithPassword(respBody, roomKey);
      return await db.mergeIncomingJson(partnerPlain);
    } finally {
      client.close();
    }
  }
}

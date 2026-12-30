import 'dart:async';
import 'dart:convert';
import 'dart:io';
import '../crypto/vault_crypto.dart';
import '../db/app_db.dart';

class DiscoveredPeer {
  final String roomId;
  final String deviceId;
  final String ip;
  final int port;
  final String dataRev;
  final int seenAt;

  const DiscoveredPeer({
    required this.roomId,
    required this.deviceId,
    required this.ip,
    required this.port,
    required this.dataRev,
    required this.seenAt,
  });
}

class DiscoveredInvite {
  final String roomId;
  final String roomPin;
  final String name0;
  final String name1;
  final String ip;
  final int port;

  const DiscoveredInvite({
    required this.roomId,
    required this.roomPin,
    required this.name0,
    required this.name1,
    required this.ip,
    required this.port,
  });
}

/// Zero-server Peer-to-Peer Automatic Wi-Fi / Hotspot Sync & 1-Click Pairing.
/// Both phones act as equal peers on the same Wi-Fi:
/// - Automatically discover each other via UDP broadcast
/// - Automatically sync encrypted AES-256-GCM snapshots whenever data changes
/// - 1-click "Undang" + "Hubungkan" pairing with zero typing!
class LanSyncService {
  static const int syncUdpPort = 47892;
  static const int inviteUdpPort = 47893;

  HttpServer? _server;
  RawDatagramSocket? _udpSocket;
  Timer? _beaconTimer;
  Timer? _inviteTimer;

  bool _syncInProgress = false;
  int _lastAutoSyncAt = 0;
  DiscoveredPeer? lastSeenPeer;
  bool inviting = false;

  String? _myIp;
  int? _myPort;

  bool get isRunning => _server != null;
  String? get hostIp => _myIp;
  int? get hostPort => _myPort;

  bool get isPeerOnline =>
      lastSeenPeer != null &&
      DateTime.now().millisecondsSinceEpoch - lastSeenPeer!.seenAt < 12000;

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

  /// Starts the automatic background-in-foreground P2P server + UDP heartbeat.
  Future<void> startAutoPeer({
    required AppDb db,
    required Future<void> Function(int merged) onSynced,
    required void Function() onPeerChanged,
  }) async {
    await stopAll();

    try {
      final server = await HttpServer.bind(InternetAddress.anyIPv4, 0);
      _server = server;
      _myPort = server.port;
      _myIp = (await getLocalIp()) ?? '127.0.0.1';

      server.listen((HttpRequest req) async {
        try {
          if (req.method == 'POST' && req.uri.path == '/sync') {
            final prof = await db.getProfile();
            final body = await utf8.decoder.bind(req).join();
            final plain =
                await VaultCrypto.decryptWithPassword(body, prof.syncSecret);
            final merged = await db.mergeIncomingJson(plain);
            final replyPlain = await db.exportSnapshotJson();
            final replyEnc = await VaultCrypto.encryptWithPassword(
                replyPlain, prof.syncSecret);
            req.response
              ..statusCode = HttpStatus.ok
              ..headers.contentType = ContentType.json
              ..write(replyEnc);
            _lastAutoSyncAt = DateTime.now().millisecondsSinceEpoch;
            await onSynced(merged);
          } else {
            req.response
              ..statusCode = HttpStatus.ok
              ..write('GoRich Peer OK');
          }
        } catch (e) {
          req.response
            ..statusCode = HttpStatus.unauthorized
            ..write('Sync auth error: $e');
        } finally {
          await req.response.close();
        }
      });
    } catch (_) {
      return;
    }

    // Bind UDP listener/broadcaster for automatic peer discovery on same Wi-Fi/Hotspot
    try {
      final sock = await RawDatagramSocket.bind(
        InternetAddress.anyIPv4,
        syncUdpPort,
        reuseAddress: true,
      );
      sock.broadcastEnabled = true;
      _udpSocket = sock;

      sock.listen((event) async {
        if (event != RawSocketEvent.read) return;
        final dg = sock.receive();
        if (dg == null) return;
        try {
          final msg = jsonDecode(utf8.decode(dg.data)) as Map<String, dynamic>;
          if (msg['app'] != 'GoRichPeer') return;
          final prof = await db.getProfile();
          if ((msg['roomId'] as String?)?.toUpperCase() !=
              prof.roomId.toUpperCase()) {
            return;
          }
          final peerDev = msg['deviceId'] as String?;
          if (peerDev == null || peerDev == prof.deviceId) return;

          final peerIp = (msg['ip'] as String?) ?? dg.address.address;
          final peerPort = msg['port'] as int?;
          final peerRev = (msg['rev'] as String?) ?? '';
          if (peerPort == null || peerPort <= 0) return;

          final wasOnline = isPeerOnline;
          lastSeenPeer = DiscoveredPeer(
            roomId: prof.roomId,
            deviceId: peerDev,
            ip: peerIp,
            port: peerPort,
            dataRev: peerRev,
            seenAt: DateTime.now().millisecondsSinceEpoch,
          );
          if (!wasOnline) onPeerChanged();

          // Auto-sync whenever data differs or we have unsynced local rows!
          final myRev = await db.computeDataRev();
          final hasPending =
              (await db.getTransactions()).any((r) => r.isUnsynced);
          final now = DateTime.now().millisecondsSinceEpoch;
          final needsSync = (peerRev != myRev) || hasPending;

          if (needsSync && !_syncInProgress && now - _lastAutoSyncAt > 3000) {
            // Deterministic tie-breaker so both phones don't collide at the exact same ms
            final iLead = prof.deviceId.compareTo(peerDev) > 0;
            if (iLead || now - _lastAutoSyncAt > 6500) {
              _syncInProgress = true;
              try {
                final merged =
                    await syncWithPeer(db, peerIp, peerPort, prof.syncSecret);
                _lastAutoSyncAt = DateTime.now().millisecondsSinceEpoch;
                await onSynced(merged);
              } catch (_) {
                _lastAutoSyncAt = DateTime.now().millisecondsSinceEpoch;
              } finally {
                _syncInProgress = false;
              }
            }
          }
        } catch (_) {}
      });

      Future<void> broadcastHeartbeat() async {
        try {
          if (_server == null || _udpSocket == null) return;
          final ip = (await getLocalIp()) ?? _myIp ?? '127.0.0.1';
          _myIp = ip;
          final prof = await db.getProfile();
          final rev = await db.computeDataRev();
          final bytes = utf8.encode(jsonEncode({
            'app': 'GoRichPeer',
            'roomId': prof.roomId.toUpperCase(),
            'deviceId': prof.deviceId,
            'ip': ip,
            'port': _server!.port,
            'rev': rev,
          }));
          _sendBroadcast(_udpSocket!, ip, bytes, syncUdpPort);
        } catch (_) {}
      }

      await broadcastHeartbeat();
      _beaconTimer = Timer.periodic(
        const Duration(seconds: 3),
        (_) => broadcastHeartbeat(),
      );
    } catch (_) {
      // Even if UDP port is busy, HTTP server & manual IP fallback still work
    }
  }

  void _sendBroadcast(
      RawDatagramSocket sock, String ip, List<int> bytes, int port) {
    try {
      sock.send(bytes, InternetAddress('255.255.255.255'), port);
    } catch (_) {}
    final parts = ip.split('.');
    if (parts.length == 4) {
      try {
        sock.send(
          bytes,
          InternetAddress('${parts[0]}.${parts[1]}.${parts[2]}.255'),
          port,
        );
      } catch (_) {}
    }
  }

  /// Immediately syncs with the currently known Wi-Fi peer (e.g. right after saving a new transaction).
  Future<int?> pushToKnownPeer(AppDb db) async {
    final peer = lastSeenPeer;
    if (peer == null || !isPeerOnline || _syncInProgress) return null;
    _syncInProgress = true;
    try {
      final prof = await db.getProfile();
      final merged =
          await syncWithPeer(db, peer.ip, peer.port, prof.syncSecret);
      _lastAutoSyncAt = DateTime.now().millisecondsSinceEpoch;
      return merged;
    } catch (_) {
      return null;
    } finally {
      _syncInProgress = false;
    }
  }

  /// HP 1: Broadcasts a temporary 2-minute 1-click pairing invitation on the local Wi-Fi.
  Future<void> startInviteBroadcast(AppDb db, void Function() onEnded) async {
    stopInviteBroadcast();
    inviting = true;
    final prof = await db.getProfile();
    final ip = (await getLocalIp()) ?? _myIp ?? '127.0.0.1';
    final port = _myPort ?? 0;

    RawDatagramSocket? sock;
    try {
      sock = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
      sock.broadcastEnabled = true;
      final payload = utf8.encode(jsonEncode({
        'app': 'GoRichInvite',
        'roomId': prof.roomId,
        'roomPin': prof.roomPin,
        'name0': prof.name0,
        'name1': prof.name1,
        'ip': ip,
        'port': port,
      }));

      var ticks = 0;
      void pulse() {
        ticks++;
        if (ticks > 120 || !inviting) {
          stopInviteBroadcast();
          sock?.close();
          onEnded();
          return;
        }
        _sendBroadcast(sock!, ip, payload, inviteUdpPort);
      }

      pulse();
      _inviteTimer = Timer.periodic(const Duration(seconds: 1), (_) => pulse());
    } catch (_) {
      inviting = false;
      sock?.close();
    }
  }

  void stopInviteBroadcast() {
    inviting = false;
    _inviteTimer?.cancel();
    _inviteTimer = null;
  }

  /// HP 2: Listens for HP 1's 1-click invitation on the same Wi-Fi (no typing needed!).
  Future<DiscoveredInvite?> listenForInvite({
    Duration timeout = const Duration(seconds: 6),
  }) async {
    RawDatagramSocket? sock;
    try {
      sock = await RawDatagramSocket.bind(
        InternetAddress.anyIPv4,
        inviteUdpPort,
        reuseAddress: true,
      );
      final completer = Completer<DiscoveredInvite?>();
      final timer = Timer(timeout, () {
        if (!completer.isCompleted) completer.complete(null);
      });

      sock.listen((event) {
        if (event != RawSocketEvent.read) return;
        final dg = sock?.receive();
        if (dg == null) return;
        try {
          final msg = jsonDecode(utf8.decode(dg.data)) as Map<String, dynamic>;
          if (msg['app'] == 'GoRichInvite' && !completer.isCompleted) {
            timer.cancel();
            completer.complete(DiscoveredInvite(
              roomId: (msg['roomId'] as String?) ?? '',
              roomPin: (msg['roomPin'] as String?) ?? '',
              name0: (msg['name0'] as String?) ?? 'Ayah',
              name1: (msg['name1'] as String?) ?? 'Ibu',
              ip: (msg['ip'] as String?) ?? dg.address.address,
              port: (msg['port'] as int?) ?? 0,
            ));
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

  Future<int> syncWithPeer(
    AppDb db,
    String ip,
    int port,
    String syncSecret,
  ) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 6);
    try {
      final myJson = await db.exportSnapshotJson();
      final encPayload =
          await VaultCrypto.encryptWithPassword(myJson, syncSecret);
      final req = await client.postUrl(Uri.parse('http://$ip:$port/sync'));
      req.headers.contentType = ContentType.json;
      req.write(encPayload);
      final res = await req.close().timeout(const Duration(seconds: 10));
      final respBody = await utf8.decoder.bind(res).join();
      if (res.statusCode == HttpStatus.unauthorized) {
        throw Exception(
            'Ruang belum cocok. Hubungkan dulu kedua HP lewat tombol Hubungkan.');
      }
      if (res.statusCode != HttpStatus.ok) {
        throw Exception('Gagal sinkronisasi (HTTP ${res.statusCode})');
      }
      final partnerPlain =
          await VaultCrypto.decryptWithPassword(respBody, syncSecret);
      return await db.mergeIncomingJson(partnerPlain);
    } on SocketException catch (e) {
      throw Exception(
          'HP pasangan belum terjangkau ($ip:$port). Pastikan sama-sama di Wi-Fi/Hotspot. (${e.message})');
    } finally {
      client.close();
    }
  }

  Future<void> stopAll() async {
    stopInviteBroadcast();
    _beaconTimer?.cancel();
    _beaconTimer = null;
    _udpSocket?.close();
    _udpSocket = null;
    await _server?.close(force: true);
    _server = null;
    _myPort = null;
  }
}

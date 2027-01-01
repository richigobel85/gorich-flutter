// Android emulator probe. Only run in the isolated QA application.
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:gorich_app/core/crypto/vault_crypto.dart';
import 'package:gorich_app/core/db/app_db.dart';
import 'package:gorich_app/core/sync/lan_sync.dart';
import 'package:sqflite_sqlcipher/sqflite.dart';

void check(bool ok, String label) {
  if (!ok) throw StateError(label);
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MaterialApp(home: Scaffold(body: Text('GoRich QA'))));
  try {
    final dir = await getDatabasesPath();
    check(dir.contains('/com.gorich.qa.gorich_app/'), 'QA package required');
    final legacy = '$dir/gorich_v1.db';
    final old = await openDatabase(legacy, readOnly: true);
    final before = <String, List<Map<String, Object?>>>{};
    for (final name in AppDb.tables) {
      before[name] = await old.query(name, orderBy: 'id');
      check(before[name]!.isNotEmpty, name);
    }
    await old.close();
    const storage = FlutterSecureStorage();
    final wrapped = await VaultCrypto.encryptWithPassword(
        VaultCrypto.generateRoomKey(), 'simulation-only');
    await storage.write(key: 'qa.key', value: wrapped);
    final key = await VaultCrypto.decryptWithPassword(
        (await storage.read(key: 'qa.key'))!, 'simulation-only');
    final db = AppDb(key);
    final sql = await db.db;
    for (final name in AppDb.tables) {
      final data = await sql.query(name, orderBy: 'id');
      check(data.length == before[name]!.length, 'row count $name');
      for (var i = 0; i < data.length; i++) {
        for (final field in before[name]![i].entries) {
          check(data[i][field.key] == field.value, '$name field mismatch');
        }
      }
    }
    check(!await File(legacy).exists(), 'plaintext retained');
    final header = await File(sql.path).openRead(0, 16).first;
    check(!String.fromCharCodes(header).startsWith('SQLite format'), 'plaintext header');
    final profile = await db.getProfile();
    final server = profile.role == 0;
    debugPrint('QA_MIGRATED role=${profile.role}');
    final peer = LanSyncService();
    if (server) {
      await peer.startAutoPeer(db: db, onPeerChanged: () {}, onSynced: (n) async {
        if ((await db.getTransactions()).length == 2) debugPrint('QA_SERVER_OK');
      });
      check(peer.hostPort != null, 'server not ready');
      debugPrint('QA_PORT=${peer.hostPort}');
    } else {
      var rejected = false;
      try {
        await peer.syncWithPeer(db, '127.0.0.1', 37999, 'wrong-demo-room');
      } catch (e) {
        rejected = e.toString().contains('Ruang belum cocok');
      }
      check(rejected, 'expected rejection');
      debugPrint('QA_REJECT_OK');
      await peer.syncWithPeer(db, '127.0.0.1', 37999, profile.syncSecret);
      final rows = await db.getTransactions();
      check(rows.length == 2 && rows.any((t) => t.id == 'tx0'), 'missing server row');
      await peer.syncWithPeer(db, '127.0.0.1', 37999, profile.syncSecret);
      check((await db.getTransactions()).length == 2, 'duplicate rows');
      debugPrint('QA_CLIENT_OK');
    }
  } catch (e, stack) {
    debugPrint('QA_FAILURE $e $stack');
  }
}

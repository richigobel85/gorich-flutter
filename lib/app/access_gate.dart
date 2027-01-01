import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../core/crypto/vault_crypto.dart';
import '../core/db/app_db.dart';
import 'store.dart';

class AccessGate extends StatefulWidget {
  const AccessGate({super.key, required this.builder});
  final Widget Function(GoRichStore) builder;
  @override
  State<AccessGate> createState() => _AccessGateState();
}

class _AccessGateState extends State<AccessGate> with WidgetsBindingObserver {
  static const storage = FlutterSecureStorage();
  static const slot = 'gorich.database.key.v1';
  final pin = TextEditingController(), confirm = TextEditingController();
  GoRichStore? store;
  String? envelope;
  String error = '';
  bool busy = true, unlocked = false, loaded = false;
  int generation = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    readKey();
  }

  Future<void> readKey() async {
    try {
      envelope = await storage.read(key: slot);
      if (envelope == null && await AppDb.secureDatabaseExists()) {
        throw StateError('Missing key');
      }
      loaded = true;
      error = '';
    } catch (_) {
      error = 'Kunci perangkat tidak tersedia. Data tidak diubah.';
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> open() async {
    if (busy) return;
    setState(() {
      busy = true;
      error = '';
    });
    final request = generation;
    try {
      if (!loaded) {
        await readKey();
        return;
      }
      final password = pin.text;
      if (envelope == null) {
        if (password.trim().length < 8 || password != confirm.text) {
          error = 'Masukkan minimal 8 karakter dan ulangi dengan sama.';
          return;
        }
        final wrapped = await VaultCrypto.encryptWithPassword(
            VaultCrypto.generateRoomKey(), password);
        loaded = false;
        await storage.write(key: slot, value: wrapped);
        await readKey();
        if (!loaded || envelope != wrapped) throw StateError('Key unavailable');
        busy = true;
      }
      final key = await VaultCrypto.decryptWithPassword(envelope!, password);
      if (request != generation || !mounted) return;
      if (store == null) {
        final next = GoRichStore(AppDb(key));
        await next.reload();
        next.activePerson = next.profile.role;
        next.ready = true;
        store = next;
      }
      if (request != generation || !mounted) return;
      await store!.startAutoWifiSync();
      if (request != generation || !mounted) {
        await store!.pauseAutoWifiSync();
        return;
      }
      unlocked = true;
    } catch (_) {
      error = 'Sandi salah atau penyimpanan tidak dapat dibuka. Coba lagi.';
    } finally {
      if (mounted) {
        pin.clear();
        confirm.clear();
        setState(() => busy = false);
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      generation++;
      pin.clear();
      confirm.clear();
      setState(() => unlocked = false);
      store?.pauseAutoWifiSync();
    }
  }

  @override
  void dispose() {
    generation++;
    WidgetsBinding.instance.removeObserver(this);
    pin.dispose();
    confirm.dispose();
    store?.lanSync.stopAll();
    store?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (unlocked) return widget.builder(store!);
    final setup = loaded && envelope == null;
    return MaterialApp(
        key: const ValueKey('locked'),
        debugShowCheckedModeBanner: false,
        home: Scaffold(
            body: SafeArea(
                child: Center(
                    child: SingleChildScrollView(
                        padding: const EdgeInsets.all(28),
                        child:
                            Column(mainAxisSize: MainAxisSize.min, children: [
                          const Icon(Icons.lock_outline,
                              size: 44, color: Colors.teal),
                          Text(setup ? 'Buat sandi GoRich' : 'Buka GoRich',
                              style: const TextStyle(
                                  fontSize: 24, fontWeight: FontWeight.bold)),
                          if (setup)
                            const Text(
                                'Gunakan minimal 8 karakter. Simpan sandi ini dengan aman. Sandi yang hilang tidak dapat dipulihkan.'),
                          if (loaded)
                            TextField(
                                controller: pin,
                                obscureText: true,
                                enabled: !busy,
                                decoration: const InputDecoration(
                                    labelText: 'PIN atau sandi aplikasi')),
                          if (setup)
                            TextField(
                                controller: confirm,
                                obscureText: true,
                                enabled: !busy,
                                decoration: const InputDecoration(
                                    labelText: 'Ulangi sandi')),
                          if (error.isNotEmpty)
                            Text(error,
                                style: const TextStyle(color: Colors.red)),
                          const SizedBox(height: 16),
                          if (busy)
                            const CircularProgressIndicator()
                          else
                            FilledButton(
                                onPressed: open,
                                child: Text(!loaded
                                    ? 'Coba lagi'
                                    : setup
                                        ? 'Simpan dan buka'
                                        : 'Buka')),
                        ]))))));
  }
}

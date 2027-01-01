import 'package:flutter_test/flutter_test.dart';
import 'package:gorich_app/core/crypto/vault_crypto.dart';
import 'package:gorich_app/core/models.dart';

void main() {
  test('database key survives wrapping and rejects a different PIN', () async {
    final key = VaultCrypto.generateRoomKey();
    final packet = await VaultCrypto.encryptWithPassword(key, 'demo-124576');
    expect(packet, isNot(contains(key)));
    expect(await VaultCrypto.decryptWithPassword(packet, 'demo-124576'), key);
    await expectLater(VaultCrypto.decryptWithPassword(packet, 'different'),
        throwsA(isA<Exception>()));
  });

  test('32-character room code preserves the cross-platform secret', () async {
    const pin = 'ACDEF01234567890ACDEF01234567890';
    final profile = FamilyProfile(
      roomId: 'gr-482910', roomPin: pin, deviceId: 'one', role: 0,
      name0: 'A', name1: 'B', payday0: 25, payday1: 25, salary0: 0,
      salary1: 0, darkMode: false, autoSync: false, lastSyncAt: 0, updatedAt: 0,
    );
    expect(profile.joinCode, 'GR-482910-$pin');
    expect(profile.syncSecret, 'GR-482910:$pin');
    final packet = await VaultCrypto.encryptWithPassword('data', profile.syncSecret);
    await expectLater(VaultCrypto.decryptWithPassword(packet, 'GR-482910:1234'),
        throwsA(isA<Exception>()));
  });
}

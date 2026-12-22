// Rappels après un redémarrage du téléphone ou une mise à jour de l'appli : le récepteur du plugin de notifications et
// la permission RECEIVE_BOOT_COMPLETED sont déclarés dans le manifeste Android (README de flutter_local_notifications).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();

  test('permission RECEIVE_BOOT_COMPLETED déclarée', () {
    expect(manifest, contains('<uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED"/>'));
  });

  test('récepteur de redémarrage et de mise à jour déclaré, non exporté', () {
    // Le récepteur du jeu (garde des rappels périmés), qui passe ensuite la main à celui du plugin.
    final m = RegExp(r'<receiver[^>]*\.RappelsBootReceiver[^>]*>.*?</receiver>', dotAll: true).firstMatch(manifest);
    expect(m, isNotNull);
    final block = m!.group(0)!;
    expect(block, contains('android:exported="false"'));
    expect(block, contains('android.intent.action.BOOT_COMPLETED'));
    expect(block, contains('android.intent.action.MY_PACKAGE_REPLACED'));
  });

  test('le récepteur d\'alarme (affichage du rappel) reste déclaré', () {
    expect(manifest, contains('com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver'));
  });

  test("la garde passe la main au récepteur du plugin, après avoir retiré les rappels passés depuis plus d'une heure", () {
    final kt = File('android/app/src/main/kotlin/com/lnaapp/plottwisted/RappelsBootReceiver.kt').readAsStringSync();
    expect(kt, contains('class RappelsBootReceiver : BroadcastReceiver()'));
    expect(kt, contains('ScheduledNotificationBootReceiver().onReceive(context, intent)'));
    expect(kt, contains('"scheduled_notifications"'));
    expect(kt, contains('UNE_HEURE_MS = 60L * 60L * 1000L'));
    expect(manifest, isNot(contains('android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver"')),
        reason: 'un seul récepteur de redémarrage : sinon le plugin reposerait les rappels périmés avant la garde');
  });
}

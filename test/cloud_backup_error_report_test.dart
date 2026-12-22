// Copie de secours en ligne : un échec n'est plus muet (décision de PT prime du 22/12). Il part dans Crashlytics comme
// erreur non fatale, sans aucune donnée de la partie ni identifiant de compte.
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cine_devinette/services/cloud_sync_service.dart';

class _FailingCloud extends CloudSyncService {
  final List<(String, Object)> reported = [];
  Object failure = FirebaseException(
      plugin: 'cloud_firestore',
      code: 'invalid-argument',
      message: 'Nested arrays are not supported (document backups/aB3dE5gH7jK9mN1pQ3sT5vX7z)');

  @override
  Future<bool> sendBackupDocument(Map<String, dynamic> document) async => throw failure;

  @override
  Future<Map<String, dynamic>?> fetchBackupDocument() async => throw failure;

  @override
  void reportFailure(String stage, Object error, StackTrace stack) {
    reported.add((stage, error));
    // Le vrai signalement aussi : sans Firebase en test, il ne doit jamais lever.
    super.reportFailure(stage, error, stack);
  }
}

void main() {
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  test('envoi refusé : faux, et l\'échec est signalé (plus de catch muet)', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final cloud = _FailingCloud();
    final lines = <String>[];
    final previous = debugPrint;
    debugPrint = (String? m, {int? wrapWidth}) => lines.add(m ?? '');
    addTearDown(() => debugPrint = previous);

    expect(await cloud.backup({'save': {'revealCount': 3}}), isFalse);
    expect(cloud.reported.map((r) => r.$1), ['backup']);
    // Ni identifiant de compte ni donnée de la partie dans ce qui est écrit.
    expect(lines.single, contains('invalid-argument'));
    expect(lines.single, contains('Nested arrays are not supported'));
    expect(lines.single, isNot(contains('aB3dE5gH7jK9mN1pQ3sT5vX7z')));
    expect(lines.single, isNot(contains('revealCount')));
    debugDefaultTargetPlatformOverride = null;
  });

  test('lecture en échec : null, et l\'échec est signalé', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final cloud = _FailingCloud()..failure = StateError('réseau');
    expect(await cloud.restore(), isNull);
    expect(cloud.reported.map((r) => r.$1), ['restore']);
    debugDefaultTargetPlatformOverride = null;
  });

  test('pendant une restauration, rien n\'est envoyé ni signalé', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final cloud = _FailingCloud()..beginRestore();
    expect(await cloud.backup({'save': <String, dynamic>{}}), isFalse);
    expect(cloud.reported, isEmpty);
    cloud.endRestore();
    debugDefaultTargetPlatformOverride = null;
  });
}

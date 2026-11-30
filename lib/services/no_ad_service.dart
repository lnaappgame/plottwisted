import 'ad_service.dart';

/// Service de pubs de la version interne (voir kInternalBuild) : aucune
/// requête AdMob, aucun consentement. Une pub récompensée est « regardée »
/// instantanément et accorde sa récompense (pour tester les jokers) ; une
/// pub forcée ne fait rien. Le crochet de la pub forcée reste appelé aux
/// mêmes moments que dans la v1, il est simplement sans effet ici.
class NoAdService extends AdService {
  NoAdService({super.analytics});

  /// Nombre de pubs récompensées « regardées » (pour les tests).
  int rewardedShown = 0;

  /// Nombre de fois où une pub forcée aurait été montrée (pour les tests).
  int forcedRequested = 0;

  @override
  Future<bool> requestConsentAndPrepareAds() async => false;

  @override
  Future<bool> get privacyOptionsRequired async => false;

  @override
  Future<void> showPrivacyOptionsForm() async {}

  @override
  void enableAds() {}

  @override
  void preload() {}

  @override
  void prepareForcedAd() {}

  @override
  Future<void> showForcedAd() async {
    forcedRequested++;
  }

  @override
  Future<bool> showRewardedAdForJoker() async {
    rewardedShown++;
    return true;
  }
}

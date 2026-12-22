import '../models/shop_item.dart';
import 'ad_service.dart';
import 'analytics_service.dart';
import 'game_state.dart';
import 'welcome_offer.dart';

/// Livre un achat payé : jokers, retrait des pubs (définitif ou pour une
/// durée), et, pour un article à achat unique (l'offre de bienvenue), la
/// note « acheté » qui retire l'offre. Appelé par PurchaseService pour un
/// achat neuf, ou payé mais jamais livré (voir PurchaseService.onPurchaseComplete).
/// Sorti de main.dart en 2.2.0 pour être testé tel quel.
void deliverPurchase(
  ShopItem item, {
  required GameState gameState,
  required AdService adService,
  required AnalyticsService analytics,
  required WelcomeOffer welcomeOffer,
  DateTime? now,
}) {
  if (item.jokers.total > 0) {
    gameState.grantJokers(
      reveal: item.jokers.reveal,
      eliminate: item.jokers.eliminate,
      actor: item.jokers.actor,
      character: item.jokers.character,
      hint: item.jokers.hint,
      redJoker: item.jokers.redJoker,
      skip: item.jokers.skip,
    );
  }
  if (item.removesAdsForever) {
    adService.isAdFree = true;
  } else if (item.removeAdsForHours > 0) {
    final until = (now ?? DateTime.now()).add(Duration(hours: item.removeAdsForHours));
    if (adService.adFreeUntil == null || until.isAfter(adService.adFreeUntil!)) {
      adService.adFreeUntil = until;
    }
  }
  gameState.flushSave();
  analytics.logPurchase(productId: item.productId);
  if (item.oneTime) {
    welcomeOffer.markOwned();
    analytics.logOfferPurchased(offer: item.productId);
  }
}

/// Rend les avantages d'un achat non consommable retrouvé par une
/// restauration (réinstallation, autre appareil, « Restaurer mes achats ») :
/// le retrait définitif des pubs revient ; les jokers et les jours sans pub
/// ne sont jamais redonnés (déjà livrés à l'achat). Un article à achat unique
/// est seulement noté acheté, pour que son offre ne revienne pas. Sur Google
/// Play seulement : sur l'App Store l'offre est un consommable, que ni
/// « Restaurer » ni le lancement ne rendent (voir [ShopItem.oneTime]) ; son
/// état « acheté » vient de la partie et de la copie en ligne.
void restorePurchase(
  ShopItem item, {
  required GameState gameState,
  required AdService adService,
  required WelcomeOffer welcomeOffer,
}) {
  if (item.removesAdsForever && !adService.isAdFree) {
    adService.isAdFree = true;
    gameState.flushSave();
  }
  // Retrouvé, pas acheté à l'instant : pas de remerciement.
  if (item.oneTime) welcomeOffer.markOwned(thanks: false);
}

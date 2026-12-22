import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/joker.dart';
import '../../models/shop_item.dart';
import '../../services/analytics_service.dart';
import '../../services/game_state.dart';
import '../../services/purchase_service.dart';
import '../../services/welcome_offer.dart';
import '../../theme/app_theme.dart';
import '../../widgets/joker_style.dart';
import '../data/continent_data.dart';
import '../logic/map_progress.dart';
import 'common.dart';

// L'offre de bienvenue (2.2.0) : sa fenêtre et son bandeau de la Boutique.
// Maquette et textes français et anglais validés par Damien le 20/12/2026
// (« dans l'ensemble, c'est pas mal. Vas-y »). Le prix affiché vient toujours
// du store, jamais d'une valeur écrite ici.

/// La mesure, si le jeu est monté autour (absente dans certains tests).
AnalyticsService? _analytics(BuildContext context) => context.read<GameState?>()?.analytics;

int get _mixed => kWelcomePack.jokers.total - kWelcomePack.jokers.redJoker; // 30
int get _each => kWelcomePack.jokers.reveal; // 6
int get _red => kWelcomePack.jokers.redJoker; // 3
int get _days => kWelcomePack.removeAdsForHours ~/ 24; // 7

/// « RÉVÉLER » (libellé des boutons du jeu) -> « Révéler ».
String _capitalized(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1).toLowerCase();

/// Le joueur a déjà retiré les pubs pour toujours (achat « Retirer les pubs » ou pack « sans pub ») : l'offre ne lui
/// promet pas « 7 jours sans pub », qu'il a déjà (décision de PT prime du 22/12).
bool _adFreeForever(BuildContext context) {
  try {
    return context.read<GameState?>()?.adService.isAdFree ?? false;
  } catch (_) {
    return false;
  }
}

String _contents(BuildContext context) => _adFreeForever(context)
    ? tr(context, '$_mixed jokers · $_red jokers rouges', '$_mixed jokers · $_red red jokers')
    : tr(context, '$_mixed jokers · $_red jokers rouges · $_days jours sans pub plein écran',
        '$_mixed jokers · $_red red jokers · $_days days without full-screen ads');

/// La phrase d'accroche de la fenêtre. « Tes premières zones sont conquises »
/// est la phrase du réglage embarqué (validée par Damien le 20/12/2026, comme
/// « Ta première région est conquise » de la maquette) ; les deux « Encore
/// une… » en reprennent la tournure pour un joueur déjà plus loin.
String welcomeLedeText(BuildContext context, WelcomeLede lede) {
  final (fr, en) = switch (lede) {
    WelcomeLede.firstRegion => ('Ta première région est conquise.', 'You\'ve conquered your first region.'),
    WelcomeLede.anotherRegion => ('Encore une région conquise.', 'Another region conquered.'),
    WelcomeLede.firstZones => ('Tes premières zones sont conquises.', 'You\'ve conquered your first zones.'),
    WelcomeLede.anotherZone => ('Encore une zone conquise.', 'Another zone conquered.'),
  };
  // Espace insécable avant le deux-points : il ne passe jamais seul à la ligne.
  return tr(context, '$fr De quoi partir à l\'assaut des suivantes\u00A0:', '$en Here\'s a boost for the next ones:');
}

/// La fenêtre de l'offre va-t-elle s'ouvrir à ce retour sur la carte ? Ne
/// change rien : sert aussi à ne pas montrer de pub plein écran juste avant
/// (voir ContinentAdPolicy).
bool welcomeOfferAboutToOpen(BuildContext context, {required bool regionCelebrated}) {
  final offer = context.read<WelcomeOffer?>();
  final purchase = context.read<PurchaseService?>();
  if (offer == null || purchase == null) return false;
  final zones = context.read<ContinentGame?>()?.rules.conquered.length ?? 0;
  return offer.isMoment(regionCelebrated: regionCelebrated, zonesConquered: zones) &&
      offer.canShowWindow(productReady: purchase.isReady(kWelcomePack));
}

/// Ouvre la fenêtre de l'offre si elle peut l'être (voir
/// [WelcomeOffer.canShowWindow]) : allumée à distance, article chargé depuis
/// le store, jamais montrée, pas achetée, et si le moment est venu (voir
/// [WelcomeOffer.isMoment]). Appelée sur la carte seulement, jamais pendant
/// une énigme : après la fête d'une région terminée ([regionCelebrated]), ou
/// au retour d'une zone tout juste conquise.
Future<void> maybeShowWelcomeOffer(BuildContext context, {required bool regionCelebrated}) async {
  if (!welcomeOfferAboutToOpen(context, regionCelebrated: regionCelebrated)) return;
  // Jamais par-dessus une autre fenêtre (Jokers, Boutique ouverts pendant
  // l'animation de conquête) : reportée à la conquête suivante, SANS être
  // marquée vue (les 48 heures ne partent pas).
  if (ModalRoute.of(context)?.isCurrent == false) return;
  final offer = context.read<WelcomeOffer>();
  final zones = context.read<ContinentGame?>()?.rules.conquered.length ?? 0;
  final regions = context.read<MapProgress?>()?.rewardedRegions.length ?? 0;
  final lede = offer.ledeFor(regionCelebrated: regionCelebrated, regionsDone: regions, zonesConquered: zones);
  offer.markShown(DateTime.now());
  _analytics(context)?.logOfferShown(offer: kWelcomePack.productId, place: 'window');
  await showDialog<void>(
    context: context,
    builder: (_) => WelcomeOfferDialog(lede: lede),
  );
}

/// Le merci de l'achat de l'offre (texte validé par Damien le 20/12/2026) :
/// titre et phrase. Le même partout : fenêtre, Boutique, carte.
(String, String) welcomeThanksText(BuildContext context) => (
      kWelcomePack.labelFor(isEn(context) ? 'en' : 'fr'),
      _adFreeForever(context)
          ? tr(context, '$_mixed jokers et $_red jokers rouges : c\'est à toi. Merci !',
              '$_mixed jokers and $_red red jokers: all yours. Thank you!')
          : tr(
              context,
              '$_mixed jokers, $_red jokers rouges et $_days jours sans pub plein écran : c\'est à toi. Merci !',
              '$_mixed jokers, $_red red jokers and $_days days without full-screen ads: all yours. Thank you!'),
    );

/// Dit le merci sur [context] (un contexte sous un ScaffoldMessenger). Si le
/// jeu n'est pas au premier plan (la feuille de paiement du store couvre
/// encore l'écran), attend le retour : sinon le bandeau de 3,2 s s'éteindrait
/// avant que le joueur le voie.
void showWelcomeThanks(BuildContext context, (String, String) thanks) {
  final state = WidgetsBinding.instance.lifecycleState;
  if (state == null || state == AppLifecycleState.resumed) {
    showMapToast(context, thanks.$1, thanks.$2);
    return;
  }
  WidgetsBinding.instance.addObserver(_ThanksOnResume(context, thanks));
}

class _ThanksOnResume with WidgetsBindingObserver {
  final BuildContext context;
  final (String, String) thanks;
  _ThanksOnResume(this.context, this.thanks);

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    WidgetsBinding.instance.removeObserver(this);
    if (context.mounted) showMapToast(context, thanks.$1, thanks.$2);
  }
}

/// Sous l'accueil : dit le merci d'un achat de l'offre livré hors de la
/// fenêtre et de la Boutique (paiement lent abouti plus tard, achat livré au
/// lancement suivant).
class WelcomeThanksHost extends StatefulWidget {
  final Widget child;
  const WelcomeThanksHost({super.key, required this.child});

  @override
  State<WelcomeThanksHost> createState() => _WelcomeThanksHostState();
}

class _WelcomeThanksHostState extends State<WelcomeThanksHost> {
  late final WelcomeOffer? _offer = context.read<WelcomeOffer?>();

  @override
  void initState() {
    super.initState();
    _offer?.addListener(_check);
    // Livré avant que l'écran existe (lancement).
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  @override
  void dispose() {
    _offer?.removeListener(_check);
    super.dispose();
  }

  void _check() {
    final offer = _offer;
    if (offer == null || !mounted || !offer.owned || offer.thanksWatchers > 0 || !offer.takeThanks()) return;
    showWelcomeThanks(context, welcomeThanksText(context));
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// La fenêtre de l'offre. « Plus tard » (ou le retour du téléphone) la ferme
/// pour de bon ; l'offre reste 48 heures dans la Boutique.
class WelcomeOfferDialog extends StatefulWidget {
  final WelcomeLede lede;
  const WelcomeOfferDialog({super.key, this.lede = WelcomeLede.firstRegion});

  @override
  State<WelcomeOfferDialog> createState() => _WelcomeOfferDialogState();
}

class _WelcomeOfferDialogState extends State<WelcomeOfferDialog> {
  late final WelcomeOffer _offer = context.read<WelcomeOffer>();
  bool _closed = false;

  @override
  void initState() {
    super.initState();
    _offer.thanksWatchers++;
    _offer.addListener(_onOffer);
  }

  @override
  void dispose() {
    _offer.removeListener(_onOffer);
    _offer.thanksWatchers--;
    super.dispose();
  }

  /// Achat abouti pendant que la fenêtre est ouverte : elle se ferme et dit
  /// merci (voir [showWelcomeThanks] : pas sous la feuille de paiement). Offre
  /// éteinte à distance pendant qu'elle est ouverte : elle se ferme sans achat.
  /// Un achat en cours n'en dépend pas : il est livré de toute façon, et
  /// remercié par la carte (WelcomeThanksHost).
  void _onOffer() {
    if (_closed || !mounted) return;
    if (!_offer.owned) {
      if (!_offer.enabled) {
        _closed = true;
        Navigator.of(context).pop();
      }
      return;
    }
    _closed = true;
    final thanks = _offer.takeThanks() ? welcomeThanksText(context) : null;
    final messengerContext = Navigator.of(context, rootNavigator: true).context;
    Navigator.of(context).pop();
    if (thanks != null) showWelcomeThanks(messengerContext, thanks);
  }

  void _later() {
    if (_closed) return;
    _closed = true;
    _analytics(context)?.logOfferDismissed(offer: kWelcomePack.productId, place: 'window');
    Navigator.of(context).pop();
  }

  Future<void> _buy() async {
    try {
      await context.read<PurchaseService>().buy(kWelcomePack);
    } catch (_) {
      // Le store a refusé d'ouvrir l'achat : la fenêtre reste, rien n'est perdu.
    }
  }

  @override
  Widget build(BuildContext context) {
    final purchase = context.read<PurchaseService>();
    final t = AppLocalizations.of(context);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _later();
      },
      child: Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        insetPadding: const EdgeInsets.symmetric(horizontal: 26, vertical: 24),
        child: ListenableBuilder(
          listenable: purchase.changes,
          builder: (context, _) {
            final price = purchase.priceFor(kWelcomePack);
            final jokersAlone = purchase.priceTimes(kShopItems.firstWhere((i) => i.productId == 'jokers_pack_10'), 3,
                sameCurrencyAs: kWelcomePack);
            return Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  margin: const EdgeInsets.only(top: 13),
                  padding: const EdgeInsets.fromLTRB(18, 26, 18, 14),
                  decoration: BoxDecoration(
                    color: const Color(0xFF241C16),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.goldBright.withValues(alpha: 0.75)),
                  ),
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(tr(context, 'LE PACK DE BIENVENUE', 'THE WELCOME PACK'),
                            key: const ValueKey('offerTitle'),
                            textAlign: TextAlign.center,
                            style: AppTextStyles.display(size: 30, color: AppColors.goldBright)),
                        const SizedBox(height: 6),
                        Text(welcomeLedeText(context, widget.lede),
                            key: const ValueKey('offerLede'),
                            textAlign: TextAlign.center,
                            style:
                                AppTextStyles.body(size: 12.5, color: const Color(0xFFCFC3AE)).copyWith(height: 1.4)),
                        const SizedBox(height: 12),
                        _OfferLine(
                          icon: '🎁',
                          title: tr(context, '$_mixed jokers', '$_mixed jokers'),
                          sub: tr(context, '$_each de chaque : ', '$_each of each: ') +
                              [
                                for (final k in const [
                                  JokerKind.reveal,
                                  JokerKind.eliminate,
                                  JokerKind.actor,
                                  JokerKind.character,
                                  JokerKind.hint
                                ])
                                  // Espace insécable : l'icône ne quitte jamais son nom en fin de ligne.
                                  '${k.icon}\u00A0${_capitalized(jokerName(k, t))}'
                              ].join('\u00A0· '),
                        ),
                        _OfferLine(
                          icon: '🔴',
                          title: tr(context, '$_red jokers rouges', '$_red red jokers'),
                          sub: tr(context, 'Chacun débloque un nom orange', 'Each one unlocks an orange name'),
                        ),
                        if (!_adFreeForever(context))
                          _OfferLine(
                            icon: '🚫',
                            title: tr(
                                context, '$_days jours sans pub plein écran', '$_days days without full-screen ads'),
                            sub: tr(context, 'Les vidéos à bonus restent là si tu en veux',
                                'Bonus videos stay available if you want them'),
                          ),
                        const SizedBox(height: 4),
                        SizedBox(
                          height: 52,
                          child: ElevatedButton(
                            key: const ValueKey('offerBuy'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.gold,
                              foregroundColor: const Color(0xFF1A1410),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            onPressed: _buy,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(tr(context, 'J\'EN PROFITE', 'GET IT'),
                                      style: AppTextStyles.display(size: 22, color: const Color(0xFF1A1410))),
                                  const SizedBox(width: 10),
                                  Text(price,
                                      key: const ValueKey('offerPrice'),
                                      style: AppTextStyles.body(
                                          size: 18, weight: FontWeight.w800, color: const Color(0xFF1A1410))),
                                ],
                              ),
                            ),
                          ),
                        ),
                        if (jokersAlone != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                                tr(context, 'Les $_mixed jokers seuls : $jokersAlone par packs de 10',
                                    'The $_mixed jokers alone: $jokersAlone in packs of 10'),
                                key: const ValueKey('offerReference'),
                                textAlign: TextAlign.center,
                                style: AppTextStyles.body(size: 11, weight: FontWeight.w700, color: AppColors.gold)),
                          ),
                        const SizedBox(height: 10),
                        SizedBox(
                          height: 46,
                          child: OutlinedButton(
                            key: const ValueKey('offerLater'),
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(color: AppColors.gold, width: 1.5),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            onPressed: _later,
                            child: Text(tr(context, 'Plus tard', 'Later'),
                                style:
                                    AppTextStyles.body(size: 15, weight: FontWeight.w800, color: AppColors.goldBright)),
                          ),
                        ),
                        const SizedBox(height: 9),
                        Text(
                            tr(context, 'Elle reste 48 h dans la Boutique, puis elle disparaît.',
                                'It stays in the Shop for 48 hours, then it\'s gone.'),
                            textAlign: TextAlign.center,
                            style: AppTextStyles.body(size: 11, color: const Color(0xFF9C8D78)).copyWith(height: 1.35)),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.crimsonBright,
                        borderRadius: BorderRadius.circular(6),
                        boxShadow: const [BoxShadow(color: Color(0x80000000), blurRadius: 8, offset: Offset(0, 3))],
                      ),
                      // Une seule ligne, quelle que soit la largeur ou la taille du texte.
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(tr(context, 'OFFRE DE BIENVENUE · UNE SEULE FOIS', 'WELCOME OFFER · ONE TIME ONLY'),
                            key: const ValueKey('offerRibbon'),
                            maxLines: 1,
                            softWrap: false,
                            style: AppTextStyles.body(size: 11, weight: FontWeight.w800, color: const Color(0xFFFBEFD6))
                                .copyWith(letterSpacing: 1.2)),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _OfferLine extends StatelessWidget {
  final String icon;
  final String title;
  final String sub;
  const _OfferLine({required this.icon, required this.title, required this.sub});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: const Color(0x47000000),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.28)),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: const Color(0x24F0CF7A), borderRadius: BorderRadius.circular(9)),
            child: Text(icon, style: const TextStyle(fontSize: 18)),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: AppTextStyles.body(size: 14.5, weight: FontWeight.w800, color: AppColors.goldBright)),
                const SizedBox(height: 1),
                Text(sub, style: AppTextStyles.body(size: 11.5, color: const Color(0xFFB9AC96)).copyWith(height: 1.3)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Le bandeau de l'offre en tête de la Boutique, pendant ses 48 heures. Rien
/// (hauteur nulle) hors de cette fenêtre de temps. Son compte à rebours se
/// rafraîchit tout seul.
class WelcomeOfferBanner extends StatefulWidget {
  /// Horloge (remplacée dans les tests).
  final DateTime Function() now;
  const WelcomeOfferBanner({super.key, this.now = DateTime.now});

  @override
  State<WelcomeOfferBanner> createState() => _WelcomeOfferBannerState();
}

class _WelcomeOfferBannerState extends State<WelcomeOfferBanner> {
  Timer? _tick;
  bool _logged = false;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 20), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final offer = context.watch<WelcomeOffer?>();
    final purchase = context.read<PurchaseService?>();
    if (offer == null || purchase == null) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: purchase.changes,
      builder: (context, _) {
        final left = offer.remaining(widget.now(), productReady: purchase.isReady(kWelcomePack));
        if (left == null) return const SizedBox.shrink();
        if (!_logged) {
          _logged = true;
          _analytics(context)?.logOfferShown(offer: kWelcomePack.productId, place: 'shop');
        }
        final count = WelcomeOffer.countdown(left, english: isEn(context));
        return Container(
          key: const ValueKey('offerBanner'),
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF55202A), Color(0xFF34191C)],
            ),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.goldBright, width: 1.5),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Rétrécit plutôt que de perdre des lettres (320 dp, grand texte).
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(kWelcomePack.labelFor(isEn(context) ? 'en' : 'fr').toUpperCase(),
                    key: const ValueKey('offerBannerTitle'),
                    maxLines: 1,
                    softWrap: false,
                    style: AppTextStyles.display(size: 22, color: AppColors.goldBright)),
              ),
              const SizedBox(height: 5),
              Text(_contents(context),
                  style: AppTextStyles.body(size: 12.5, color: const Color(0xFFECE3D2)).copyWith(height: 1.4)),
              const SizedBox(height: 10),
              // Le compte à rebours et le bouton côte à côte quand ils tiennent ;
              // sinon le bouton passe sur sa ligne (jamais de texte coupé).
              LayoutBuilder(
                builder: (context, box) => Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: box.maxWidth),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xBF120D09),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.goldBright.withValues(alpha: 0.6)),
                        ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(tr(context, '⏳ encore $count', '⏳ $count left'),
                              key: const ValueKey('offerCountdown'),
                              maxLines: 1,
                              softWrap: false,
                              style: AppTextStyles.body(size: 11.5, weight: FontWeight.w800, color: AppColors.goldBright)
                                  .copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
                        ),
                      ),
                    ),
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: box.maxWidth),
                      child: ElevatedButton(
                    key: const ValueKey('offerBannerBuy'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.gold,
                      foregroundColor: const Color(0xFF1A1410),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: () async {
                      try {
                        await purchase.buy(kWelcomePack);
                      } catch (_) {
                        // Le store a refusé d'ouvrir l'achat : rien n'est perdu.
                      }
                    },
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(purchase.priceFor(kWelcomePack),
                          maxLines: 1,
                          softWrap: false,
                          style: AppTextStyles.body(size: 15, weight: FontWeight.w800, color: const Color(0xFF1A1410))),
                    ),
                  ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

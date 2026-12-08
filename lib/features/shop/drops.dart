import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';

import '../../core/app_config.dart';
import '../../core/providers.dart';
import '../../core/widgets/feedback.dart';
import '../auth/auth_repository.dart';

// Drops come from finishing goals. When there aren't enough, there are two
// more ways: a short video now and then, or a pack from the app store. Both
// are written as grants, one document each, that the balance adds up.

/// Drops for watching a short video to the end.
const adDrops = 25;

/// Videos a day, counted by UTC day as the security rules count them.
const adsPerDay = 3;

/// Drop packs sold in the app stores: product id to drops. The ids must
/// match the products set up in App Store Connect and the Play Console.
const dropPacks = {'drops_small': 1000, 'drops_medium': 3000, 'drops_large': 8000};

/// What each pack is called in the app.
const dropPackNames = {'drops_small': 'A handful', 'drops_medium': 'A bucket', 'drops_large': 'A treasure chest'};

/// Drops given for a video or a pack. Stored at `users/{uid}/drops/{id}`,
/// written once and never changed.
class DropGrant {
  const DropGrant({required this.id, required this.amount, required this.source});

  final String id;
  final int amount;

  /// `ad` or `pack`.
  final String source;

  factory DropGrant.fromMap(String id, Map<String, dynamic> data) => DropGrant(
    id: id,
    amount: (data['amount'] as num?)?.toInt() ?? 0,
    source: data['source'] as String? ?? '',
  );
}

/// The day a video counts towards: days since 1970, in UTC, the same count
/// the security rules use.
int utcDayNumber(DateTime now) => now.toUtc().millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;

/// Videos already watched on [day].
int adsWatched(Iterable<DropGrant> grants, int day) => grants.where((g) => g.id.startsWith('ad-$day-')).length;

class DropsRepository {
  DropsRepository(this._db);

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> _grants(String uid) => _db.collection('users').doc(uid).collection('drops');

  Stream<List<DropGrant>> watch(String uid) =>
      _grants(uid).snapshots().map((q) => [for (final d in q.docs) DropGrant.fromMap(d.id, d.data())]);

  /// Records the [n]th video of [day]. The rules accept only `ad-<today>-1`
  /// to `-3`, each once, so the daily limit holds on the server too.
  Future<void> grantVideo(String uid, int day, int n) => _grants(
    uid,
  ).doc('ad-$day-$n').set({'amount': adDrops, 'source': 'ad', 'at': FieldValue.serverTimestamp()});

  /// Records a pack bought in the store, once per purchase: a purchase the
  /// store delivers again is already there and is left alone. True if this
  /// call added the drops.
  Future<bool> grantPack(String uid, {required String purchaseId, required String product}) async {
    final amount = dropPacks[product];
    if (amount == null) return false;
    final doc = _grants(uid).doc('pack-${purchaseId.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_')}');
    try {
      if ((await doc.get()).exists) return false;
    } on FirebaseException {
      // Offline, and not seen before on this device. Written anyway, to go
      // up when there's a connection; if it's there already, the rules
      // refuse a second write and the purchase is tried again next time.
    }
    await doc.set({'amount': amount, 'source': 'pack', 'product': product, 'at': FieldValue.serverTimestamp()});
    return true;
  }
}

final dropsRepositoryProvider = Provider<DropsRepository>((ref) => DropsRepository(ref.watch(firestoreProvider)));

/// Every grant, for the balance and the daily video count.
final dropGrantsProvider = StreamProvider<List<DropGrant>>((ref) {
  return ref.watch(dropsRepositoryProvider).watch(requireUid(ref));
});

enum VideoResult {
  /// Watched to the end: the drops are earned.
  watched,

  /// Closed early.
  skipped,

  /// No video to show right now, or no consent to show one.
  unavailable,
}

/// Shows one rewarded video.
abstract class RewardedVideos {
  Future<VideoResult> show();
}

/// Google's rewarded videos. Ads are never personalised and are rated for
/// general audiences, and the consent form shows first where the law asks
/// for one. Nothing loads until someone asks for a video.
class AdMobVideos implements RewardedVideos {
  bool _ready = false;

  Future<bool> _start() async {
    if (_ready) return ConsentInformation.instance.canRequestAds();
    final consent = Completer<void>();
    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      () => ConsentForm.loadAndShowConsentFormIfRequired((_) => consent.complete()),
      (_) => consent.complete(),
    );
    await consent.future;
    if (!await ConsentInformation.instance.canRequestAds()) return false;
    await MobileAds.instance.initialize();
    await MobileAds.instance.updateRequestConfiguration(RequestConfiguration(maxAdContentRating: MaxAdContentRating.g));
    _ready = true;
    return true;
  }

  @override
  Future<VideoResult> show() async {
    if (!AppConfig.videosOn || !await _start()) return VideoResult.unavailable;
    final loaded = Completer<RewardedAd?>();
    await RewardedAd.load(
      adUnitId: AppConfig.rewardedUnit,
      request: const AdRequest(nonPersonalizedAds: true),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: loaded.complete,
        onAdFailedToLoad: (error) => loaded.complete(null),
      ),
    );
    final ad = await loaded.future.timeout(const Duration(seconds: 20), onTimeout: () => null);
    if (ad == null) return VideoResult.unavailable;
    final done = Completer<VideoResult>();
    var earned = false;
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        if (!done.isCompleted) done.complete(earned ? VideoResult.watched : VideoResult.skipped);
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        ad.dispose();
        if (!done.isCompleted) done.complete(VideoResult.unavailable);
      },
    );
    await ad.show(onUserEarnedReward: (ad, reward) => earned = true);
    return done.future;
  }
}

final rewardedVideosProvider = Provider<RewardedVideos>((ref) => AdMobVideos());

/// A pack as the store sells it, with the price in the person's currency.
class DropPack {
  const DropPack({required this.id, required this.drops, required this.price, this.details});

  final String id;
  final int drops;
  final String price;
  final ProductDetails? details;
}

/// A pack that's been paid for: its drops, and whether they're in the
/// balance yet. Not saved means they'll be added the next time the app
/// opens with a connection.
typedef PackNews = ({int drops, bool saved});

/// The app store: the packs on sale, buying one, and turning finished
/// purchases into drops.
abstract class DropStore {
  /// Purchases are pretend ones, for trying the app out.
  bool get isTest => false;

  /// The packs, cheapest first, or empty when the store can't sell them.
  Future<List<DropPack>> packs();

  /// Opens the store's own purchase sheet. False if it couldn't open.
  Future<bool> buy(DropPack pack);

  /// Starts turning purchases into drops for [uid], including any that
  /// finished while the app was closed.
  void listen(String uid, DropsRepository repo);

  /// Stops, when nobody is signed in.
  void stop();

  /// Each pack as its purchase comes through, for a thank-you.
  Stream<PackNews> get news;
}

class AppStoreDrops implements DropStore {
  @override
  bool get isTest => false;

  StreamSubscription<List<PurchaseDetails>>? _sub;
  String? _uid;
  final _news = StreamController<PackNews>.broadcast();

  InAppPurchase get _store => InAppPurchase.instance;

  static bool get _android => defaultTargetPlatform == TargetPlatform.android;

  @override
  Stream<PackNews> get news => _news.stream;

  @override
  Future<List<DropPack>> packs() async {
    if (!await _store.isAvailable()) return const [];
    final found = await _store.queryProductDetails(dropPacks.keys.toSet());
    return [
      for (final d in found.productDetails) DropPack(id: d.id, drops: dropPacks[d.id]!, price: d.price, details: d),
    ]..sort((a, b) => a.drops.compareTo(b.drops));
  }

  @override
  Future<bool> buy(DropPack pack) async {
    final details = pack.details;
    if (details == null) return false;
    // On Android a pack is used up in [_deliver], once its drops are saved.
    // Left to the plugin, it's used up the moment it's paid for, and a
    // purchase whose drops then failed to save would be gone for good.
    return _store.buyConsumable(
      purchaseParam: PurchaseParam(productDetails: details),
      autoConsume: !_android,
    );
  }

  @override
  void listen(String uid, DropsRepository repo) {
    if (_uid == uid && _sub != null) return;
    stop();
    _uid = uid;
    _sub = _store.purchaseStream.listen((purchases) async {
      for (final p in purchases) {
        try {
          await _deliver(uid, repo, p);
        } catch (e, s) {
          // Left unfinished, so the store hands it over again next time.
          reportError(null, e, s);
          if (dropPacks[p.productID] case final drops?) _news.add((drops: drops, saved: false));
        }
      }
    }, onError: (Object e, StackTrace s) => reportError(null, e, s));
    if (_android) unawaited(_recover());
  }

  @override
  void stop() {
    _sub?.cancel();
    _sub = null;
    _uid = null;
  }

  /// Android only tells of purchases made while the app is open, so this
  /// asks for any that were paid for but never turned into drops.
  Future<void> _recover() async {
    try {
      if (await _store.isAvailable()) await _store.restorePurchases();
    } catch (e) {
      debugPrint('Store: $e');
    }
  }

  /// Drops first, then the store is told the purchase is done, so one is
  /// never finished without its drops. Until the receipt is checked on a
  /// server, this trusts the store's answer on the device.
  Future<void> _deliver(String uid, DropsRepository repo, PurchaseDetails p) async {
    if (p.status != PurchaseStatus.purchased && p.status != PurchaseStatus.restored) {
      // Still pending, cancelled or failed: nothing to give.
      if (p.pendingCompletePurchase) await _store.completePurchase(p);
      return;
    }
    final drops = dropPacks[p.productID];
    if (drops == null) return;
    // Paid for some slow way (cash at a shop, say) and not through yet.
    if (p is GooglePlayPurchaseDetails && p.billingClientPurchase.purchaseState != PurchaseStateWrapper.purchased) {
      return;
    }
    if (await repo.grantPack(uid, purchaseId: purchaseKey(p), product: p.productID)) {
      _news.add((drops: drops, saved: true));
    }
    if (p is GooglePlayPurchaseDetails) {
      // Using it up lets the same pack be bought again. If this fails the
      // drops are safe, and it's tried again the next time the app opens.
      final used = await _store.getPlatformAddition<InAppPurchaseAndroidPlatformAddition>().consumePurchase(p);
      if (used.responseCode != BillingResponse.ok) debugPrint('Store: consume ${used.responseCode}');
    } else if (p.pendingCompletePurchase) {
      await _store.completePurchase(p);
    }
  }
}

/// What a purchase is filed under, the same every time the store hands it
/// over: its order number, or, when there isn't one, the start of its
/// purchase token.
String purchaseKey(PurchaseDetails p) {
  final id = p.purchaseID;
  if (id != null && id.isNotEmpty) return id;
  final token = p.verificationData.serverVerificationData;
  if (token.isNotEmpty) return token.length > 100 ? token.substring(0, 100) : token;
  return '${p.productID}-${p.transactionDate ?? 'unknown'}';
}

/// Pretend packs for the emulators, where no real store can sell: buying
/// one adds its drops straight away, as a purchase would. Never in a
/// release build.
class TestDrops implements DropStore {
  String? _uid;
  DropsRepository? _repo;

  @override
  bool get isTest => true;

  @override
  Future<List<DropPack>> packs() async => [
    for (final MapEntry(key: id, value: drops) in dropPacks.entries) DropPack(id: id, drops: drops, price: 'Test'),
  ];

  @override
  Future<bool> buy(DropPack pack) async {
    final uid = _uid, repo = _repo;
    if (uid == null || repo == null) return false;
    await repo.grantPack(uid, purchaseId: 'test-${DateTime.now().microsecondsSinceEpoch}', product: pack.id);
    return true;
  }

  @override
  void listen(String uid, DropsRepository repo) {
    _uid = uid;
    _repo = repo;
  }

  @override
  void stop() {
    _uid = null;
    _repo = null;
  }

  @override
  Stream<PackNews> get news => const Stream.empty();
}

final dropStoreProvider = Provider<DropStore>((ref) => useFirebaseEmulators ? TestDrops() : AppStoreDrops());

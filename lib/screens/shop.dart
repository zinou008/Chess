import 'package:flutter/material.dart';
import '../credits.dart';
import '../theme.dart';

/// Fill in points and price here once they are decided.
const offers = <({int? points, String? price})>[
  (points: null, price: null),
  (points: null, price: null),
  (points: null, price: null),
  (points: null, price: null),
  (points: null, price: null),
  (points: null, price: null),
];

/// Placeholder until a rewarded-ad SDK is added.
/// Must return true only when the ad was watched to the end.
Future<bool> showRewardedAd() async => true;

class ShopScreen extends StatefulWidget {
  const ShopScreen({super.key});
  @override
  State<ShopScreen> createState() => _ShopState();
}

class _ShopState extends State<ShopScreen> {
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    refreshCredits();
  }

  void _toast(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  Future<void> _watch() async {
    setState(() => _busy = true);
    try {
      if (await showRewardedAd()) {
        await rewardAd();
        if (mounted) _toast('+$adReward points added');
      }
    } catch (e) {
      debugPrint('reward-ad: $e');
      if (mounted) _toast('Could not add points. Check your connection and try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _offer(({int? points, String? price}) o) => Material(
        color: cream,
        elevation: 6,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18), side: const BorderSide(color: walnut, width: 3)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _toast('Offers are coming soon'),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.monetization_on, color: walnut, size: 34),
                const SizedBox(height: 6),
                Text(o.points == null ? 'Soon' : '${o.points}',
                    style: const TextStyle(color: walnut, fontSize: 18, fontWeight: FontWeight.bold)),
                if (o.price != null) Text(o.price!, style: const TextStyle(color: walnut)),
              ]),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => WoodScaffold(
        title: 'Get Points',
        actions: const [Padding(padding: EdgeInsets.only(right: 8), child: CreditsChip(canTopUp: false))],
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              GridView.count(
                crossAxisCount: 3,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                padding: EdgeInsets.zero,
                mainAxisSpacing: 14,
                crossAxisSpacing: 14,
                children: [for (final o in offers) _offer(o)],
              ),
              const SizedBox(height: 24),
              ValueListenableBuilder<int>(
                valueListenable: adsWatched,
                builder: (_, watched, child) => SizedBox(
                  height: 84,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      disabledBackgroundColor: const Color(0xDD2B180C),
                      disabledForegroundColor: cream,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                          side: const BorderSide(color: walnut, width: 3)),
                    ),
                    onPressed: _busy || watched >= adLimit ? null : _watch,
                    child: Row(children: [
                      const Icon(Icons.ondemand_video, size: 30),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(watched >= adLimit ? 'Come back tomorrow' : 'Watch an ad +$adReward points',
                            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                      ),
                      Text('$watched/$adLimit', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    ]),
                  ),
                ),
              ),
            ]),
          ),
        ),
      );
}

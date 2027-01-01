import 'package:flutter/material.dart';
import '../credits.dart';
import '../theme.dart';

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

  @override
  Widget build(BuildContext context) => WoodScaffold(
        title: 'Get Points',
        actions: const [Padding(padding: EdgeInsets.only(right: 8), child: CreditsChip(canTopUp: false))],
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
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

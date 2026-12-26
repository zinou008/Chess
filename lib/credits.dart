import 'dart:math';
import 'package:flutter/material.dart';
import 'app_config.dart';
import 'config.dart';
import 'screens/shop.dart';
import 'theme.dart';

/// Balance as the server last reported it, null until it has been loaded.
final credits = ValueNotifier<int?>(null);

int get adReward => AppConfig.adReward;
int get adLimit => AppConfig.adLimit;

/// Rewarded ads watched today (UTC day, like the server).
final adsWatched = ValueNotifier<int>(0);

int _apply(dynamic wallet) =>
    credits.value = (wallet['daily_credits'] as int) + (wallet['paid_credits'] as int);

/// The server creates the wallet and applies the daily refill.
Future<int> loadCredits() async {
  final balance = _apply(await supabase.rpc('get_wallet'));
  final today = DateTime.now().toUtc().toIso8601String().substring(0, 10);
  final ads = await supabase
      .from('credit_transactions')
      .select('id')
      .eq('kind', 'ad')
      .gte('created_at', '${today}T00:00:00Z');
  adsWatched.value = ads.length;
  return balance;
}

/// For places that only display the balance: offline keeps the last value.
Future<void> refreshCredits() async {
  try {
    await loadCredits();
  } catch (e) {
    debugPrint('credits: $e');
  }
}

void clearCredits() {
  credits.value = null;
  adsWatched.value = 0;
}

/// Charges one analysis ('fast' or 'pro'). Throws if the server refuses.
Future<void> spendCredits(String kind) async {
  final requestId = '${DateTime.now().microsecondsSinceEpoch}-${Random().nextInt(1 << 32)}';
  _apply(await supabase.rpc('spend_credits', params: {'p_kind': kind, 'p_request_id': requestId}));
}

/// The Edge Function grants the points; the database allows [adLimit] a day.
Future<void> rewardAd() async {
  await supabase.functions.invoke('reward-ad');
  await refreshCredits();
}

class CreditsChip extends StatelessWidget {
  const CreditsChip({super.key, this.canTopUp = true});
  final bool canTopUp;

  @override
  Widget build(BuildContext context) => Material(
        color: const Color(0xDD2B180C),
        shape: const StadiumBorder(side: BorderSide(color: brass)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: canTopUp
              ? () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ShopScreen()))
              : null,
          child: Padding(
            padding: EdgeInsets.fromLTRB(10, 6, canTopUp ? 6 : 12, 6),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.monetization_on, color: brass, size: 20),
              const SizedBox(width: 6),
              ValueListenableBuilder<int?>(
                valueListenable: credits,
                builder: (_, v, child) => Text('${v ?? '–'}', style: const TextStyle(color: cream, fontWeight: FontWeight.bold)),
              ),
              if (canTopUp) const SizedBox(width: 8),
              if (canTopUp) const CircleAvatar(radius: 10, backgroundColor: brass, child: Icon(Icons.add, size: 16, color: walnut)),
            ]),
          ),
        ),
      );
}

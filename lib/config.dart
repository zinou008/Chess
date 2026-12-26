import 'package:supabase_flutter/supabase_flutter.dart';

// --dart-define wins; an empty value falls back to the text below.
const _url = String.fromEnvironment('SUPABASE_URL');
const supabaseUrl = _url == '' ? 'https://khpsuzilvoqikjrjixco.supabase.co' : _url;

/// Publishable key (sb_publishable_...) from Project Settings > API Keys.
/// Never put a secret or service_role key here.
const _key = String.fromEnvironment('SUPABASE_ANON_KEY');
const supabaseKey = _key == '' ? 'sb_publishable_NfMqMVZFMtkAD9UaR5jdzQ_URY0EuvB' : _key;

SupabaseClient get supabase => Supabase.instance.client;

/// Settings read from the app_config table at launch; defaults apply offline.
class AppConfig {
  /// Raise in each release; app_config.min_build above it forces an update.
  static const appBuild = 1;
  static int reviewCost = 50, reviewDepth = 20, selfDepth = 14;
  static int adReward = 30, adLimit = 5, minBuild = 1;
  static bool maintenance = false;
  static String announcement = '';

  static bool get blocked => maintenance || appBuild < minBuild;

  static Future<void> load() async {
    try {
      final r = await supabase.from('app_config').select().single().timeout(const Duration(seconds: 4));
      reviewCost = r['review_cost'] as int;
      reviewDepth = r['review_depth'] as int;
      selfDepth = r['self_depth'] as int;
      adReward = r['ad_reward'] as int;
      adLimit = r['ad_daily_limit'] as int;
      minBuild = r['min_build'] as int;
      maintenance = r['maintenance'] as bool;
      announcement = r['announcement'] as String;
    } catch (_) {}
  }
}

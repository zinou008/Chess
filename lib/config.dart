import 'package:supabase_flutter/supabase_flutter.dart';

// --dart-define wins; an empty value falls back to the text below.
const _url = String.fromEnvironment('SUPABASE_URL');
const supabaseUrl = _url == '' ? 'https://khpsuzilvoqikjrjixco.supabase.co' : _url;

/// Publishable key (sb_publishable_...) from Project Settings > API Keys.
/// Never put a secret or service_role key here.
const _key = String.fromEnvironment('SUPABASE_ANON_KEY');
const supabaseKey = _key == '' ? 'sb_publishable_NfMqMVZFMtkAD9UaR5jdzQ_URY0EuvB' : _key;

SupabaseClient get supabase => Supabase.instance.client;

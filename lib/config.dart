import 'package:supabase_flutter/supabase_flutter.dart';

const supabaseUrl = 'https://khpsuzilvoqikjrjixco.supabase.co';

/// Publishable key (sb_publishable_...) from Project Settings > API Keys.
/// Never put a secret or service_role key here.
const supabaseKey = 'PASTE_PUBLISHABLE_KEY';

SupabaseClient get supabase => Supabase.instance.client;

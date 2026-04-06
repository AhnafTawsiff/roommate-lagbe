import 'package:flutter_dotenv/flutter_dotenv.dart';

class AppConfig {
  static late String supabaseUrl;
  static late String supabaseAnonKey;

  /// Your personal bKash number — users send token payment here.
  static const String bkashNumber = '01711343371';
  static const String bkashType   = 'Personal';     // or 'Merchant'

  /// Initialize configuration from .env file
  static Future<void> initialize() async {
    await dotenv.load();
    
    supabaseUrl = dotenv.env['SUPABASE_URL'] ?? '';
    supabaseAnonKey = dotenv.env['SUPABASE_ANON_KEY'] ?? '';
    
    if (supabaseUrl.isEmpty || supabaseAnonKey.isEmpty) {
      throw Exception('Missing SUPABASE_URL or SUPABASE_ANON_KEY in .env file');
    }
  }
}

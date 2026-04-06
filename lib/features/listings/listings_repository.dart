import 'package:supabase_flutter/supabase_flutter.dart';

class ListingsRepository {
  final _client = Supabase.instance.client;
  static const _timeout = Duration(seconds: 15);

  Future<List<Map<String, dynamic>>> fetchListings({String? type}) async {
    try {
      dynamic data;
      
      if (type != null) {
        data = await _client
            .from('listings')
            .select('*, profiles(full_name)')
            .eq('is_active', true)
            .eq('type', type)
            .order('created_at', ascending: false)
            .timeout(_timeout, onTimeout: () {
              throw TimeoutException('Request timeout while fetching listings');
            });
      } else {
        data = await _client
            .from('listings')
            .select('*, profiles(full_name)')
            .eq('is_active', true)
            .order('created_at', ascending: false)
            .timeout(_timeout, onTimeout: () {
              throw TimeoutException('Request timeout while fetching listings');
            });
      }
      
      return List<Map<String, dynamic>>.from(data ?? []);
    } on TimeoutException {
      throw Exception('Request timed out. Please check your connection and try again.');
    } on PostgrestException catch (e) {
      throw Exception('Database error: ${e.message}');
    } catch (e) {
      throw Exception('Failed to fetch listings: ${e.toString()}');
    }
  }

  Future<String> createListing({
    required Map<String, dynamic> data,
  }) async {
    try {
      final response = await _client
          .from('listings')
          .insert(data)
          .select('id')
          .timeout(_timeout, onTimeout: () {
            throw TimeoutException('Request timeout creating listing');
          });

      if (response.isEmpty) {
        throw Exception('Failed to create listing');
      }
      
      return response.first['id'];
    } on TimeoutException {
      throw Exception('Request timed out. Please try again.');
    } on PostgrestException catch (e) {
      throw Exception('Failed to create listing: ${e.message}');
    } catch (e) {
      throw Exception('Error creating listing: ${e.toString()}');
    }
  }
}

class TimeoutException implements Exception {
  final String message;
  TimeoutException(this.message);
  
  @override
  String toString() => message;
}



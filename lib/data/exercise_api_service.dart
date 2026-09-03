import 'dart:convert';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:gym_app/data/exercise_model.dart';

class ExerciseApiService {
  ExerciseApiService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  String _envOrEmpty(String key) {
    try {
      return dotenv.env[key] ?? '';
    } catch (_) {
      // If dotenv was never initialized, treat as empty so we hit
      // the explicit config error below instead of a cryptic
      // NothingInitializedError.
      return '';
    }
  }

  String get _baseUrl => _envOrEmpty('EXERCISEDB_BASE_URL');

  Map<String, String> get _headers {
    final apiKey = _envOrEmpty('RAPIDAPI_KEY');
    final host = _envOrEmpty('RAPIDAPI_HOST');
    return {
      'X-RapidAPI-Key': apiKey,
      'X-RapidAPI-Host': host,
    };
  }

  Future<List<Exercise>> fetchAllExercises({int totalLimit = 1500}) async {
    if (_baseUrl.isEmpty) {
      throw StateError('EXERCISEDB_BASE_URL is not set in .env');
    }

    // ExerciseDB is commonly paginated. Some deployments ignore very large
    // limits and return a small default page (often 10). We page using offset.
    const pageSize = 50;
    final results = <Exercise>[];
    final seenIds = <String>{};
    var offset = 0;
    var pages = 0;
    const maxPages = 200;

    while (results.length < totalLimit && pages < maxPages) {
      final remaining = totalLimit - results.length;
      final take = remaining < pageSize ? remaining : pageSize;

      final uri = Uri.parse('$_baseUrl/exercises?limit=$take&offset=$offset');
      final response = await _client.get(uri, headers: _headers);

      if (response.statusCode != 200) {
        throw Exception('Failed to load exercises: ${response.statusCode}');
      }

      final decoded = json.decode(response.body);
      final List<dynamic> data;
      if (decoded is List) {
        data = decoded;
      } else if (decoded is Map && decoded['results'] is List) {
        data = decoded['results'] as List<dynamic>;
      } else {
        throw Exception('Unexpected ExerciseDB response shape');
      }

      if (data.isEmpty) {
        break;
      }

      final exercises = data
          .map((e) => Exercise.fromJson(e as Map<String, dynamic>))
          .where((e) => e.id.isNotEmpty)
          .toList();

      var added = 0;
      for (final ex in exercises) {
        if (seenIds.add(ex.id)) {
          results.add(ex);
          added++;
          if (results.length >= totalLimit) break;
        }
      }

      // If we couldn't add anything new, stop to avoid infinite loops.
      if (added == 0) {
        break;
      }

      offset += data.length;
      pages++;
    }

    return results;
  }
}

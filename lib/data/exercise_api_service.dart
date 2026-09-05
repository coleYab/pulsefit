import 'dart:convert';
import 'dart:async';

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

  String get _baseUrl {
    final env = _envOrEmpty('EXERCISEDB_BASE_URL');
    return env.isEmpty ? 'https://exercisedb.p.rapidapi.com' : env;
  }

  Map<String, String> get _headers {
    final apiKey = _envOrEmpty('RAPIDAPI_KEY');
    final host = _envOrEmpty('RAPIDAPI_HOST');
    if (apiKey.isEmpty) {
      throw StateError('RAPIDAPI_KEY is not set in .env');
    }
    return {
      'X-RapidAPI-Key': apiKey,
      'X-RapidAPI-Host': host.isEmpty ? 'exercisedb.p.rapidapi.com' : host,
    };
  }

  Future<void> validateCredentials() async {
    final uri = Uri.parse('$_baseUrl/exercises/targetList');
    final response = await _getWithRateLimitRetry(uri);
    if (response.statusCode != 200) {
      throw Exception(
        'ExerciseDB credentials check failed: ${response.statusCode} (${response.reasonPhrase ?? ''})',
      );
    }
  }

  Future<http.Response> _getWithRateLimitRetry(Uri uri) async {
    const maxAttempts = 6;
    for (var attempt = 0; attempt < maxAttempts; attempt++) {
      final response = await _client.get(uri, headers: _headers);

      if (response.statusCode != 429) {
        return response;
      }

      // 429 Too Many Requests: apply backoff before retrying.
      final retryAfterHeader = response.headers['retry-after'];
      final retryAfterSeconds = int.tryParse(retryAfterHeader ?? '');
      final backoffSeconds = retryAfterSeconds ?? (1 << attempt);
      await Future.delayed(Duration(seconds: backoffSeconds.clamp(1, 30)));
    }

    // Final attempt result (no further retry)
    return _client.get(uri, headers: _headers);
  }

  Future<List<Exercise>> fetchAllExercises({int totalLimit = 1500}) async {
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
      final response = await _getWithRateLimitRetry(uri);

      if (response.statusCode != 200) {
        if (response.statusCode == 429) {
          throw Exception(
            'RapidAPI rate limit reached (429). Please wait a bit and try again.',
          );
        }
        if (response.statusCode == 401 || response.statusCode == 403) {
          final bodyPreview = response.body.length > 300
              ? response.body.substring(0, 300)
              : response.body;
          throw Exception(
            'RapidAPI credentials rejected (${response.statusCode}). Check RAPIDAPI_KEY / RAPIDAPI_HOST in .env.\n$bodyPreview',
          );
        }
        final bodyPreview = response.body.length > 300
            ? response.body.substring(0, 300)
            : response.body;
        throw Exception(
          'Failed to load exercises: ${response.statusCode} (${response.reasonPhrase ?? ''})\n$bodyPreview',
        );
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

      // Be gentle to avoid hitting rate limits.
      await Future.delayed(const Duration(milliseconds: 200));
    }

    return results;
  }

  Future<Exercise> fetchExerciseById(String id) async {
    final trimmed = id.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Exercise id is empty');
    }

    final uri = Uri.parse('$_baseUrl/exercises/exercise/$trimmed');
    final response = await _getWithRateLimitRetry(uri);

    if (response.statusCode != 200) {
      if (response.statusCode == 429) {
        throw Exception(
          'RapidAPI rate limit reached (429). Please wait a bit and try again.',
        );
      }
      if (response.statusCode == 401 || response.statusCode == 403) {
        final bodyPreview = response.body.length > 300
            ? response.body.substring(0, 300)
            : response.body;
        throw Exception(
          'RapidAPI credentials rejected (${response.statusCode}). Check RAPIDAPI_KEY / RAPIDAPI_HOST in .env.\n$bodyPreview',
        );
      }
      final bodyPreview = response.body.length > 300
          ? response.body.substring(0, 300)
          : response.body;
      throw Exception(
        'Failed to load exercise $trimmed: ${response.statusCode} (${response.reasonPhrase ?? ''})\n$bodyPreview',
      );
    }

    final decoded = json.decode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw Exception('Unexpected ExerciseDB response shape for exercise details');
    }
    return Exercise.fromJson(decoded);
  }
}

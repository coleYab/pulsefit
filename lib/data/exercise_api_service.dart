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

  Future<List<Exercise>> fetchAllExercises({int limit = 1300}) async {
    if (_baseUrl.isEmpty) {
      throw StateError('EXERCISEDB_BASE_URL is not set in .env');
    }

    final uri = Uri.parse('$_baseUrl/exercises?limit=$limit');
    final response = await _client.get(uri, headers: _headers);

    if (response.statusCode != 200) {
      throw Exception('Failed to load exercises: ${response.statusCode}');
    }

    final List<dynamic> data = json.decode(response.body) as List<dynamic>;
    return data
        .map((e) => Exercise.fromJson(e as Map<String, dynamic>))
        .toList();
  }
}

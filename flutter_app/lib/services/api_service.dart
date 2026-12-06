import 'dart:convert';
import 'package:http/http.dart' as http;

class ApiService {
  ApiService._();
  static final ApiService instance = ApiService._();

  static const String baseUrl = 'https://workout-tracker-backend-wga7.onrender.com/api';
  static const String socketUrl = 'https://workout-tracker-backend-wga7.onrender.com';

  String? _token;
  void Function(String newToken)? onTokenRefreshed;

  void setToken(String? token) {
    _token = token;
  }

  String? get token => _token;

  Map<String, String> _headers() => {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        if (_token != null && _token!.isNotEmpty) 'Authorization': 'Bearer $_token',
      };

  Future<dynamic> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Duration timeout = const Duration(seconds: 20),
  }) async {
    final uri = Uri.parse('$baseUrl$path');
    late http.Response res;

    switch (method) {
      case 'GET':
        res = await http.get(uri, headers: _headers()).timeout(timeout);
        break;
      case 'POST':
        res = await http
            .post(uri, headers: _headers(), body: body != null ? jsonEncode(body) : null)
            .timeout(timeout);
        break;
      case 'PUT':
        res = await http
            .put(uri, headers: _headers(), body: body != null ? jsonEncode(body) : null)
            .timeout(timeout);
        break;
      case 'DELETE':
        res = await http.delete(uri, headers: _headers()).timeout(timeout);
        break;
      default:
        throw UnsupportedError('Unsupported method $method');
    }

    final renewed = res.headers['x-new-token'];
    if (renewed != null && renewed.isNotEmpty && renewed != _token) {
      _token = renewed;
      onTokenRefreshed?.call(renewed);
    }

    final decoded = res.body.isNotEmpty ? jsonDecode(res.body) : {};
    if (res.statusCode >= 200 && res.statusCode < 300) {
      return decoded;
    }
    final msg = decoded is Map ? (decoded['message'] ?? 'Request failed (${res.statusCode})') : 'Request failed';
    throw Exception(msg.toString());
  }

  Future<Map<String, dynamic>> login(String email, String password) async {
    final res = await _request('POST', '/auth/login', body: {'email': email, 'password': password});
    return Map<String, dynamic>.from(res as Map);
  }

  Future<Map<String, dynamic>> register(String name, String email, String password) async {
    final res = await _request('POST', '/auth/register', body: {'name': name, 'email': email, 'password': password});
    return Map<String, dynamic>.from(res as Map);
  }

  Future<Map<String, dynamic>> getProfile() async {
    final res = await _request('GET', '/users/profile');
    return Map<String, dynamic>.from(res as Map);
  }

  Future<List<dynamic>> fetchWorkouts({int limit = 60}) async {
    final res = await _request('GET', '/workouts?limit=$limit');
    return (res['workouts'] as List?) ?? [];
  }

  Future<Map<String, dynamic>> createWorkout(Map<String, dynamic> payload) async {
    final res = await _request('POST', '/workouts', body: payload);
    return Map<String, dynamic>.from(res as Map);
  }

  Future<void> deleteWorkout(String id) async {
    await _request('DELETE', '/workouts/$id');
  }

  Future<List<dynamic>> fetchPRs() async {
    final res = await _request('GET', '/workouts/prs');
    return (res['prs'] as List?) ?? [];
  }

  Future<List<dynamic>> fetchPlans() async {
    final res = await _request('GET', '/plans');
    return (res['plans'] as List?) ?? [];
  }

  Future<Map<String, dynamic>> createPlan(Map<String, dynamic> payload) async {
    final res = await _request('POST', '/plans', body: payload);
    return Map<String, dynamic>.from(res as Map);
  }

  Future<void> deletePlan(String id) async {
    await _request('DELETE', '/plans/$id');
  }

  Future<List<dynamic>> fetchMeals() async {
    final res = await _request('GET', '/nutrition/meals');
    return (res['data'] as List?) ?? [];
  }

  Future<Map<String, dynamic>> createMeal(Map<String, dynamic> payload) async {
    final res = await _request('POST', '/nutrition/meals', body: payload);
    return Map<String, dynamic>.from(res as Map);
  }

  Future<void> deleteMeal(String id) async {
    await _request('DELETE', '/nutrition/meals/$id');
  }

  Future<Map<String, dynamic>> fetchNutritionTargets() async {
    final res = await _request('GET', '/nutrition/users/me/targets');
    return Map<String, dynamic>.from((res['data'] as Map?) ?? {});
  }

  Future<void> updateNutritionTargets(Map<String, dynamic> payload) async {
    await _request('PUT', '/nutrition/users/me/targets', body: payload);
  }

  Future<List<dynamic>> fetchBodyMetrics() async {
    final res = await _request('GET', '/body-metrics?limit=50');
    return (res['metrics'] as List?) ?? [];
  }

  Future<Map<String, dynamic>> createBodyMetric(Map<String, dynamic> payload) async {
    final res = await _request('POST', '/body-metrics', body: payload);
    return Map<String, dynamic>.from(res as Map);
  }

  Future<List<dynamic>> fetchChatMessages(String room) async {
    final res = await _request('GET', '/chat/messages?room=$room&limit=60');
    return (res['messages'] as List?) ?? [];
  }

  Future<Map<String, dynamic>> sendChatMessageRest(Map<String, dynamic> payload) async {
    final res = await _request('POST', '/chat/messages', body: payload);
    return Map<String, dynamic>.from(res as Map);
  }

  Future<List<dynamic>> fetchPosts() async {
    final res = await _request('GET', '/posts?limit=40');
    return (res['posts'] as List?) ?? [];
  }

  Future<Map<String, dynamic>> createPost(String content, String category) async {
    final res = await _request('POST', '/posts', body: {'content': content, 'category': category});
    return Map<String, dynamic>.from(res as Map);
  }

  Future<Map<String, dynamic>> togglePostLike(String postId) async {
    final res = await _request('POST', '/posts/$postId/like');
    return Map<String, dynamic>.from(res as Map);
  }

  Future<Map<String, dynamic>> commentOnPost(String postId, String content) async {
    final res = await _request('POST', '/posts/$postId/comment', body: {'content': content});
    return Map<String, dynamic>.from(res as Map);
  }
}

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
      case 'PATCH':
        res = await http
            .patch(uri, headers: _headers(), body: body != null ? jsonEncode(body) : null)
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

  // ---- AUTH ----
  Future<Map<String, dynamic>> login(String email, String password) async {
    final res = await _request('POST', '/auth/login', body: {'email': email, 'password': password});
    return Map<String, dynamic>.from(res as Map);
  }

  Future<Map<String, dynamic>> register(String name, String email, String password) async {
    final res = await _request('POST', '/auth/register', body: {'name': name, 'email': email, 'password': password});
    return Map<String, dynamic>.from(res as Map);
  }

  // ---- PROFILE, ONBOARDING, SETTINGS & STREAKS ----
  Future<Map<String, dynamic>> getProfile() async {
    final res = await _request('GET', '/users/profile');
    return Map<String, dynamic>.from(res as Map);
  }

  Future<Map<String, dynamic>> updateProfile(Map<String, dynamic> payload) async {
    final res = await _request('PUT', '/users/profile', body: payload);
    return Map<String, dynamic>.from(res as Map);
  }

  Future<Map<String, dynamic>> getSettings() async {
    final res = await _request('GET', '/users/settings');
    return Map<String, dynamic>.from(res as Map);
  }

  Future<Map<String, dynamic>> updateSettings(Map<String, dynamic> payload) async {
    final res = await _request('PUT', '/users/settings', body: payload);
    return Map<String, dynamic>.from(res as Map);
  }

  Future<Map<String, dynamic>> submitOnboarding(Map<String, dynamic> payload) async {
    final res = await _request('POST', '/users/onboarding', body: payload);
    return Map<String, dynamic>.from(res as Map);
  }

  Future<Map<String, dynamic>> recalculateTdee(Map<String, dynamic> payload) async {
    final res = await _request('POST', '/users/recalculate-tdee', body: payload);
    return Map<String, dynamic>.from(res as Map);
  }

  Future<void> resetOnboarding() async {
    await _request('POST', '/users/onboarding/reset');
  }

  Future<Map<String, dynamic>> fetchTodaysWorkoutSuggestion() async {
    final res = await _request('GET', '/users/todays-workout');
    return Map<String, dynamic>.from(res as Map);
  }

  Future<Map<String, dynamic>> fetchStreakStatus() async {
    final res = await _request('GET', '/users/streak/status');
    return Map<String, dynamic>.from(res as Map);
  }

  Future<Map<String, dynamic>> checkInStreak() async {
    final res = await _request('POST', '/users/streak/check-in');
    return Map<String, dynamic>.from(res as Map);
  }

  // ---- WORKOUTS & PRs ----
  Future<List<dynamic>> fetchWorkouts({int limit = 80}) async {
    final res = await _request('GET', '/workouts?limit=$limit');
    return (res['workouts'] as List?) ?? [];
  }

  Future<Map<String, dynamic>> createWorkout(Map<String, dynamic> payload) async {
    final res = await _request('POST', '/workouts', body: payload);
    return Map<String, dynamic>.from(res as Map);
  }

  Future<Map<String, dynamic>> updateWorkout(String id, Map<String, dynamic> payload) async {
    final res = await _request('PUT', '/workouts/$id', body: payload);
    return Map<String, dynamic>.from(res as Map);
  }

  Future<bool> toggleWorkoutVisibility(String id) async {
    final res = await _request('PATCH', '/workouts/$id/visibility');
    return res['isPublic'] == true;
  }

  Future<void> deleteWorkout(String id) async {
    await _request('DELETE', '/workouts/$id');
  }

  Future<List<dynamic>> fetchPRs() async {
    final res = await _request('GET', '/workouts/prs');
    return (res['prs'] as List?) ?? [];
  }

  Future<Map<String, dynamic>> fetchPreviousPerformance(String exerciseName) async {
    final encoded = Uri.encodeComponent(exerciseName);
    final res = await _request('GET', '/workouts/previous-performance/$encoded');
    return Map<String, dynamic>.from(res as Map);
  }

  Future<List<dynamic>> fetchExerciseProgression(String exerciseName) async {
    final encoded = Uri.encodeComponent(exerciseName);
    final res = await _request('GET', '/analytics/exercise-progression/$encoded');
    return (res['data'] as List?) ?? [];
  }

  // ---- PLANS & SPLITS ----
  Future<List<dynamic>> fetchPlans() async {
    final res = await _request('GET', '/plans');
    return (res['plans'] as List?) ?? [];
  }

  Future<Map<String, dynamic>> createPlan(Map<String, dynamic> payload) async {
    final res = await _request('POST', '/plans', body: payload);
    return Map<String, dynamic>.from(res as Map);
  }

  Future<Map<String, dynamic>> updatePlan(String id, Map<String, dynamic> payload) async {
    final res = await _request('PUT', '/plans/$id', body: payload);
    return Map<String, dynamic>.from(res as Map);
  }

  Future<Map<String, dynamic>> duplicatePlan(String id) async {
    final res = await _request('POST', '/plans/$id/duplicate');
    return Map<String, dynamic>.from(res as Map);
  }

  Future<void> deletePlan(String id) async {
    await _request('DELETE', '/plans/$id');
  }

  Future<List<dynamic>> fetchWorkoutSplits() async {
    final res = await _request('GET', '/workout-splits');
    return (res['splits'] as List?) ?? (res['data'] as List?) ?? [];
  }

  Future<List<int>> fetchFavoriteSplits() async {
    final res = await _request('GET', '/users/favorites/splits');
    final raw = (res['favoriteSplits'] as List?) ?? (res['favorites'] as List?) ?? [];
    return raw.map((e) => (e as num?)?.toInt() ?? 0).where((v) => v > 0).toList();
  }

  Future<void> toggleFavoriteSplit(int splitId, bool isFavorite) async {
    if (isFavorite) {
      await _request('POST', '/workout-splits/favorite', body: {'splitId': splitId});
    } else {
      await _request('DELETE', '/workout-splits/favorite/$splitId');
    }
  }

  // ---- NUTRITION ----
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

  Future<List<dynamic>> searchFoodsOnline(String query) async {
    final q = Uri.encodeQueryComponent(query);
    final res = await _request('GET', '/nutrition/foods/search?q=$q');
    return (res['foods'] as List?) ?? (res['data'] as List?) ?? [];
  }

  // ---- BODY METRICS ----
  Future<List<dynamic>> fetchBodyMetrics() async {
    final res = await _request('GET', '/body-metrics?limit=50');
    return (res['metrics'] as List?) ?? [];
  }

  Future<Map<String, dynamic>> createBodyMetric(Map<String, dynamic> payload) async {
    final res = await _request('POST', '/body-metrics', body: payload);
    return Map<String, dynamic>.from(res as Map);
  }

  // ---- ANALYTICS, ACHIEVEMENTS & FITNESS INTELLIGENCE ----
  Future<List<dynamic>> fetchAchievements() async {
    final res = await _request('GET', '/achievements');
    return (res['achievements'] as List?) ?? [];
  }

  Future<Map<String, dynamic>> fetchWeeklyReport({String range = 'week'}) async {
    final res = await _request('GET', '/analytics/weekly-report?range=$range');
    return Map<String, dynamic>.from((res['report'] as Map?) ?? {});
  }

  Future<Map<String, dynamic>> fetchIntelligenceRecommendations() async {
    final res = await _request('GET', '/intelligence/recommendations');
    return Map<String, dynamic>.from(res as Map);
  }

  // ---- REVIEWS ----
  Future<List<dynamic>> fetchReviews(String exerciseId) async {
    final encoded = Uri.encodeComponent(exerciseId);
    final res = await _request('GET', '/reviews/$encoded');
    return (res['data'] as List?) ?? [];
  }

  Future<Map<String, dynamic>> createReview(String exerciseId, int rating, String comment) async {
    final res = await _request('POST', '/reviews', body: {
      'exerciseId': exerciseId,
      'rating': rating,
      'comment': comment,
    });
    return Map<String, dynamic>.from(res as Map);
  }

  Future<void> markReviewHelpful(String reviewId) async {
    await _request('POST', '/reviews/$reviewId/helpful');
  }

  // ---- REAL-TIME CHAT & COMMUNITY ----
  Future<List<dynamic>> fetchChatMessages(String room) async {
    final res = await _request('GET', '/chat/messages?room=$room&limit=60');
    return (res['messages'] as List?) ?? [];
  }

  Future<Map<String, dynamic>> sendChatMessageRest(Map<String, dynamic> payload) async {
    final res = await _request('POST', '/chat/messages', body: payload);
    return Map<String, dynamic>.from(res as Map);
  }

  Future<void> deleteChatMessage(String id) async {
    await _request('DELETE', '/chat/messages/$id');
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

  Future<void> deletePost(String postId) async {
    await _request('DELETE', '/posts/$postId');
  }

  // ---- HEALTH & SUPPORT ----
  Future<bool> checkHealth() async {
    try {
      final res = await http
          .get(Uri.parse('$baseUrl/health'), headers: {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 6));
      return res.statusCode >= 200 && res.statusCode < 300;
    } catch (_) {
      return false;
    }
  }

  Future<bool> submitSupportMessage({
    required String name,
    required String email,
    required String subject,
    required String message,
  }) async {
    final res = await http
        .post(
          Uri.parse('https://api.web3forms.com/submit'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'access_key': '5d71368d-2672-4f5c-91e1-dbb7cc66c8b3',
            'name': name,
            'email': email,
            'subject': subject,
            'message': message,
          }),
        )
        .timeout(const Duration(seconds: 15));
    return res.statusCode >= 200 && res.statusCode < 300;
  }
}

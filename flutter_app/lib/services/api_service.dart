import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;

class ApiService {
  ApiService._();
  static final ApiService instance = ApiService._();

  // Tests point these at a local stand-in for the server.
  static String baseUrl =
      'https://workout-tracker-backend-wga7.onrender.com/api';
  static String socketUrl = 'https://workout-tracker-backend-wga7.onrender.com';

  String? _token;
  void Function(String newToken)? onTokenRefreshed;

  void setToken(String? token) {
    _token = token;
  }

  String? get token => _token;

  Map<String, String> _headers() => {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        if (_token != null && _token!.isNotEmpty)
          'Authorization': 'Bearer $_token',
      };

  Future<dynamic> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Duration timeout = const Duration(seconds: 20),
    bool allowNotFound = false,
  }) async {
    final uri = Uri.parse('$baseUrl$path');
    final requestToken = _token;
    late http.Response res;

    switch (method) {
      case 'GET':
        res = await http.get(uri, headers: _headers()).timeout(timeout);
        break;
      case 'POST':
        res = await http
            .post(uri,
                headers: _headers(),
                body: body != null ? jsonEncode(body) : null)
            .timeout(timeout);
        break;
      case 'PUT':
        res = await http
            .put(uri,
                headers: _headers(),
                body: body != null ? jsonEncode(body) : null)
            .timeout(timeout);
        break;
      case 'PATCH':
        res = await http
            .patch(uri,
                headers: _headers(),
                body: body != null ? jsonEncode(body) : null)
            .timeout(timeout);
        break;
      case 'DELETE':
        res = await http
            .delete(
              uri,
              headers: _headers(),
              body: body != null ? jsonEncode(body) : null,
            )
            .timeout(timeout);
        break;
      default:
        throw UnsupportedError('Unsupported method $method');
    }

    final renewed = res.headers['x-new-token'];
    if (renewed != null &&
        renewed.isNotEmpty &&
        renewed != _token &&
        requestToken == _token) {
      _token = renewed;
      onTokenRefreshed?.call(renewed);
    }

    if (allowNotFound && res.statusCode == 404) return null;
    final decoded = res.body.isNotEmpty ? jsonDecode(res.body) : {};
    if (res.statusCode >= 200 && res.statusCode < 300) {
      return decoded;
    }
    final msg = decoded is Map
        ? (decoded['message'] ?? 'Request failed (${res.statusCode})')
        : 'Request failed';
    throw Exception(msg.toString());
  }

  // ---- AUTH ----
  Future<Map<String, dynamic>> login(String email, String password) async {
    final res = await _request('POST', '/auth/login',
        body: {'email': email, 'password': password});
    return Map<String, dynamic>.from(res as Map);
  }

  Future<Map<String, dynamic>> register(
      String name, String email, String password) async {
    final res = await _request('POST', '/auth/register',
        body: {'name': name, 'email': email, 'password': password});
    return Map<String, dynamic>.from(res as Map);
  }

  // ---- PROFILE, ONBOARDING, SETTINGS & STREAKS ----
  Future<Map<String, dynamic>> getProfile() async {
    final res = await _request('GET', '/users/profile');
    return Map<String, dynamic>.from(res as Map);
  }

  Future<Map<String, dynamic>> updateProfile(
      Map<String, dynamic> payload) async {
    final res = await _request('PUT', '/users/profile', body: payload);
    return Map<String, dynamic>.from(res as Map);
  }

  Future<String> uploadImageToCloudinary(Uint8List bytes,
      {String filename = 'profile.png'}) async {
    final req = http.MultipartRequest(
      'POST',
      Uri.parse('https://api.cloudinary.com/v1_1/dtqahgnzn/image/upload'),
    )
      ..fields['upload_preset'] = 'workout_tracker'
      ..fields['folder'] = 'profile_pictures'
      ..files
          .add(http.MultipartFile.fromBytes('file', bytes, filename: filename));

    final streamed = await req.send().timeout(const Duration(seconds: 25));
    final bodyText = await streamed.stream.bytesToString();
    final decoded = jsonDecode(bodyText) as Map<String, dynamic>;
    if (streamed.statusCode < 200 || streamed.statusCode >= 300) {
      throw Exception(
          (decoded['error']?['message'] ?? 'Cloudinary upload failed')
              .toString());
    }
    final url = (decoded['secure_url'] ?? decoded['url'] ?? '').toString();
    if (url.isEmpty) throw Exception('No URL returned from Cloudinary');
    return url;
  }

  Future<Map<String, dynamic>> updateProfilePicture(String profileImage) async {
    final res = await _request('PUT', '/users/profile-picture',
        body: {'profileImage': profileImage});
    return Map<String, dynamic>.from(res as Map);
  }

  Future<List<dynamic>> fetchUserActivity() async {
    final res = await _request('GET', '/users/activity');
    if (res is List) return res;
    if (res is Map && res['activity'] is List) return res['activity'] as List;
    return [];
  }

  Future<Map<String, dynamic>> getSettings() async {
    final res = await _request('GET', '/users/settings');
    return Map<String, dynamic>.from(res as Map);
  }

  Future<Map<String, dynamic>> updateSettings(
      Map<String, dynamic> payload) async {
    final res = await _request('PUT', '/users/settings', body: payload);
    return Map<String, dynamic>.from(res as Map);
  }

  Future<Map<String, dynamic>> submitOnboarding(
      Map<String, dynamic> payload) async {
    final res = await _request('POST', '/users/onboarding', body: payload);
    return Map<String, dynamic>.from(res as Map);
  }

  Future<Map<String, dynamic>> recalculateTdee(
      Map<String, dynamic> payload) async {
    final res =
        await _request('POST', '/users/recalculate-tdee', body: payload);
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
    final offset = DateTime.now().timeZoneOffset.inMinutes;
    final res =
        await _request('GET', '/users/streak/status?offsetMinutes=$offset');
    return Map<String, dynamic>.from(res as Map);
  }

  Future<Map<String, dynamic>> checkInStreak(
      Map<String, dynamic> payload) async {
    final res = await _request('POST', '/users/streak/check-in',
        timeout: const Duration(seconds: 8),
        body: {
          ...payload,
          'offsetMinutes': DateTime.now().timeZoneOffset.inMinutes
        });
    return Map<String, dynamic>.from(res as Map);
  }

  // ---- WORKOUTS & PRs ----
  Future<List<dynamic>> fetchWorkouts({int limit = 80}) async {
    final res = await _request('GET', '/workouts?limit=$limit');
    return (res['workouts'] as List?) ?? [];
  }

  /// Every completed workout of the account, a page at a time.
  Future<List<dynamic>> fetchAllWorkouts() => _allPages(
        (page) => '/workouts?limit=200&page=$page',
        (res) => (res['workouts'] as List?) ?? const [],
      );

  /// Reads each page of a list until the server says there is no more. Any
  /// failure throws, so a half-read list is never taken for the whole one.
  Future<List<dynamic>> _allPages(
    String Function(int page) path,
    List<dynamic> Function(Map<String, dynamic> response) rows,
  ) async {
    final all = <dynamic>[];
    for (var page = 1; page <= 200; page++) {
      final res =
          Map<String, dynamic>.from(await _request('GET', path(page)) as Map);
      all.addAll(rows(res));
      final paging = res['pagination'];
      // An older server ignores the request for the whole list and sends only
      // part of it, without saying so. That must never pass for the full list.
      if (paging is! Map) {
        throw StateError('The server did not send the whole list');
      }
      final more = (paging['hasMore'] == true ||
          (paging['pages'] is num && page < (paging['pages'] as num)) ||
          (paging['totalPages'] is num &&
              page < (paging['totalPages'] as num)));
      if (!more) {
        // Something changed while the pages were being read: the list may have
        // gaps or repeats, so it is read again later instead of being trusted.
        final total = paging['total'];
        if (total is num && total != all.length) {
          throw StateError('The list changed while it was being read');
        }
        return all;
      }
    }
    throw StateError('Too many pages to read');
  }

  // ---- DATA THAT HAS NO TABLE OF ITS OWN (settings, water, templates...) ----
  Future<({List<Map<String, dynamic>> items, int serverTime})> fetchUserData(
      {int since = 0}) async {
    final res = Map<String, dynamic>.from(
        await _request('GET', '/user-data?since=$since') as Map);
    return (
      items: [
        for (final raw in (res['items'] as List? ?? const []))
          Map<String, dynamic>.from(raw as Map),
      ],
      serverTime: (res['serverTime'] as num?)?.toInt() ?? 0,
    );
  }

  /// Saves one item. The server keeps the newest change, and answers with the
  /// item it holds, which may be newer than ours.
  Future<Map<String, dynamic>> putUserData(
    String key, {
    Object? value,
    required int updatedAt,
    bool deleted = false,
    String? device,
  }) async {
    final res = await _request(
      'PUT',
      '/user-data/${Uri.encodeComponent(key)}',
      body: {
        if (!deleted) 'value': value,
        'deleted': deleted,
        'updatedAt': updatedAt,
        if (device != null) 'device': device,
      },
    );
    return Map<String, dynamic>.from(res as Map);
  }

  Future<Map<String, dynamic>> createWorkout(
      Map<String, dynamic> payload) async {
    final res = await _request('POST', '/workouts', body: payload);
    return Map<String, dynamic>.from(res as Map);
  }

  Future<Map<String, dynamic>> updateWorkout(
      String id, Map<String, dynamic> payload) async {
    final res = await _request('PUT', '/workouts/$id', body: payload);
    return Map<String, dynamic>.from(res as Map);
  }

  Future<bool> toggleWorkoutVisibility(String id) async {
    final res = await _request('PATCH', '/workouts/$id/visibility');
    return res['isPublic'] == true;
  }

  Future<void> deleteWorkout(String id) async {
    await _request('DELETE', '/workouts/$id', allowNotFound: true);
  }

  Future<List<dynamic>> fetchPRs() async {
    final res = await _request('GET', '/workouts/prs');
    return (res['prs'] as List?) ?? [];
  }

  Future<Map<String, dynamic>> fetchPreviousPerformance(
      String exerciseName) async {
    final encoded = Uri.encodeComponent(exerciseName);
    final res =
        await _request('GET', '/workouts/previous-performance/$encoded');
    return Map<String, dynamic>.from(res as Map);
  }

  Future<List<dynamic>> fetchExerciseProgression(String exerciseName) async {
    final encoded = Uri.encodeComponent(exerciseName);
    final res =
        await _request('GET', '/analytics/exercise-progression/$encoded');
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

  Future<Map<String, dynamic>> updatePlan(
      String id, Map<String, dynamic> payload) async {
    final res = await _request('PUT', '/plans/$id', body: payload);
    return Map<String, dynamic>.from(res as Map);
  }

  Future<Map<String, dynamic>> duplicatePlan(String id) async {
    final res = await _request('POST', '/plans/$id/duplicate');
    return Map<String, dynamic>.from(res as Map);
  }

  Future<void> deletePlan(String id) async {
    await _request('DELETE', '/plans/$id', allowNotFound: true);
  }

  Future<List<dynamic>> fetchWorkoutSplits() async {
    final res = await _request('GET', '/workout-splits');
    return (res['splits'] as List?) ?? (res['data'] as List?) ?? [];
  }

  Future<List<int>> fetchFavoriteSplits() async {
    final res = await _request('GET', '/users/favorites/splits');
    final raw =
        (res['favoriteSplits'] as List?) ?? (res['favorites'] as List?) ?? [];
    return raw
        .map((e) => (e as num?)?.toInt() ?? 0)
        .where((v) => v > 0)
        .toList();
  }

  Future<void> toggleFavoriteSplit(int splitId, bool isFavorite) async {
    if (isFavorite) {
      await _request('POST', '/workout-splits/favorite',
          body: {'splitId': splitId});
    } else {
      await _request('DELETE', '/workout-splits/favorite/$splitId');
    }
  }

  // ---- NUTRITION ----
  Future<List<dynamic>> fetchMeals() async {
    final res = await _request('GET', '/nutrition/meals');
    return (res['data'] as List?) ?? [];
  }

  /// The whole meal history, not only today.
  Future<List<dynamic>> fetchAllMeals() => _allPages(
        (page) => '/nutrition/meals?all=true&limit=500&page=$page',
        (res) => (res['data'] as List?) ?? const [],
      );

  Future<Map<String, dynamic>> createMeal(Map<String, dynamic> payload) async {
    final res = await _request('POST', '/nutrition/meals', body: payload);
    return Map<String, dynamic>.from(res as Map);
  }

  Future<void> deleteMeal(String id) async {
    await _request('DELETE', '/nutrition/meals/$id', allowNotFound: true);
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

  Future<Map<String, dynamic>> lookupFoodNutrition(String query) async {
    final res =
        await _request('POST', '/nutrition/lookup', body: {'query': query});
    return Map<String, dynamic>.from((res['data'] as Map?) ?? res as Map);
  }

  // ---- BODY METRICS ----
  Future<List<dynamic>> fetchBodyMetrics() async {
    final res = await _request('GET', '/body-metrics?limit=50');
    return (res['metrics'] as List?) ?? [];
  }

  /// Every weigh-in of the account, a page at a time.
  Future<List<dynamic>> fetchAllBodyMetrics() => _allPages(
        (page) => '/body-metrics?limit=100&page=$page',
        (res) => (res['metrics'] as List?) ?? const [],
      );

  Future<Map<String, dynamic>> createBodyMetric(
      Map<String, dynamic> payload) async {
    final res = await _request('POST', '/body-metrics', body: payload);
    return Map<String, dynamic>.from(res as Map);
  }

  // ---- ANALYTICS, ACHIEVEMENTS & FITNESS INTELLIGENCE ----
  Future<List<dynamic>> fetchAchievements() async {
    final res = await _request('GET', '/achievements');
    return (res['achievements'] as List?) ?? [];
  }

  Future<Map<String, dynamic>> fetchWeeklyReport(
      {String range = 'week'}) async {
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

  Future<Map<String, dynamic>> createReview(
      String exerciseId, int rating, String comment) async {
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
  Future<Map<String, dynamic>> fetchChatUsers(
      {String? after, String search = ''}) async {
    final query = Uri(queryParameters: {
      if (after != null) 'after': after,
      if (search.isNotEmpty) 'q': search,
    }).query;
    final res = await _request('GET', '/chat/users?$query');
    return Map<String, dynamic>.from(res as Map);
  }

  Future<List<Map<String, dynamic>>> fetchConversations() async {
    final res = await _request('GET', '/chat/conversations');
    return [
      for (final row in ((res as Map)['conversations'] as List? ?? const []))
        if (row is Map) Map<String, dynamic>.from(row)
    ];
  }

  Future<Map<String, dynamic>> fetchChatRooms() async {
    final res = await _request('GET', '/chat/rooms');
    return Map<String, dynamic>.from(res as Map);
  }

  Future<Map<String, dynamic>> fetchChatMessagesPage(
    String room, {
    String? before,
    int limit = 50,
  }) async {
    final params = <String, String>{
      'room': room,
      'limit': '$limit',
      if (before != null && before.isNotEmpty) 'before': before,
    };
    final query = Uri(queryParameters: params).query;
    final res = await _request('GET', '/chat/messages?$query');
    final map = Map<String, dynamic>.from(res as Map);
    return {
      'messages': (map['messages'] as List?) ?? [],
      'hasMore': map['hasMore'] == true,
    };
  }

  Future<List<dynamic>> fetchChatMessages(String room) async {
    final page = await fetchChatMessagesPage(room);
    return (page['messages'] as List?) ?? [];
  }

  Future<Map<String, dynamic>> sendChatMessageRest(
      Map<String, dynamic> payload) async {
    final res = await _request('POST', '/chat/messages', body: payload);
    return Map<String, dynamic>.from(res as Map);
  }

  Future<void> deleteChatMessage(String id) async {
    await _request('DELETE', '/chat/messages/$id');
  }

  // ---- CARDIO & STEP TRACKING ----
  Future<Map<String, dynamic>?> fetchCardioSummary({int days = 14}) async {
    try {
      final res = await _request('GET', '/cardio/summary?days=$days');
      return Map<String, dynamic>.from(res as Map);
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, dynamic>?> upsertDailySteps(
      Map<String, dynamic> payload) async {
    try {
      final res = await _request('POST', '/cardio/steps', body: payload);
      return Map<String, dynamic>.from(res as Map);
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, dynamic>?> createCardioSession(
      Map<String, dynamic> payload) async {
    try {
      final res = await _request('POST', '/cardio/sessions', body: payload);
      return Map<String, dynamic>.from(res as Map);
    } catch (_) {
      return null;
    }
  }

  Future<void> deleteCardioSession(String id) async {
    try {
      await _request('DELETE', '/cardio/sessions/$id');
    } catch (_) {}
  }

  Future<List<dynamic>> fetchPosts() async {
    final res = await _request('GET', '/posts?limit=40');
    return (res['posts'] as List?) ?? [];
  }

  Future<Map<String, dynamic>> createPost(
      String content, String category) async {
    final res = await _request('POST', '/posts',
        body: {'content': content, 'category': category});
    return Map<String, dynamic>.from(res as Map);
  }

  Future<Map<String, dynamic>> togglePostLike(String postId) async {
    final res = await _request('POST', '/posts/$postId/like');
    return Map<String, dynamic>.from(res as Map);
  }

  Future<Map<String, dynamic>> commentOnPost(
      String postId, String content) async {
    final res = await _request('POST', '/posts/$postId/comment',
        body: {'content': content});
    return Map<String, dynamic>.from(res as Map);
  }

  Future<void> deletePost(String postId) async {
    await _request('DELETE', '/posts/$postId');
  }

  // ---- PUSH NOTIFICATIONS (USER-SCOPED FCM) ----
  Future<Map<String, dynamic>?> fetchNotificationStatus() async {
    try {
      final res = await _request('GET', '/notifications/status');
      return Map<String, dynamic>.from(res as Map);
    } catch (_) {
      return null;
    }
  }

  Future<bool> registerFcmToken({
    required String token,
    required String platform,
    String? deviceId,
    String? deviceName,
    String? appVersion,
  }) async {
    try {
      final res = await _request('POST', '/notifications/tokens', body: {
        'token': token,
        'platform': platform,
        if (deviceId != null && deviceId.isNotEmpty) 'deviceId': deviceId,
        if (deviceName != null && deviceName.isNotEmpty)
          'deviceName': deviceName,
        if (appVersion != null && appVersion.isNotEmpty)
          'appVersion': appVersion,
      });
      return res is Map && res['success'] == true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> unregisterFcmToken({required String token}) async {
    try {
      final res = await _request(
        'DELETE',
        '/notifications/tokens',
        body: {'token': token},
        timeout: const Duration(seconds: 5),
      );
      return res is Map && res['success'] == true;
    } catch (_) {
      return false;
    }
  }

  Future<Map<String, dynamic>> sendTestPushNotification() async {
    final uri = Uri.parse('$baseUrl/notifications/test');
    final res = await http
        .post(uri, headers: _headers())
        .timeout(const Duration(seconds: 15));
    final decoded = res.body.isNotEmpty
        ? Map<String, dynamic>.from(jsonDecode(res.body) as Map)
        : <String, dynamic>{};
    return {
      'statusCode': res.statusCode,
      ...decoded,
    };
  }

  // ---- ACCOUNT DELETION & MODERATION (STORE COMPLIANCE) ----
  Future<void> deleteAccount(String password) async {
    await _request(
      'DELETE',
      '/users/account',
      body: {'password': password},
      timeout: const Duration(seconds: 25),
    );
  }

  Future<void> reportModerationContent({
    required String targetType,
    required String targetId,
    String? targetUserId,
    required String reason,
    String details = '',
  }) async {
    await _request(
      'POST',
      '/users/moderation/report',
      body: {
        'targetType': targetType,
        'targetId': targetId,
        if (targetUserId != null && targetUserId.isNotEmpty)
          'targetUserId': targetUserId,
        'reason': reason,
        if (details.isNotEmpty) 'details': details,
      },
    );
  }

  Future<List<String>> fetchBlockedUsers() async {
    final res = await _request('GET', '/users/moderation/blocked');
    final raw =
        (res is Map ? res['blockedUserIds'] : null) as List? ?? const [];
    return raw.map((e) => e.toString()).where((id) => id.isNotEmpty).toList();
  }

  Future<List<String>> blockUser(String userId) async {
    final res = await _request(
      'POST',
      '/users/moderation/block',
      body: {'userId': userId},
    );
    final raw =
        (res is Map ? res['blockedUserIds'] : null) as List? ?? const [];
    return raw.map((e) => e.toString()).where((id) => id.isNotEmpty).toList();
  }

  Future<List<String>> unblockUser(String userId) async {
    final res = await _request('DELETE', '/users/moderation/block/$userId');
    final raw =
        (res is Map ? res['blockedUserIds'] : null) as List? ?? const [];
    return raw.map((e) => e.toString()).where((id) => id.isNotEmpty).toList();
  }

  // ---- HEALTH & SUPPORT ----
  Future<bool> checkHealth() async {
    try {
      final res = await http.get(Uri.parse('$baseUrl/health'), headers: {
        'Accept': 'application/json'
      }).timeout(const Duration(seconds: 6));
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

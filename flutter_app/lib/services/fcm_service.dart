import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

import '../models/app_models.dart';
import 'hydration_reminders.dart';
import 'workout_reminders.dart';
import 'workout_platform.dart';

enum RestAlertStatus { exact, delayed, unavailable }

enum RestCue { voice, tone, off }

enum FcmStatus {
  uninitialized,
  notConfigured,
  unsupportedPlatform,
  permissionRequired,
  permissionDenied,
  disabledByPreferences,
  registering,
  active,
  error,
}

enum NotificationDestination {
  home,
  workoutDetails,
  achievements,
  streakLogs,
  cardio,
  chats,
  nutrition,
}

class NotificationRouteTarget {
  final NotificationDestination destination;
  final String type;
  final String? workoutId;
  final String? clientLocalId;
  final String? eventKey;

  const NotificationRouteTarget({
    required this.destination,
    this.type = 'general',
    this.workoutId,
    this.clientLocalId,
    this.eventKey,
  });

  Map<String, String> toPayloadMap() => {
        'route': destinationName,
        'type': type,
        if (workoutId != null && workoutId!.isNotEmpty) 'workoutId': workoutId!,
        if (clientLocalId != null && clientLocalId!.isNotEmpty)
          'clientLocalId': clientLocalId!,
        if (eventKey != null && eventKey!.isNotEmpty) 'eventKey': eventKey!,
      };

  String toPayloadJson() => jsonEncode(toPayloadMap());

  String get destinationName {
    switch (destination) {
      case NotificationDestination.workoutDetails:
        return 'workout_details';
      case NotificationDestination.achievements:
        return 'achievements';
      case NotificationDestination.streakLogs:
        return 'streak_logs';
      case NotificationDestination.cardio:
        return 'cardio';
      case NotificationDestination.chats:
        return 'chats';
      case NotificationDestination.nutrition:
        return 'nutrition';
      case NotificationDestination.home:
        return 'home';
    }
  }
}

class NotificationPayloadParser {
  NotificationPayloadParser._();

  static String? _cleanSafeId(dynamic raw, {int maxLength = 128}) {
    if (raw == null) return null;
    final val = raw.toString().trim();
    if (val.isEmpty || val.length > maxLength) return null;
    if (!RegExp(r'^[A-Za-z0-9_.:-]+$').hasMatch(val)) return null;
    return val;
  }

  /// Validate and parse raw FCM `data` map into a safe internal destination.
  /// Returns null when payload contains no recognized GRIND-X route metadata.
  static NotificationRouteTarget? parseDataMap(
    Map<String, dynamic> data, {
    String? fallbackMessageId,
  }) {
    if (data.isEmpty) return null;

    final rawRoute = (data['route'] ?? '').toString().trim().toLowerCase();
    final rawType = (data['type'] ?? data['eventType'] ?? 'general')
        .toString()
        .trim()
        .toLowerCase();
    final safeWorkoutId = _cleanSafeId(data['workoutId']);
    final safeClientLocalId = _cleanSafeId(data['clientLocalId']);
    final eventKey = _cleanSafeId(
      fallbackMessageId ??
          data['dedupKey'] ??
          '${rawRoute}_${rawType}_${safeWorkoutId ?? safeClientLocalId ?? ''}',
    );

    NotificationDestination? dest;
    switch (rawRoute) {
      case 'workout_details':
        dest = NotificationDestination.workoutDetails;
        break;
      case 'achievements':
        dest = NotificationDestination.achievements;
        break;
      case 'streak_logs':
        dest = NotificationDestination.streakLogs;
        break;
      case 'cardio':
        dest = NotificationDestination.cardio;
        break;
      case 'chats':
        dest = NotificationDestination.chats;
        break;
      case 'nutrition':
        dest = NotificationDestination.nutrition;
        break;
      case 'home':
        dest = NotificationDestination.home;
        break;
    }

    if (dest == null) {
      switch (rawType) {
        case 'workout_completed':
          dest = NotificationDestination.workoutDetails;
          break;
        case 'achievement_unlocked':
          dest = NotificationDestination.achievements;
          break;
        case 'streak_milestone':
          dest = NotificationDestination.streakLogs;
          break;
        case 'cardio_milestone':
          dest = NotificationDestination.cardio;
          break;
        case 'test_push':
          dest = NotificationDestination.home;
          break;
        default:
          return null;
      }
    }

    return NotificationRouteTarget(
      destination: dest,
      type: rawType,
      workoutId: safeWorkoutId,
      clientLocalId: safeClientLocalId,
      eventKey: eventKey,
    );
  }

  static NotificationRouteTarget? parseJsonString(String? rawJson) {
    if (rawJson == null || rawJson.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is Map<String, dynamic>) {
        return parseDataMap(decoded);
      }
      if (decoded is Map) {
        return parseDataMap(Map<String, dynamic>.from(decoded));
      }
    } catch (_) {}
    return null;
  }
}

class NotificationDeduplicator {
  final int maxEntries;
  final List<String> _orderedKeys = <String>[];
  final Set<String> _keySet = <String>{};

  NotificationDeduplicator({this.maxEntries = 64});

  /// Returns `true` if [key] has not been seen yet, recording it cleanly.
  bool markIfUnseen(String? key) {
    final normalized = key?.trim() ?? '';
    if (normalized.isEmpty) return true;
    if (_keySet.contains(normalized)) return false;

    _keySet.add(normalized);
    _orderedKeys.add(normalized);
    while (_orderedKeys.length > maxEntries) {
      final evicted = _orderedKeys.removeAt(0);
      _keySet.remove(evicted);
    }
    return true;
  }

  void clear() {
    _orderedKeys.clear();
    _keySet.clear();
  }
}

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // FCM automatically renders `notification` payloads in background/terminated states on Android/iOS.
  // Avoid displaying a duplicate local notification banner from the background isolate.
  await FcmService.ensureFirebaseInitializedForBackground();
}

class FcmService {
  FcmService._();
  static final FcmService instance = FcmService._();

  static const String androidChannelId = 'grindx_training_updates';
  static const String androidChannelName = 'GRIND-X Training & Milestones';
  static const String androidChannelDescription =
      'Workout completions, unlocked achievements, streak milestones, and training updates';

  static const String _prefDeviceIdKey = 'fcm_install_device_id';
  static const String _prefLastTokenKey = 'fcm_last_registered_token';
  static const String _prefLastUserKey = 'fcm_last_registered_user_id';

  static const String _defineApiKey =
      String.fromEnvironment('FIREBASE_API_KEY');
  static const String _defineAppId = String.fromEnvironment('FIREBASE_APP_ID');
  static const String _defineSenderId =
      String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID');
  static const String _defineProjectId =
      String.fromEnvironment('FIREBASE_PROJECT_ID');
  static const String _defineIosBundleId =
      String.fromEnvironment('FIREBASE_IOS_BUNDLE_ID');
  static const String _defineAndroidClientId =
      String.fromEnvironment('FIREBASE_ANDROID_CLIENT_ID');
  static const String _defineIosClientId =
      String.fromEnvironment('FIREBASE_IOS_CLIENT_ID');

  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();
  final NotificationDeduplicator _foregroundDeduper =
      NotificationDeduplicator(maxEntries: 64);
  final NotificationDeduplicator _tapDeduper =
      NotificationDeduplicator(maxEntries: 32);

  FcmStatus _status = FcmStatus.uninitialized;
  String? _statusDetail;
  String? _currentToken;
  String? _deviceId;
  bool _firebaseReady = false;
  bool _initialized = false;
  bool _pushAllowedByPreferences = true;

  StreamSubscription<RemoteMessage>? _onMessageSub;
  StreamSubscription<RemoteMessage>? _onOpenedAppSub;
  StreamSubscription<String>? _onTokenRefreshSub;

  VoidCallback? onStatusChanged;
  ValueChanged<TrainingNotificationRecord>? onNotificationReceived;
  void Function(NotificationRouteTarget target)? onNotificationTapped;
  Future<void> Function(String token)? onTokenRefreshForSync;

  FcmStatus get status => _status;
  String? get statusDetail => _statusDetail;
  String? get currentToken => _currentToken;
  String? get deviceId => _deviceId;
  bool get isFirebaseConfigured => _firebaseReady;

  String? get maskedTokenPreview {
    final t = _currentToken;
    if (t == null || t.length < 12) return null;
    return '${t.substring(0, 6)}...${t.substring(t.length - 6)}';
  }

  static bool get isSupportedMobilePlatform {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }

  String get platformName {
    if (kIsWeb) return 'web';
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return 'android';
      case TargetPlatform.iOS:
        return 'ios';
      default:
        return 'unknown';
    }
  }

  static FirebaseOptions? _dartDefineFirebaseOptions() {
    if (_defineApiKey.isEmpty ||
        _defineAppId.isEmpty ||
        _defineSenderId.isEmpty ||
        _defineProjectId.isEmpty) {
      return null;
    }
    return FirebaseOptions(
      apiKey: _defineApiKey,
      appId: _defineAppId,
      messagingSenderId: _defineSenderId,
      projectId: _defineProjectId,
      iosBundleId: _defineIosBundleId.isEmpty ? null : _defineIosBundleId,
      androidClientId:
          _defineAndroidClientId.isEmpty ? null : _defineAndroidClientId,
      iosClientId: _defineIosClientId.isEmpty ? null : _defineIosClientId,
    );
  }

  static Future<bool> ensureFirebaseInitializedForBackground() async {
    if (!isSupportedMobilePlatform) return false;
    try {
      if (Firebase.apps.isNotEmpty) return true;
      final defineOptions = _dartDefineFirebaseOptions();
      if (defineOptions != null) {
        await Firebase.initializeApp(options: defineOptions);
      } else {
        await Firebase.initializeApp();
      }
      return Firebase.apps.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  void _setStatus(FcmStatus next, {String? detail}) {
    final changed = _status != next || _statusDetail != detail;
    _status = next;
    _statusDetail = detail;
    if (changed) {
      onStatusChanged?.call();
    }
  }

  Future<String> _ensureDeviceId() async {
    if (_deviceId != null && _deviceId!.isNotEmpty) return _deviceId!;
    final prefs = await SharedPreferences.getInstance();
    var existing = prefs.getString(_prefDeviceIdKey);
    if (existing == null || existing.isEmpty) {
      final rnd = math.Random.secure();
      final hex = List.generate(
          12, (_) => rnd.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
      existing = 'grindx-$platformName-$hex';
      await prefs.setString(_prefDeviceIdKey, existing);
    }
    _deviceId = existing;
    return existing;
  }

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;

    if (!isSupportedMobilePlatform) {
      _setStatus(
        FcmStatus.unsupportedPlatform,
        detail: 'Push notifications run on Android and iOS mobile builds.',
      );
      return;
    }

    try {
      await _ensureDeviceId();
    } catch (_) {}

    final prefs = await SharedPreferences.getInstance();
    _currentToken = prefs.getString(_prefLastTokenKey);

    final firebaseOk = await ensureFirebaseInitializedForBackground();
    if (!firebaseOk) {
      _firebaseReady = false;
      try {
        await _ensureLocalNotifications();
        await _checkLocalLaunchNotification();
      } catch (_) {}
      _setStatus(
        FcmStatus.notConfigured,
        detail:
            'Firebase client config (google-services.json / GoogleService-Info.plist) is not bundled yet.',
      );
      return;
    }

    _firebaseReady = true;

    try {
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
      await _ensureLocalNotifications();
      await _wireMessagingStreams();
      await _checkLaunchNotification();

      final settings =
          await FirebaseMessaging.instance.getNotificationSettings();
      if (settings.authorizationStatus == AuthorizationStatus.denied) {
        _setStatus(
          FcmStatus.permissionDenied,
          detail: 'Notification permission is denied in device settings.',
        );
      } else if (settings.authorizationStatus ==
              AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional) {
        _setStatus(FcmStatus.permissionRequired,
            detail: 'Ready to sync device token on sign-in.');
      } else {
        _setStatus(
          FcmStatus.permissionRequired,
          detail:
              'Allow notification access to receive workout and achievement alerts.',
        );
      }
    } catch (e) {
      _setStatus(
        FcmStatus.error,
        detail: 'Push setup encountered an error: ${e.toString()}',
      );
    }
  }

  /// Chat room currently on screen; its messages don't raise notifications.
  String? activeChatRoom;

  static const String socialChannelId = 'grindx_messages';
  static const String socialChannelName = 'Messages & community';

  /// Shows a chat/community notification on this device. Used for messages
  /// that arrive over the live connection; when remote push is active the
  /// server delivers these instead, so this is skipped to avoid duplicates.
  Future<void> showSocialNotification({
    required String title,
    required String body,
    required String room,
    String? dedupKey,
  }) async {
    if (!isSupportedMobilePlatform || !_pushAllowedByPreferences) return;
    if (room == activeChatRoom) return;
    if (_status == FcmStatus.active) return;
    final key = dedupKey ?? '$room|$title|$body';
    if (!_foregroundDeduper.markIfUnseen(key)) return;
    try {
      await _ensureLocalNotifications();
      await _localNotifications.show(
        key.hashCode & 0x7fffffff,
        title,
        body,
        NotificationDetails(
          android: AndroidNotificationDetails(
            socialChannelId,
            socialChannelName,
            channelDescription: 'Private chats, channels and community posts',
            importance: Importance.high,
            priority: Priority.high,
            icon: '@drawable/ic_stat_grindx',
            tag: room,
            category: AndroidNotificationCategory.message,
          ),
          iOS: DarwinNotificationDetails(threadIdentifier: room),
        ),
        payload: const NotificationRouteTarget(
          destination: NotificationDestination.chats,
          type: 'chat',
        ).toPayloadJson(),
      );
    } catch (error) {
      debugPrint('Chat notification failed: $error');
    }
  }

  Future<void> showHydrationPermissionPrompt() async {
    await _ensureLocalNotifications();
    if (defaultTargetPlatform == TargetPlatform.android) {
      await _localNotifications
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
    } else {
      await _localNotifications
          .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin>()
          ?.requestPermissions(alert: true, sound: true, badge: true);
    }
  }

  Future<void> applyHydrationReminders({
    required bool enabled,
    required bool goalMetToday,
    required int targetMl,
    bool requestPermission = false,
  }) async {
    if (!isSupportedMobilePlatform) return;
    await _ensureLocalNotifications();
    if (!enabled) {
      await HydrationReminderScheduler.cancelAll(_localNotifications);
      return;
    }
    if (requestPermission) await showHydrationPermissionPrompt();
    await HydrationReminderScheduler.apply(
      _localNotifications,
      goalMetToday: goalMetToday,
      targetMl: targetMl,
      payload: const NotificationRouteTarget(
        destination: NotificationDestination.nutrition,
        type: 'hydration',
      ).toPayloadJson(),
    );
  }

  static const _restAlertId = 1941453200;
  static const _restWarningId = 1941453201;
  Future<void> _restAlertWrites = Future.value();
  int _restAlertRevision = 0;
  bool _askedRestPermissions = false;
  Object? _restAlertOwner;

  Future<RestAlertStatus> updateRestAlert(DateTime? deadline,
      {Object? owner, RestCue cue = RestCue.tone}) {
    if (!isSupportedMobilePlatform) {
      return Future.value(RestAlertStatus.unavailable);
    }
    if (deadline == null &&
        owner != null &&
        !identical(owner, _restAlertOwner)) {
      return Future.value(RestAlertStatus.unavailable);
    }
    _restAlertOwner = deadline == null ? null : owner;
    final revision = ++_restAlertRevision;
    final job = _restAlertWrites.then((_) async {
      if (revision != _restAlertRevision) return RestAlertStatus.unavailable;
      final isAndroid = defaultTargetPlatform == TargetPlatform.android;
      if (isAndroid) await WorkoutPlatform.invoke<bool>('restVoice');
      await _ensureLocalNotifications();
      await _localNotifications.cancel(_restWarningId);
      await _localNotifications.cancel(_restAlertId);
      if (deadline == null || revision != _restAlertRevision) {
        return RestAlertStatus.unavailable;
      }
      final android = _localNotifications.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      final ios = _localNotifications.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();
      if (!_askedRestPermissions) {
        _askedRestPermissions = true;
        if (android != null) {
          await android.requestNotificationsPermission();
          if (await android.areNotificationsEnabled() == true &&
              await android.canScheduleExactNotifications() == false) {
            await android.requestExactAlarmsPermission();
          }
        }
      }
      if (android != null && await android.areNotificationsEnabled() == false ||
          ios != null &&
              await ios.requestPermissions(alert: true, sound: true) == false) {
        return RestAlertStatus.unavailable;
      }
      var exact = await android?.canScheduleExactNotifications() ?? true;
      if (revision != _restAlertRevision || !deadline.isAfter(DateTime.now())) {
        return RestAlertStatus.unavailable;
      }
      Future<void> schedule(AndroidScheduleMode mode) async {
        final useNativeVoice = cue == RestCue.voice &&
            isAndroid &&
            mode == AndroidScheduleMode.exactAllowWhileIdle &&
            (await WorkoutPlatform.invoke<bool>(
                    'restVoice', deadline.millisecondsSinceEpoch) ??
                false);
        Future<void> alert(DateTime at, {required bool warning}) async {
          final voice = cue == RestCue.voice;
          final sound =
              warning ? 'rest_countdown_voice' : 'rest_complete_voice';
          final channel = switch (cue) {
            RestCue.voice => useNativeVoice
                ? 'grindx_rest_voice_vibration'
                : 'grindx_${sound}_v1',
            RestCue.tone => 'grindx_rest_timer',
            RestCue.off => 'grindx_rest_silent',
          };
          await _localNotifications.zonedSchedule(
            warning ? _restWarningId : _restAlertId,
            warning ? '10 seconds left' : 'Rest complete',
            warning
                ? 'Get ready for your next set.'
                : 'You’re ready for your next set.',
            tz.TZDateTime.from(at, WorkoutReminderScheduler.utc),
            NotificationDetails(
              android: AndroidNotificationDetails(
                channel,
                warning ? 'Rest countdown' : 'Rest timer',
                importance:
                    warning ? Importance.defaultImportance : Importance.high,
                priority: Priority.high,
                icon: '@drawable/ic_stat_grindx',
                playSound: cue != RestCue.off && !useNativeVoice,
                enableVibration: !warning && cue != RestCue.off,
                sound: voice && !useNativeVoice
                    ? RawResourceAndroidNotificationSound(sound)
                    : null,
              ),
              iOS: DarwinNotificationDetails(
                sound: voice ? '$sound.wav' : null,
                presentSound: cue != RestCue.off,
                presentBanner: !warning,
              ),
            ),
            androidScheduleMode: mode,
          );
        }

        await alert(deadline, warning: false);
        final warning = deadline.subtract(const Duration(seconds: 10));
        if (cue == RestCue.voice &&
            !useNativeVoice &&
            mode != AndroidScheduleMode.inexactAllowWhileIdle &&
            warning.isAfter(DateTime.now()) &&
            revision == _restAlertRevision) {
          await alert(warning, warning: true);
        }
      }

      if (exact) {
        try {
          await schedule(AndroidScheduleMode.exactAllowWhileIdle);
          return RestAlertStatus.exact;
        } on PlatformException catch (error) {
          if (error.code != 'exact_alarms_not_permitted') rethrow;
          if (isAndroid) await WorkoutPlatform.invoke<bool>('restVoice');
          exact = false;
        }
      }
      if (!exact &&
          revision == _restAlertRevision &&
          deadline.isAfter(DateTime.now())) {
        await schedule(AndroidScheduleMode.inexactAllowWhileIdle);
        return RestAlertStatus.delayed;
      }
      return RestAlertStatus.unavailable;
    }).catchError((Object error) {
      debugPrint('GrindX rest alert scheduling failed: ${error.runtimeType}');
      return RestAlertStatus.unavailable;
    });
    _restAlertWrites = job.then((_) {});
    return job;
  }

  Future<void>? _localNotificationsSetup;

  Future<void> applyWorkoutReminderSchedule(WorkoutReminderSchedule schedule,
      {bool requestPermissions = true}) async {
    if (!isSupportedMobilePlatform) {
      if (!schedule.enabled) return;
      throw UnsupportedError('Workout reminders require Android or iOS');
    }
    await _ensureLocalNotifications();
    await WorkoutReminderScheduler.apply(
      _localNotifications,
      schedule,
      payload: const NotificationRouteTarget(
        destination: NotificationDestination.home,
      ).toPayloadJson(),
      requestPermissions: requestPermissions,
    );
  }

  Future<void> _ensureLocalNotifications() async {
    try {
      await (_localNotificationsSetup ??= _setupLocalNotificationsPlugin());
    } catch (_) {
      _localNotificationsSetup = null;
      rethrow;
    }
  }

  Future<void> _setupLocalNotificationsPlugin() async {
    const androidInit =
        AndroidInitializationSettings('@drawable/ic_stat_grindx');
    const darwinInit = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    const initSettings = InitializationSettings(
      android: androidInit,
      iOS: darwinInit,
    );

    await _localNotifications.initialize(
      initSettings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        final target =
            NotificationPayloadParser.parseJsonString(response.payload);
        if (target != null) {
          _dispatchNotificationTap(target);
        }
      },
    );

    if (defaultTargetPlatform == TargetPlatform.android) {
      const channel = AndroidNotificationChannel(
        androidChannelId,
        androidChannelName,
        description: androidChannelDescription,
        importance: Importance.high,
        playSound: true,
        enableVibration: true,
      );
      await _localNotifications
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(channel);
    }
  }

  Future<void> _wireMessagingStreams() async {
    await _onMessageSub?.cancel();
    await _onOpenedAppSub?.cancel();
    await _onTokenRefreshSub?.cancel();

    _onMessageSub =
        FirebaseMessaging.onMessage.listen((RemoteMessage message) async {
      await _handleForegroundMessage(message);
    });

    _onOpenedAppSub =
        FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      _recordNotification(message);
      final target = NotificationPayloadParser.parseDataMap(
        message.data,
        fallbackMessageId: message.messageId,
      );
      if (target != null) {
        _dispatchNotificationTap(target);
      }
    });

    _onTokenRefreshSub = FirebaseMessaging.instance.onTokenRefresh
        .listen((String newToken) async {
      final clean = newToken.trim();
      if (clean.isEmpty) return;
      _currentToken = clean;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefLastTokenKey, clean);
      await onTokenRefreshForSync?.call(clean);
      onStatusChanged?.call();
    });
  }

  Future<void> _checkLaunchNotification() async {
    try {
      final initialMsg = await FirebaseMessaging.instance.getInitialMessage();
      if (initialMsg != null) {
        _recordNotification(initialMsg);
        final target = NotificationPayloadParser.parseDataMap(
          initialMsg.data,
          fallbackMessageId: initialMsg.messageId,
        );
        if (target != null) {
          _dispatchNotificationTap(target);
          return;
        }
      }
    } catch (_) {}
    await _checkLocalLaunchNotification();
  }

  Future<void> _checkLocalLaunchNotification() async {
    final launchDetails =
        await _localNotifications.getNotificationAppLaunchDetails();
    if (launchDetails?.didNotificationLaunchApp != true) return;
    final target = NotificationPayloadParser.parseJsonString(
      launchDetails?.notificationResponse?.payload,
    );
    if (target != null) _dispatchNotificationTap(target);
  }

  void _dispatchNotificationTap(NotificationRouteTarget target) {
    final dedupKey = target.eventKey ?? target.toPayloadJson();
    if (!_tapDeduper.markIfUnseen(dedupKey)) return;
    onNotificationTapped?.call(target);
  }

  void _recordNotification(RemoteMessage message) {
    final title = (message.notification?.title ?? message.data['title'] ?? '')
        .toString()
        .trim();
    final body = (message.notification?.body ?? message.data['body'] ?? '')
        .toString()
        .trim();
    if (title.isEmpty && body.isEmpty) return;
    final timestamp = message.sentTime ?? DateTime.now();
    onNotificationReceived?.call(TrainingNotificationRecord(
      id: message.messageId ??
          message.data['dedupKey']?.toString() ??
          '${timestamp.millisecondsSinceEpoch}-$title-$body',
      title: title.isEmpty ? 'GrindX' : title,
      body: body,
      receivedAt: timestamp,
    ));
  }

  Future<void> _handleForegroundMessage(RemoteMessage message) async {
    if (!_pushAllowedByPreferences) return;
    final room = message.data['room']?.toString();
    if (room != null && room.isNotEmpty && room == activeChatRoom) return;

    final dedupKey = message.messageId ??
        message.data['dedupKey']?.toString() ??
        '${message.notification?.title ?? ''}|${message.data['route'] ?? ''}|${message.data['workoutId'] ?? ''}';
    if (!_foregroundDeduper.markIfUnseen(dedupKey)) {
      return;
    }

    _recordNotification(message);

    // On iOS, native foreground presentation handles banner/sound cleanly via
    // setForegroundNotificationPresentationOptions; skip local notifications to prevent duplicates.
    if (defaultTargetPlatform != TargetPlatform.android) {
      return;
    }

    final notification = message.notification;
    final title =
        (notification?.title ?? message.data['title'] ?? '').toString().trim();
    final body =
        (notification?.body ?? message.data['body'] ?? '').toString().trim();
    if (title.isEmpty && body.isEmpty) return;

    final parsedTarget = NotificationPayloadParser.parseDataMap(
      message.data,
      fallbackMessageId: message.messageId,
    );
    final payloadJson = (parsedTarget ??
            const NotificationRouteTarget(
                destination: NotificationDestination.home))
        .toPayloadJson();

    final notificationId = dedupKey.hashCode & 0x7fffffff;
    const androidDetails = AndroidNotificationDetails(
      androidChannelId,
      androidChannelName,
      channelDescription: androidChannelDescription,
      importance: Importance.high,
      priority: Priority.high,
      icon: '@drawable/ic_stat_grindx',
    );
    const details = NotificationDetails(android: androidDetails);

    await _localNotifications.show(
      notificationId,
      title.isEmpty ? 'GRIND-X' : title,
      body,
      details,
      payload: payloadJson,
    );
  }

  /// Evaluate permissions, fetch the device FCM token, and invoke [registerOnBackend]
  /// only for an authenticated Cloud user who has push notifications enabled.
  Future<bool> syncForAuthenticatedUser({
    required String userId,
    required bool pushEnabled,
    required Future<bool> Function({
      required String token,
      required String platform,
      required String deviceId,
    }) registerOnBackend,
    bool requestPermissionIfNeeded = false,
  }) async {
    _pushAllowedByPreferences = pushEnabled;
    if (!_initialized) {
      await initialize();
    }

    if (!isSupportedMobilePlatform) {
      _setStatus(
        FcmStatus.unsupportedPlatform,
        detail: 'Push notifications require Android or iOS.',
      );
      return false;
    }
    if (!_firebaseReady) {
      _setStatus(
        FcmStatus.notConfigured,
        detail:
            'Firebase client config (google-services.json / GoogleService-Info.plist) is not bundled yet.',
      );
      return false;
    }

    if (!pushEnabled) {
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        unawaited(
          FirebaseMessaging.instance
              .setForegroundNotificationPresentationOptions(
            alert: false,
            badge: false,
            sound: false,
          ),
        );
      }
      _setStatus(
        FcmStatus.disabledByPreferences,
        detail: 'Push notifications are paused in your preferences.',
      );
      return false;
    }

    var settings = await FirebaseMessaging.instance.getNotificationSettings();
    if (requestPermissionIfNeeded &&
        settings.authorizationStatus != AuthorizationStatus.authorized &&
        settings.authorizationStatus != AuthorizationStatus.provisional) {
      if (defaultTargetPlatform == TargetPlatform.android) {
        final androidImpl =
            _localNotifications.resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin>();
        await androidImpl?.requestNotificationsPermission();
      }
      settings = await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
    }

    final status = settings.authorizationStatus;
    if (status == AuthorizationStatus.denied) {
      _setStatus(
        FcmStatus.permissionDenied,
        detail:
            'Notifications blocked at OS level. Enable them in App Settings.',
      );
      return false;
    }
    if (status != AuthorizationStatus.authorized &&
        status != AuthorizationStatus.provisional) {
      _setStatus(
        FcmStatus.permissionRequired,
        detail:
            'Tap "Allow Notifications" to enable push alerts on this device.',
      );
      return false;
    }

    if (defaultTargetPlatform == TargetPlatform.iOS) {
      await FirebaseMessaging.instance
          .setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );
    }

    _setStatus(FcmStatus.registering, detail: 'Syncing FCM device token...');

    try {
      // Wait briefly for APNs token on iOS if newly authorized.
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        await FirebaseMessaging.instance.getAPNSToken();
      }
      final token = await FirebaseMessaging.instance.getToken();
      if (token == null || token.trim().isEmpty) {
        _setStatus(
          FcmStatus.error,
          detail:
              'FCM token not available yet (APNs or Google Play Services pending).',
        );
        return false;
      }

      final cleanToken = token.trim();
      _currentToken = cleanToken;
      final devId = await _ensureDeviceId();

      final registered = await registerOnBackend(
        token: cleanToken,
        platform: platformName,
        deviceId: devId,
      );

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefLastTokenKey, cleanToken);
      if (registered) {
        await prefs.setString(_prefLastUserKey, userId);
        _setStatus(
          FcmStatus.active,
          detail: 'Device registered for user-scoped alerts.',
        );
      } else {
        _setStatus(
          FcmStatus.error,
          detail: 'Token ready locally; backend sync will retry when online.',
        );
      }
      return registered;
    } catch (e) {
      _setStatus(
        FcmStatus.error,
        detail: 'Unable to fetch FCM token: ${e.toString()}',
      );
      return false;
    }
  }

  Future<String?> getKnownToken() async {
    if (_currentToken != null && _currentToken!.isNotEmpty) {
      return _currentToken;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final stored = prefs.getString(_prefLastTokenKey);
      if (stored != null && stored.isNotEmpty) {
        _currentToken = stored;
        return stored;
      }
    } catch (_) {}
    if (!_firebaseReady || !isSupportedMobilePlatform) return null;
    try {
      final fresh = await FirebaseMessaging.instance.getToken();
      if (fresh != null && fresh.trim().isNotEmpty) {
        _currentToken = fresh.trim();
        return _currentToken;
      }
    } catch (_) {}
    return null;
  }

  Future<void> markPreferencesPaused() async {
    _pushAllowedByPreferences = false;
    if (_firebaseReady && defaultTargetPlatform == TargetPlatform.iOS) {
      try {
        await FirebaseMessaging.instance
            .setForegroundNotificationPresentationOptions(
          alert: false,
          badge: false,
          sound: false,
        );
      } catch (_) {}
    }
    if (_firebaseReady && isSupportedMobilePlatform) {
      _setStatus(
        FcmStatus.disabledByPreferences,
        detail: 'Push notifications are paused in your preferences.',
      );
    }
  }

  Future<void> clearAccountRegistrationState() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefLastUserKey);
    _foregroundDeduper.clear();
    _tapDeduper.clear();
    if (_firebaseReady && defaultTargetPlatform == TargetPlatform.iOS) {
      try {
        await FirebaseMessaging.instance
            .setForegroundNotificationPresentationOptions(
          alert: false,
          badge: false,
          sound: false,
        );
      } catch (_) {}
    }
    if (_firebaseReady && isSupportedMobilePlatform) {
      _setStatus(
        FcmStatus.permissionRequired,
        detail: 'Sign in to register for push alerts.',
      );
    }
  }

  Future<bool> openSystemNotificationSettings() async {
    try {
      return await openAppSettings();
    } catch (_) {
      return false;
    }
  }

  Future<void> dispose() async {
    await _onMessageSub?.cancel();
    await _onOpenedAppSub?.cancel();
    await _onTokenRefreshSub?.cancel();
    _onMessageSub = null;
    _onOpenedAppSub = null;
    _onTokenRefreshSub = null;
  }
}

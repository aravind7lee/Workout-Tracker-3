class UserProfile {
  final String id;
  final String name;
  final String email;
  final bool isOfflineGuest;
  final String? profileImage;
  final int currentStreak;
  final int longestStreak;
  final int totalCheckIns;
  final String phone;
  final String location;
  final bool onboardingCompleted;
  final String goal;
  final String activityLevel;
  final String experienceLevel;
  final int trainingFrequency;
  final int? age;
  final String gender;
  final double? heightCm;
  final double? currentWeightKg;
  final double? targetWeightKg;
  final double? bodyFatPercentage;
  final List<int> favoriteSplitIds;
  final DateTime? lastStreakCheckIn;
  final DateTime? createdAt;

  const UserProfile({
    required this.id,
    required this.name,
    required this.email,
    this.isOfflineGuest = false,
    this.profileImage,
    this.currentStreak = 0,
    this.longestStreak = 0,
    this.totalCheckIns = 0,
    this.phone = '',
    this.location = '',
    this.onboardingCompleted = false,
    this.goal = 'maintenance',
    this.activityLevel = 'moderate',
    this.experienceLevel = 'intermediate',
    this.trainingFrequency = 4,
    this.age,
    this.gender = 'male',
    this.heightCm,
    this.currentWeightKg,
    this.targetWeightKg,
    this.bodyFatPercentage,
    this.favoriteSplitIds = const [],
    this.lastStreakCheckIn,
    this.createdAt,
  });

  UserProfile copyWith({
    String? id,
    String? name,
    String? email,
    bool? isOfflineGuest,
    String? profileImage,
    bool clearProfileImage = false,
    int? currentStreak,
    int? longestStreak,
    int? totalCheckIns,
    String? phone,
    String? location,
    bool? onboardingCompleted,
    String? goal,
    String? activityLevel,
    String? experienceLevel,
    int? trainingFrequency,
    int? age,
    String? gender,
    double? heightCm,
    double? currentWeightKg,
    double? targetWeightKg,
    double? bodyFatPercentage,
    List<int>? favoriteSplitIds,
    DateTime? lastStreakCheckIn,
    DateTime? createdAt,
  }) {
    return UserProfile(
      id: id ?? this.id,
      name: name ?? this.name,
      email: email ?? this.email,
      isOfflineGuest: isOfflineGuest ?? this.isOfflineGuest,
      profileImage:
          clearProfileImage ? null : (profileImage ?? this.profileImage),
      currentStreak: currentStreak ?? this.currentStreak,
      longestStreak: longestStreak ?? this.longestStreak,
      totalCheckIns: totalCheckIns ?? this.totalCheckIns,
      phone: phone ?? this.phone,
      location: location ?? this.location,
      onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
      goal: goal ?? this.goal,
      activityLevel: activityLevel ?? this.activityLevel,
      experienceLevel: experienceLevel ?? this.experienceLevel,
      trainingFrequency: trainingFrequency ?? this.trainingFrequency,
      age: age ?? this.age,
      gender: gender ?? this.gender,
      heightCm: heightCm ?? this.heightCm,
      currentWeightKg: currentWeightKg ?? this.currentWeightKg,
      targetWeightKg: targetWeightKg ?? this.targetWeightKg,
      bodyFatPercentage: bodyFatPercentage ?? this.bodyFatPercentage,
      favoriteSplitIds: favoriteSplitIds ?? this.favoriteSplitIds,
      lastStreakCheckIn: lastStreakCheckIn ?? this.lastStreakCheckIn,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  factory UserProfile.offlineGuest({String name = 'Gym Athlete'}) {
    return UserProfile(
      id: 'offline-guest',
      name: name,
      email: 'offline@grindx.local',
      isOfflineGuest: true,
    );
  }

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    final goalsMap = json['fitnessGoals'] is Map
        ? Map<String, dynamic>.from(json['fitnessGoals'] as Map)
        : <String, dynamic>{};
    final metricsMap = json['metrics'] is Map
        ? Map<String, dynamic>.from(json['metrics'] as Map)
        : <String, dynamic>{};
    final favRaw = json['favoriteWorkoutSplits'] ?? json['favoriteSplitIds'];
    final favIds = favRaw is List
        ? favRaw
            .map((e) => (e as num?)?.toInt() ?? int.tryParse(e.toString()) ?? 0)
            .where((v) => v > 0)
            .toList()
        : <int>[];

    return UserProfile(
      id: (json['id'] ?? json['_id'] ?? 'offline-guest').toString(),
      name: (json['name'] ?? 'GrindX Athlete').toString(),
      email: (json['email'] ?? 'offline@grindx.local').toString(),
      isOfflineGuest: json['isOfflineGuest'] == true,
      profileImage: json['profileImage']?.toString(),
      currentStreak: (json['currentStreak'] as num?)?.toInt() ?? 0,
      longestStreak: (json['longestStreak'] as num?)?.toInt() ?? 0,
      totalCheckIns: (json['totalCheckIns'] as num?)?.toInt() ?? 0,
      phone: (json['phone'] ?? '').toString(),
      location: (json['location'] ?? '').toString(),
      onboardingCompleted: json['onboardingCompleted'] == true,
      goal: (goalsMap['goal'] ?? json['goal'] ?? 'maintenance').toString(),
      activityLevel:
          (goalsMap['activityLevel'] ?? json['activityLevel'] ?? 'moderate')
              .toString(),
      experienceLevel: (goalsMap['experienceLevel'] ??
              json['experienceLevel'] ??
              'intermediate')
          .toString(),
      trainingFrequency: (goalsMap['trainingFrequency'] as num?)?.toInt() ??
          (goalsMap['weeklyGoal'] as num?)?.toInt() ??
          (json['trainingFrequency'] as num?)?.toInt() ??
          4,
      age: (metricsMap['age'] as num?)?.toInt() ??
          (json['age'] as num?)?.toInt(),
      gender: (metricsMap['gender'] ?? json['gender'] ?? 'male').toString(),
      heightCm: (metricsMap['height'] as num?)?.toDouble() ??
          (json['heightCm'] as num?)?.toDouble(),
      currentWeightKg: (metricsMap['currentWeight'] as num?)?.toDouble() ??
          (json['currentWeightKg'] as num?)?.toDouble(),
      targetWeightKg: (metricsMap['targetWeight'] as num?)?.toDouble() ??
          (goalsMap['targetWeight'] as num?)?.toDouble() ??
          (json['targetWeightKg'] as num?)?.toDouble(),
      bodyFatPercentage:
          (metricsMap['bodyFatPercentage'] as num?)?.toDouble() ??
              (json['bodyFatPercentage'] as num?)?.toDouble(),
      favoriteSplitIds: favIds,
      lastStreakCheckIn: json['lastStreakCheckIn'] != null
          ? DateTime.tryParse(json['lastStreakCheckIn'].toString())
          : null,
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString())
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'email': email,
        'isOfflineGuest': isOfflineGuest,
        'profileImage': profileImage,
        'currentStreak': currentStreak,
        'longestStreak': longestStreak,
        'totalCheckIns': totalCheckIns,
        'phone': phone,
        'location': location,
        'onboardingCompleted': onboardingCompleted,
        'goal': goal,
        'activityLevel': activityLevel,
        'experienceLevel': experienceLevel,
        'trainingFrequency': trainingFrequency,
        'age': age,
        'gender': gender,
        'heightCm': heightCm,
        'currentWeightKg': currentWeightKg,
        'targetWeightKg': targetWeightKg,
        'bodyFatPercentage': bodyFatPercentage,
        'favoriteSplitIds': favoriteSplitIds,
        'lastStreakCheckIn': lastStreakCheckIn?.toIso8601String(),
        'createdAt': createdAt?.toIso8601String(),
      };
}

class UserSettingsRecord {
  final String units;
  final String timeFormat;
  final String language;
  final String profileVisibility;
  final bool emailNotifications;
  final bool pushNotifications;
  final bool workoutReminders;
  final bool mealReminders;
  final bool achievementAlerts;
  final bool autoSync;
  final int defaultRestSeconds;

  const UserSettingsRecord({
    this.units = 'metric',
    this.timeFormat = '12h',
    this.language = 'en',
    this.profileVisibility = 'public',
    this.emailNotifications = true,
    this.pushNotifications = true,
    this.workoutReminders = true,
    this.mealReminders = false,
    this.achievementAlerts = true,
    this.autoSync = true,
    this.defaultRestSeconds = 60,
  });

  UserSettingsRecord copyWith({
    String? units,
    String? timeFormat,
    String? language,
    String? profileVisibility,
    bool? emailNotifications,
    bool? pushNotifications,
    bool? workoutReminders,
    bool? mealReminders,
    bool? achievementAlerts,
    bool? autoSync,
    int? defaultRestSeconds,
  }) {
    return UserSettingsRecord(
      units: units ?? this.units,
      timeFormat: timeFormat ?? this.timeFormat,
      language: language ?? this.language,
      profileVisibility: profileVisibility ?? this.profileVisibility,
      emailNotifications: emailNotifications ?? this.emailNotifications,
      pushNotifications: pushNotifications ?? this.pushNotifications,
      workoutReminders: workoutReminders ?? this.workoutReminders,
      mealReminders: mealReminders ?? this.mealReminders,
      achievementAlerts: achievementAlerts ?? this.achievementAlerts,
      autoSync: autoSync ?? this.autoSync,
      defaultRestSeconds: defaultRestSeconds ?? this.defaultRestSeconds,
    );
  }

  factory UserSettingsRecord.fromJson(Map<String, dynamic> json) {
    final prefs = json['preferences'] is Map
        ? Map<String, dynamic>.from(json['preferences'] as Map)
        : json;
    final notifs = json['notifications'] is Map
        ? Map<String, dynamic>.from(json['notifications'] as Map)
        : json;
    final privacy = json['privacy'] is Map
        ? Map<String, dynamic>.from(json['privacy'] as Map)
        : json;
    final data = json['data'] is Map
        ? Map<String, dynamic>.from(json['data'] as Map)
        : json;

    return UserSettingsRecord(
      units: (prefs['units'] ?? json['units'] ?? 'metric').toString(),
      timeFormat:
          (prefs['timeFormat'] ?? json['timeFormat'] ?? '12h').toString(),
      language: (prefs['language'] ?? json['language'] ?? 'en').toString(),
      profileVisibility: (privacy['profileVisibility'] ??
              json['profileVisibility'] ??
              'public')
          .toString(),
      emailNotifications: notifs['emailNotifications'] != false,
      pushNotifications: notifs['pushNotifications'] != false,
      workoutReminders: notifs['workoutReminders'] != false,
      mealReminders: notifs['mealReminders'] == true,
      achievementAlerts: notifs['achievementAlerts'] != false,
      autoSync: data['syncAcrossDevices'] != false && json['autoSync'] != false,
      defaultRestSeconds: (json['defaultRestSeconds'] as num?)?.toInt() ?? 60,
    );
  }

  Map<String, dynamic> toJson() => {
        'units': units,
        'timeFormat': timeFormat,
        'language': language,
        'profileVisibility': profileVisibility,
        'emailNotifications': emailNotifications,
        'pushNotifications': pushNotifications,
        'workoutReminders': workoutReminders,
        'mealReminders': mealReminders,
        'achievementAlerts': achievementAlerts,
        'autoSync': autoSync,
        'defaultRestSeconds': defaultRestSeconds,
      };
}

class ExerciseItem {
  final String id;
  final String name;
  final String muscleGroup;
  final String muscleKey;
  final String sets;
  final String type;
  final String difficulty;
  final String equipment;
  final String videoUrl;
  final List<String> formTips;
  final List<String> commonMistakes;
  final String breathingTip;
  final String restPeriodTip;

  const ExerciseItem({
    required this.id,
    required this.name,
    required this.muscleGroup,
    required this.muscleKey,
    required this.sets,
    required this.type,
    required this.difficulty,
    required this.equipment,
    required this.videoUrl,
    required this.formTips,
    required this.commonMistakes,
    required this.breathingTip,
    required this.restPeriodTip,
  });

  factory ExerciseItem.fromJson(Map<String, dynamic> json) {
    return ExerciseItem(
      id: (json['id'] ?? json['name'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      muscleGroup: (json['muscleGroup'] ?? 'Strength').toString(),
      muscleKey: (json['muscleKey'] ?? 'general').toString(),
      sets: (json['sets'] ?? '3x10').toString(),
      type: (json['type'] ?? 'compound').toString(),
      difficulty: (json['difficulty'] ?? 'intermediate').toString(),
      equipment: (json['equipment'] ?? 'Bodyweight').toString(),
      videoUrl: (json['videoUrl'] ?? '').toString(),
      formTips:
          (json['formTips'] as List?)?.map((e) => e.toString()).toList() ??
              const [],
      commonMistakes: (json['commonMistakes'] as List?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      breathingTip: (json['breathingTip'] ?? '').toString(),
      restPeriodTip: (json['restPeriodTip'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'muscleGroup': muscleGroup,
        'muscleKey': muscleKey,
        'sets': sets,
        'type': type,
        'difficulty': difficulty,
        'equipment': equipment,
        'videoUrl': videoUrl,
        'formTips': formTips,
        'commonMistakes': commonMistakes,
        'breathingTip': breathingTip,
        'restPeriodTip': restPeriodTip,
      };
}

/// The server stores some numbers as text (plan sets, weights). Reads either.
double? _readDouble(Object? value) =>
    value is num ? value.toDouble() : double.tryParse('${value ?? ''}'.trim());

int? _readInt(Object? value) => value is num
    ? value.toInt()
    : int.tryParse('${value ?? ''}'.trim()) ?? _readDouble(value)?.toInt();

class ExerciseSetLog {
  final int reps;
  final double weight;
  final int restSeconds;
  final bool completed;
  final String setType; // 'normal' | 'warmup' | 'dropset' | 'failure'
  final double? rpe; // 5.0 - 10.0

  const ExerciseSetLog({
    required this.reps,
    required this.weight,
    this.restSeconds = 60,
    this.completed = true,
    this.setType = 'normal',
    this.rpe,
  });

  ExerciseSetLog copyWith({
    int? reps,
    double? weight,
    int? restSeconds,
    bool? completed,
    String? setType,
    double? rpe,
    bool clearRpe = false,
  }) {
    return ExerciseSetLog(
      reps: reps ?? this.reps,
      weight: weight ?? this.weight,
      restSeconds: restSeconds ?? this.restSeconds,
      completed: completed ?? this.completed,
      setType: setType ?? this.setType,
      rpe: clearRpe ? null : (rpe ?? this.rpe),
    );
  }

  factory ExerciseSetLog.fromJson(Map<String, dynamic> json) => ExerciseSetLog(
        reps: (json['reps'] as num?)?.toInt() ?? 0,
        weight: (json['weight'] as num?)?.toDouble() ?? 0,
        restSeconds: (json['rest'] as num?)?.toInt() ?? 60,
        completed: json['completed'] != false,
        setType: (json['setType'] ?? 'normal').toString(),
        rpe: (json['rpe'] as num?)?.toDouble(),
      );

  Map<String, dynamic> toJson() => {
        'reps': reps,
        'weight': weight,
        'rest': restSeconds,
        'completed': completed,
        if (setType != 'normal') 'setType': setType,
        if (rpe != null) 'rpe': rpe,
      };
}

class WorkoutExerciseLog {
  final String exerciseName;
  final String muscle;
  final String category;
  final List<ExerciseSetLog> sets;
  final String notes;

  const WorkoutExerciseLog({
    required this.exerciseName,
    this.muscle = 'Strength',
    this.category = 'Strength',
    required this.sets,
    this.notes = '',
  });

  double get volume => sets.fold(0.0, (sum, s) => sum + (s.reps * s.weight));

  factory WorkoutExerciseLog.fromJson(Map<String, dynamic> json) =>
      WorkoutExerciseLog(
        exerciseName:
            (json['exerciseName'] ?? json['name'] ?? 'Exercise').toString(),
        muscle: (json['muscle'] ?? 'Strength').toString(),
        category: (json['category'] ?? 'Strength').toString(),
        sets: (json['sets'] as List? ?? const [])
            .map((e) =>
                ExerciseSetLog.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        notes: (json['notes'] ?? '').toString(),
      );

  Map<String, dynamic> toJson() => {
        'exerciseName': exerciseName,
        'name': exerciseName,
        'muscle': muscle,
        'category': category,
        'sets': sets.map((s) => s.toJson()).toList(),
        'notes': notes,
      };
}

class WorkoutSessionRecord {
  final String localId;
  final String? remoteId;
  final String? ownerId;
  final String title;
  final String category;
  final String muscle;
  final int durationMinutes;
  final int calories;
  final double totalVolume;
  final List<WorkoutExerciseLog> exercises;
  final DateTime completedAt;
  final bool synced;
  final bool isPublic;
  final String notes;
  final int? rating;

  const WorkoutSessionRecord({
    required this.localId,
    this.remoteId,
    this.ownerId,
    required this.title,
    this.category = 'Strength',
    this.muscle = 'Full Body',
    required this.durationMinutes,
    required this.calories,
    required this.totalVolume,
    required this.exercises,
    required this.completedAt,
    this.synced = false,
    this.isPublic = false,
    this.notes = '',
    this.rating,
  });

  WorkoutSessionRecord copyWith({
    String? localId,
    String? remoteId,
    String? ownerId,
    String? title,
    String? category,
    String? muscle,
    int? durationMinutes,
    int? calories,
    double? totalVolume,
    List<WorkoutExerciseLog>? exercises,
    DateTime? completedAt,
    bool? synced,
    bool? isPublic,
    String? notes,
    int? rating,
  }) {
    return WorkoutSessionRecord(
      localId: localId ?? this.localId,
      remoteId: remoteId ?? this.remoteId,
      ownerId: ownerId ?? this.ownerId,
      title: title ?? this.title,
      category: category ?? this.category,
      muscle: muscle ?? this.muscle,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      calories: calories ?? this.calories,
      totalVolume: totalVolume ?? this.totalVolume,
      exercises: exercises ?? this.exercises,
      completedAt: completedAt ?? this.completedAt,
      synced: synced ?? this.synced,
      isPublic: isPublic ?? this.isPublic,
      notes: notes ?? this.notes,
      rating: rating ?? this.rating,
    );
  }

  factory WorkoutSessionRecord.fromJson(Map<String, dynamic> json) {
    final exList = (json['exercises'] as List? ?? const [])
        .map((e) =>
            WorkoutExerciseLog.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    final computedVol = exList.fold(0.0, (s, e) => s + e.volume);
    return WorkoutSessionRecord(
      localId: (json['localId'] ??
              json['_id'] ??
              DateTime.now().millisecondsSinceEpoch)
          .toString(),
      remoteId: json['_id']?.toString(),
      title: (json['title'] ?? 'Workout Session').toString(),
      category: (json['category'] ?? 'Strength').toString(),
      muscle: (json['muscle'] ?? 'Full Body').toString(),
      durationMinutes: (json['durationMinutes'] as num?)?.toInt() ?? 30,
      calories: (json['calories'] as num?)?.toInt() ?? 200,
      totalVolume: (json['totalVolume'] as num?)?.toDouble() ?? computedVol,
      exercises: exList,
      completedAt: DateTime.tryParse(
              (json['completedAt'] ?? json['date'] ?? json['createdAt'] ?? '')
                  .toString()) ??
          DateTime.now(),
      synced: json['synced'] == true || json['_id'] != null,
      isPublic: json['isPublic'] == true,
      notes: (json['notes'] ?? '').toString(),
      rating: switch (json['rating']) {
        final int value when value >= 1 && value <= 5 => value,
        _ => null,
      },
    );
  }

  Map<String, dynamic> toApiPayload() => {
        'clientLocalId': localId,
        'title': title,
        'category': category,
        'muscle': muscle,
        'durationMinutes': durationMinutes,
        'calories': calories,
        'totalVolume': totalVolume,
        'status': 'completed',
        'isPublic': isPublic,
        'notes': notes,
        if (rating != null) 'rating': rating,
        'date': completedAt.toIso8601String(),
        'exercises': exercises.map((e) => e.toJson()).toList(),
      };
}

class PlanExerciseItem {
  final String name;
  final int sets;
  final String reps;
  final double weight;
  final int rest;
  final String muscle;

  const PlanExerciseItem({
    required this.name,
    this.sets = 3,
    this.reps = '10',
    this.weight = 0,
    this.rest = 60,
    this.muscle = 'Strength',
  });

  factory PlanExerciseItem.fromJson(Map<String, dynamic> json) =>
      PlanExerciseItem(
        name: (json['name'] ?? '').toString(),
        sets: _readInt(json['sets']) ?? 3,
        reps: (json['reps'] ?? '10').toString(),
        weight: _readDouble(json['weight']) ?? 0,
        rest: _readInt(json['rest']) ?? 60,
        muscle: (json['muscle'] ?? 'Strength').toString(),
      );

  Map<String, dynamic> toJson() => {
        'name': name,
        'sets': sets,
        'reps': reps,
        'weight': weight,
        'rest': rest,
        'muscle': muscle,
      };
}

class WorkoutPlanRecord {
  final String localId;
  final String? remoteId;
  final String name;
  final String description;
  final String category;
  final List<PlanExerciseItem> exercises;
  final DateTime updatedAt;
  final bool synced;

  const WorkoutPlanRecord({
    required this.localId,
    this.remoteId,
    required this.name,
    this.description = '',
    this.category = 'Strength',
    required this.exercises,
    required this.updatedAt,
    this.synced = false,
  });

  WorkoutPlanRecord copyWith({
    String? localId,
    String? remoteId,
    String? name,
    String? description,
    String? category,
    List<PlanExerciseItem>? exercises,
    DateTime? updatedAt,
    bool? synced,
  }) {
    return WorkoutPlanRecord(
      localId: localId ?? this.localId,
      remoteId: remoteId ?? this.remoteId,
      name: name ?? this.name,
      description: description ?? this.description,
      category: category ?? this.category,
      exercises: exercises ?? this.exercises,
      updatedAt: updatedAt ?? this.updatedAt,
      synced: synced ?? this.synced,
    );
  }

  factory WorkoutPlanRecord.fromJson(Map<String, dynamic> json) =>
      WorkoutPlanRecord(
        localId: (json['localId'] ??
                json['_id'] ??
                DateTime.now().millisecondsSinceEpoch)
            .toString(),
        remoteId: json['_id']?.toString(),
        name: (json['name'] ?? 'Custom Plan').toString(),
        description: (json['description'] ?? '').toString(),
        category: (json['category'] ?? 'Strength').toString(),
        exercises: (json['exercises'] as List? ?? const [])
            .map((e) =>
                PlanExerciseItem.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        updatedAt: DateTime.tryParse(
                (json['updatedAt'] ?? json['createdAt'] ?? '').toString()) ??
            DateTime.now(),
        synced: json['synced'] == true || json['_id'] != null,
      );

  Map<String, dynamic> toApiPayload() => {
        'name': name,
        'description': description,
        'category': category,
        'localId': localId,
        'exercises': exercises.map((e) => e.toJson()).toList(),
      };
}

class CustomSplitDaySchedule {
  final String day;
  final bool isRestDay;
  final String focusLabel;
  final List<PlanExerciseItem> exercises;

  const CustomSplitDaySchedule({
    required this.day,
    this.isRestDay = false,
    this.focusLabel = '',
    this.exercises = const [],
  });

  CustomSplitDaySchedule copyWith({
    String? day,
    bool? isRestDay,
    String? focusLabel,
    List<PlanExerciseItem>? exercises,
  }) {
    return CustomSplitDaySchedule(
      day: day ?? this.day,
      isRestDay: isRestDay ?? this.isRestDay,
      focusLabel: focusLabel ?? this.focusLabel,
      exercises: exercises ?? this.exercises,
    );
  }

  factory CustomSplitDaySchedule.fromJson(Map<String, dynamic> json) =>
      CustomSplitDaySchedule(
        day: (json['day'] ?? 'Monday').toString(),
        isRestDay: json['isRestDay'] == true,
        focusLabel: (json['focusLabel'] ?? '').toString(),
        exercises: (json['exercises'] as List? ?? const [])
            .map((e) =>
                PlanExerciseItem.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
      );

  Map<String, dynamic> toJson() => {
        'day': day,
        'isRestDay': isRestDay,
        'focusLabel': focusLabel,
        'exercises': exercises.map((e) => e.toJson()).toList(),
      };
}

class CustomSplitRecord {
  final String localId;
  final String name;
  final String description;
  final String category;
  final List<CustomSplitDaySchedule> schedule;
  final DateTime updatedAt;

  const CustomSplitRecord({
    required this.localId,
    required this.name,
    this.description = '',
    this.category = 'Hypertrophy',
    required this.schedule,
    required this.updatedAt,
  });

  int get trainingDaysCount =>
      schedule.where((d) => !d.isRestDay && d.exercises.isNotEmpty).length;

  CustomSplitRecord copyWith({
    String? localId,
    String? name,
    String? description,
    String? category,
    List<CustomSplitDaySchedule>? schedule,
    DateTime? updatedAt,
  }) {
    return CustomSplitRecord(
      localId: localId ?? this.localId,
      name: name ?? this.name,
      description: description ?? this.description,
      category: category ?? this.category,
      schedule: schedule ?? this.schedule,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory CustomSplitRecord.fromJson(Map<String, dynamic> json) =>
      CustomSplitRecord(
        localId: (json['localId'] ?? DateTime.now().millisecondsSinceEpoch)
            .toString(),
        name: (json['name'] ?? 'Custom Split').toString(),
        description: (json['description'] ?? '').toString(),
        category: (json['category'] ?? 'Hypertrophy').toString(),
        schedule: (json['schedule'] as List? ?? const [])
            .map((e) => CustomSplitDaySchedule.fromJson(
                Map<String, dynamic>.from(e as Map)))
            .toList(),
        updatedAt: DateTime.tryParse((json['updatedAt'] ?? '').toString()) ??
            DateTime.now(),
      );

  Map<String, dynamic> toJson() => {
        'localId': localId,
        'name': name,
        'description': description,
        'category': category,
        'schedule': schedule.map((d) => d.toJson()).toList(),
        'updatedAt': updatedAt.toIso8601String(),
      };
}

class MealLogRecord {
  final String localId;
  final String? remoteId;
  final String name;
  final double calories;
  final double protein;
  final double carbs;
  final double fat;
  final String mealType;
  final DateTime consumedAt;
  final bool synced;

  const MealLogRecord({
    required this.localId,
    this.remoteId,
    required this.name,
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
    this.mealType = 'lunch',
    required this.consumedAt,
    this.synced = false,
  });

  factory MealLogRecord.fromJson(Map<String, dynamic> json) => MealLogRecord(
        localId: (json['clientLocalId'] ??
                json['localId'] ??
                json['_id'] ??
                json['id'] ??
                DateTime.now().millisecondsSinceEpoch)
            .toString(),
        remoteId: (json['_id'] ?? json['id'])?.toString(),
        name: (json['name'] ?? json['parsedName'] ?? 'Meal').toString(),
        calories: (json['calories'] as num?)?.toDouble() ?? 0,
        protein: (json['protein'] as num?)?.toDouble() ?? 0,
        carbs: (json['carbs'] as num?)?.toDouble() ?? 0,
        fat: (json['fat'] as num?)?.toDouble() ?? 0,
        mealType: (json['mealType'] ?? 'lunch').toString(),
        consumedAt: DateTime.tryParse(
                (json['consumedAt'] ?? json['createdAt'] ?? '').toString()) ??
            DateTime.now(),
        synced:
            json['synced'] == true || json['_id'] != null || json['id'] != null,
      );

  Map<String, dynamic> toApiPayload() => {
        'name': name,
        'calories': calories,
        'protein': protein,
        'carbs': carbs,
        'fat': fat,
        'mealType': mealType,
        'clientLocalId': localId,
        'consumedAt': consumedAt.toUtc().toIso8601String(),
      };
}

class MealTemplateRecord {
  final String localId;
  final String name;
  final String mealType;
  final double calories;
  final double protein;
  final double carbs;
  final double fat;

  const MealTemplateRecord({
    required this.localId,
    required this.name,
    this.mealType = 'lunch',
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
  });

  factory MealTemplateRecord.fromJson(Map<String, dynamic> json) =>
      MealTemplateRecord(
        localId: (json['localId'] ?? '').toString(),
        name: (json['name'] ?? 'Saved Meal').toString(),
        mealType: (json['mealType'] ?? 'lunch').toString(),
        calories: (json['calories'] as num?)?.toDouble() ?? 0,
        protein: (json['protein'] as num?)?.toDouble() ?? 0,
        carbs: (json['carbs'] as num?)?.toDouble() ?? 0,
        fat: (json['fat'] as num?)?.toDouble() ?? 0,
      );

  Map<String, dynamic> toJson() => {
        'localId': localId,
        'name': name,
        'mealType': mealType,
        'calories': calories,
        'protein': protein,
        'carbs': carbs,
        'fat': fat,
      };
}

class HydrationRecord {
  final String dateKey; // YYYY-MM-DD
  final int amountMl;
  final int targetMl;

  const HydrationRecord({
    required this.dateKey,
    this.amountMl = 0,
    this.targetMl = 3000,
  });
}

class FoodCatalogItem {
  final String name;
  final String serving;
  final double servingGrams;
  final double calories;
  final double protein;
  final double carbs;
  final double fat;
  final double fiber;
  final double sugar;
  final double sodium;
  final String category;
  final List<String> tags;

  const FoodCatalogItem({
    required this.name,
    required this.serving,
    this.servingGrams = 100,
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
    this.fiber = 0,
    this.sugar = 0,
    this.sodium = 0,
    required this.category,
    this.tags = const [],
  });

  factory FoodCatalogItem.fromJson(Map<String, dynamic> json) {
    final servingText =
        (json['serving'] ?? json['servingText'] ?? '100g').toString();
    double? grams = (json['servingGrams'] as num?)?.toDouble();
    if (grams == null || grams <= 0) {
      final m = RegExp(r'(\d+(?:\.\d+)?)\s*g', caseSensitive: false)
          .firstMatch(servingText);
      grams = m != null ? (double.tryParse(m.group(1)!) ?? 100.0) : 100.0;
    }
    return FoodCatalogItem(
      name: (json['name'] ?? json['parsedName'] ?? '').toString(),
      serving: servingText,
      servingGrams: grams > 0 ? grams : 100.0,
      calories: (json['calories'] as num?)?.toDouble() ?? 0,
      protein: (json['protein'] as num?)?.toDouble() ?? 0,
      carbs: (json['carbs'] as num?)?.toDouble() ?? 0,
      fat: (json['fat'] as num?)?.toDouble() ?? 0,
      fiber: (json['fiber'] as num?)?.toDouble() ?? 0,
      sugar: (json['sugar'] as num?)?.toDouble() ?? 0,
      sodium: (json['sodium'] as num?)?.toDouble() ?? 0,
      category: (json['category'] ?? 'general').toString(),
      tags:
          (json['tags'] as List? ?? const []).map((e) => e.toString()).toList(),
    );
  }
}

class NutritionTargets {
  final double calories;
  final double protein;
  final double carbs;
  final double fat;
  final String goalType;

  const NutritionTargets({
    this.calories = 2400,
    this.protein = 160,
    this.carbs = 260,
    this.fat = 70,
    this.goalType = 'maintenance',
  });

  factory NutritionTargets.fromJson(Map<String, dynamic> json) {
    final macros = json['macroTargets'] is Map
        ? Map<String, dynamic>.from(json['macroTargets'] as Map)
        : json;
    double pickNum(dynamic a, dynamic b, double fallback) {
      if (a is num) return a.toDouble();
      if (b is num) return b.toDouble();
      return double.tryParse((a ?? b ?? '').toString()) ?? fallback;
    }

    return NutritionTargets(
      calories: pickNum(json['calories'], json['dailyCalories'], 2400),
      protein: pickNum(macros['protein'], json['dailyProtein'], 160),
      carbs: pickNum(macros['carbs'], json['dailyCarbs'], 260),
      fat: pickNum(macros['fat'], json['dailyFat'], 70),
      goalType: (json['goalType'] ?? json['goal'] ?? 'maintenance').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'calories': calories,
        'protein': protein,
        'carbs': carbs,
        'fat': fat,
        'goalType': goalType,
      };
}

class BodyMetricRecord {
  final String localId;
  final String? remoteId;
  final double weight;
  final double? bodyFatPercentage;
  final String notes;
  final DateTime date;
  final bool synced;

  const BodyMetricRecord({
    required this.localId,
    this.remoteId,
    required this.weight,
    this.bodyFatPercentage,
    this.notes = '',
    required this.date,
    this.synced = false,
  });

  factory BodyMetricRecord.fromJson(Map<String, dynamic> json) =>
      BodyMetricRecord(
        localId: (json['localId'] ??
                json['_id'] ??
                json['id'] ??
                DateTime.now().millisecondsSinceEpoch)
            .toString(),
        remoteId: (json['_id'] ?? json['id'])?.toString(),
        weight: _readDouble(json['weight']) ?? 70.0,
        bodyFatPercentage: _readDouble(json['bodyFatPercentage']),
        notes: (json['notes'] ?? '').toString(),
        date: DateTime.tryParse(
                (json['date'] ?? json['createdAt'] ?? '').toString()) ??
            DateTime.now(),
        synced: json['synced'] == true || json['_id'] != null,
      );

  Map<String, dynamic> toApiPayload() => {
        'weight': weight,
        if (bodyFatPercentage != null) 'bodyFatPercentage': bodyFatPercentage,
        'notes': notes,
        'date': date.toIso8601String(),
      };
}

class PersonalRecord {
  final String exerciseName;
  final double maxWeight;
  final int maxReps;
  final DateTime achievedAt;

  const PersonalRecord({
    required this.exerciseName,
    required this.maxWeight,
    required this.maxReps,
    required this.achievedAt,
  });

  factory PersonalRecord.fromJson(Map<String, dynamic> json) => PersonalRecord(
        exerciseName: (json['_id'] ?? json['exerciseName'] ?? '').toString(),
        maxWeight: (json['maxWeight'] as num?)?.toDouble() ?? 0,
        maxReps: (json['maxReps'] as num?)?.toInt() ?? 0,
        achievedAt: DateTime.tryParse(
                (json['latestDate'] ?? json['achievedAt'] ?? '').toString()) ??
            DateTime.now(),
      );
}

class ExerciseReviewRecord {
  final String localId;
  final String? remoteId;
  final String exerciseId;
  final String author;
  final int rating;
  final String comment;
  final int helpful;
  final DateTime createdAt;
  final bool pending;

  const ExerciseReviewRecord({
    required this.localId,
    this.remoteId,
    required this.exerciseId,
    required this.author,
    required this.rating,
    required this.comment,
    this.helpful = 0,
    required this.createdAt,
    this.pending = false,
  });

  factory ExerciseReviewRecord.fromJson(Map<String, dynamic> json) =>
      ExerciseReviewRecord(
        localId: (json['localId'] ??
                json['_id'] ??
                DateTime.now().millisecondsSinceEpoch)
            .toString(),
        remoteId: json['_id']?.toString(),
        exerciseId: (json['exerciseId'] ?? '').toString(),
        author: (json['author'] ?? 'GrindX Athlete').toString(),
        rating: ((json['rating'] as num?)?.toInt() ?? 5).clamp(1, 5),
        comment: (json['comment'] ?? '').toString(),
        helpful: (json['helpful'] as num?)?.toInt() ?? 0,
        createdAt: DateTime.tryParse((json['createdAt'] ?? '').toString()) ??
            DateTime.now(),
        pending: json['pending'] == true,
      );

  Map<String, dynamic> toJson() => {
        'localId': localId,
        if (remoteId != null) '_id': remoteId,
        'exerciseId': exerciseId,
        'author': author,
        'rating': rating,
        'comment': comment,
        'helpful': helpful,
        'createdAt': createdAt.toIso8601String(),
        'pending': pending,
      };
}

class AchievementRecord {
  final String id;
  final String title;
  final String description;
  final String category;
  final String tier;
  final bool unlocked;
  final int progress;
  final int target;

  const AchievementRecord({
    required this.id,
    required this.title,
    required this.description,
    this.category = 'Strength',
    this.tier = 'Bronze',
    required this.unlocked,
    required this.progress,
    required this.target,
  });

  double get ratio => target <= 0
      ? (unlocked ? 1.0 : 0.0)
      : (progress / target).clamp(0.0, 1.0);

  factory AchievementRecord.fromJson(Map<String, dynamic> json) =>
      AchievementRecord(
        id: (json['id'] ?? json['_id'] ?? json['code'] ?? '').toString(),
        title: (json['title'] ?? json['name'] ?? 'Achievement').toString(),
        description: (json['description'] ?? '').toString(),
        category: (json['category'] ?? 'General').toString(),
        tier: (json['tier'] ?? json['rarity'] ?? 'Bronze').toString(),
        unlocked: json['unlocked'] == true || json['achieved'] == true,
        progress: (json['progress'] as num?)?.toInt() ??
            (json['current'] as num?)?.toInt() ??
            0,
        target: (json['target'] as num?)?.toInt() ??
            (json['requirement'] as num?)?.toInt() ??
            1,
      );
}

class WeeklyProgressReportRecord {
  final String period;
  final String range;
  final int workoutsCompleted;
  final double totalVolume;
  final int totalDuration;
  final int caloriesBurned;
  final int mealsLogged;
  final int avgDailyCalories;
  final int avgDailyProtein;
  final double weightChange;
  final int prsSet;
  final int streakDays;
  final List<String> topExercises;
  final Map<String, int> muscleDistribution;
  final String deltaWorkouts;
  final String deltaVolume;
  final String deltaProtein;

  const WeeklyProgressReportRecord({
    required this.period,
    this.range = 'week',
    required this.workoutsCompleted,
    required this.totalVolume,
    required this.totalDuration,
    required this.caloriesBurned,
    required this.mealsLogged,
    required this.avgDailyCalories,
    required this.avgDailyProtein,
    required this.weightChange,
    required this.prsSet,
    required this.streakDays,
    this.topExercises = const [],
    this.muscleDistribution = const {},
    this.deltaWorkouts = '+0',
    this.deltaVolume = '0%',
    this.deltaProtein = '0%',
  });

  factory WeeklyProgressReportRecord.fromJson(Map<String, dynamic> json) {
    final comp = json['comparedToLastWeek'] is Map
        ? Map<String, dynamic>.from(json['comparedToLastWeek'] as Map)
        : <String, dynamic>{};
    final rawDist = json['muscleGroupDistribution'] is Map
        ? Map<String, dynamic>.from(json['muscleGroupDistribution'] as Map)
        : <String, dynamic>{};
    return WeeklyProgressReportRecord(
      period: (json['period'] ?? 'Last 7 Days').toString(),
      range: (json['range'] ?? 'week').toString(),
      workoutsCompleted: (json['workoutsCompleted'] as num?)?.toInt() ?? 0,
      totalVolume: (json['totalVolume'] as num?)?.toDouble() ?? 0,
      totalDuration: (json['totalDuration'] as num?)?.toInt() ?? 0,
      caloriesBurned: (json['caloriesBurned'] as num?)?.toInt() ?? 0,
      mealsLogged: (json['mealsLogged'] as num?)?.toInt() ?? 0,
      avgDailyCalories: (json['avgDailyCalories'] as num?)?.toInt() ?? 0,
      avgDailyProtein: (json['avgDailyProtein'] as num?)?.toInt() ?? 0,
      weightChange: (json['weightChange'] as num?)?.toDouble() ?? 0,
      prsSet: (json['prsSet'] as num?)?.toInt() ?? 0,
      streakDays: (json['streakDays'] as num?)?.toInt() ?? 0,
      topExercises: (json['topExercises'] as List? ?? const [])
          .map((e) => e.toString())
          .toList(),
      muscleDistribution:
          rawDist.map((k, v) => MapEntry(k, (v as num?)?.toInt() ?? 0)),
      deltaWorkouts: (comp['workouts'] ?? '+0').toString(),
      deltaVolume: (comp['volume'] ?? '0%').toString(),
      deltaProtein: (comp['protein'] ?? '0%').toString(),
    );
  }
}

enum ChatSendStatus { sending, sent, failed }

const chatRetention = Duration(days: 14);

class DirectConversation {
  final String room;
  final String peerId;
  final String peerName;
  final String lastMessage;
  final DateTime lastAt;
  final bool lastFromMe;

  const DirectConversation({
    required this.room,
    required this.peerId,
    required this.peerName,
    required this.lastMessage,
    required this.lastAt,
    required this.lastFromMe,
  });

  DirectConversation copyWith({String? peerName}) => DirectConversation(
        room: room,
        peerId: peerId,
        peerName: peerName ?? this.peerName,
        lastMessage: lastMessage,
        lastAt: lastAt,
        lastFromMe: lastFromMe,
      );
}

class ChatRoomInfo {
  final String id;
  final String name;
  final String description;

  const ChatRoomInfo({
    required this.id,
    required this.name,
    required this.description,
  });

  factory ChatRoomInfo.fromJson(Map<String, dynamic> json) {
    return ChatRoomInfo(
      id: (json['id'] ?? 'general').toString(),
      name: (json['name'] ?? 'General').toString(),
      description: (json['description'] ?? '').toString(),
    );
  }
}

class ChatMessageRecord {
  final String localId;
  final String? remoteId;
  final String room;
  final String senderId;
  final String senderName;
  final String message;
  final String messageType;
  final DateTime createdAt;
  final bool pending;
  final ChatSendStatus sendStatus;
  final String? errorMessage;

  const ChatMessageRecord({
    required this.localId,
    this.remoteId,
    required this.room,
    required this.senderId,
    required this.senderName,
    required this.message,
    this.messageType = 'text',
    required this.createdAt,
    this.pending = false,
    this.sendStatus = ChatSendStatus.sent,
    this.errorMessage,
  });

  ChatMessageRecord copyWith({
    String? remoteId,
    bool? pending,
    ChatSendStatus? sendStatus,
    String? errorMessage,
    bool clearError = false,
  }) {
    return ChatMessageRecord(
      localId: localId,
      remoteId: remoteId ?? this.remoteId,
      room: room,
      senderId: senderId,
      senderName: senderName,
      message: message,
      messageType: messageType,
      createdAt: createdAt,
      pending: pending ?? this.pending,
      sendStatus: sendStatus ?? this.sendStatus,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  factory ChatMessageRecord.fromJson(Map<String, dynamic> rawJson) {
    Map<String, dynamic> json = rawJson;
    if (json['data'] is Map) {
      json = Map<String, dynamic>.from(json['data'] as Map);
    } else if (json['message'] is Map) {
      json = Map<String, dynamic>.from(json['message'] as Map);
    }
    final senderObj = json['sender'];
    final sId = senderObj is Map
        ? (senderObj['_id'] ?? senderObj['id'] ?? '').toString()
        : (json['senderId'] ?? senderObj ?? '').toString();
    final sName = senderObj is Map
        ? (senderObj['name'] ?? json['senderName'] ?? 'Athlete').toString()
        : (json['senderName'] ?? 'Athlete').toString();
    final rawStatus = (json['sendStatus'] ?? '').toString();
    final status = switch (rawStatus) {
      'sending' => ChatSendStatus.sending,
      'failed' => ChatSendStatus.failed,
      _ =>
        json['pending'] == true ? ChatSendStatus.sending : ChatSendStatus.sent,
    };
    return ChatMessageRecord(
      localId: (json['clientMessageId'] ??
              json['localId'] ??
              json['_id'] ??
              DateTime.now().millisecondsSinceEpoch)
          .toString(),
      remoteId: json['_id']?.toString(),
      room: (json['room'] ?? rawJson['room'] ?? 'general').toString(),
      senderId: sId,
      senderName: sName,
      message: (json['message'] is Map
              ? (json['message'] as Map)['message']
              : json['message'] ?? '')
          .toString(),
      messageType: (json['messageType'] ?? 'text').toString(),
      createdAt: DateTime.tryParse(
              (json['createdAt'] ?? json['timestamp'] ?? '').toString()) ??
          DateTime.now(),
      pending: json['pending'] == true,
      sendStatus: status,
      errorMessage: json['errorMessage']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'localId': localId,
        'clientMessageId': localId,
        if (remoteId != null) '_id': remoteId,
        'room': room,
        'senderId': senderId,
        'senderName': senderName,
        'message': message,
        'messageType': messageType,
        'createdAt': createdAt.toIso8601String(),
        'pending': pending,
        'sendStatus': sendStatus.name,
        if (errorMessage != null) 'errorMessage': errorMessage,
      };
}

class CommunityCommentRecord {
  final String id;
  final String authorId;
  final String authorName;
  final String content;
  final DateTime createdAt;

  const CommunityCommentRecord({
    required this.id,
    this.authorId = '',
    required this.authorName,
    required this.content,
    required this.createdAt,
  });

  factory CommunityCommentRecord.fromJson(Map<String, dynamic> json) {
    final userObj = json['user'];
    return CommunityCommentRecord(
      id: (json['_id'] ?? json['id'] ?? '').toString(),
      authorId: userObj is Map
          ? (userObj['_id'] ?? userObj['id'] ?? '').toString()
          : (json['user'] ?? json['authorId'] ?? '').toString(),
      authorName: userObj is Map
          ? (userObj['name'] ?? 'Athlete').toString()
          : (json['authorName'] ?? 'Athlete').toString(),
      content: (json['content'] ?? '').toString(),
      createdAt: DateTime.tryParse((json['createdAt'] ?? '').toString()) ??
          DateTime.now(),
    );
  }
}

class CommunityPostRecord {
  final String localId;
  final String? remoteId;
  final String authorId;
  final String authorName;
  final String category;
  final String content;
  final int likesCount;
  final bool likedByMe;
  final List<CommunityCommentRecord> comments;
  final DateTime createdAt;
  final bool pending;

  const CommunityPostRecord({
    required this.localId,
    this.remoteId,
    this.authorId = '',
    required this.authorName,
    required this.category,
    required this.content,
    required this.likesCount,
    this.likedByMe = false,
    this.comments = const [],
    required this.createdAt,
    this.pending = false,
  });

  factory CommunityPostRecord.fromJson(Map<String, dynamic> json,
      {String? currentUserId}) {
    final userObj = json['user'];
    final likesRaw = json['likes'];
    int likesCount = 0;
    bool liked = false;
    if (likesRaw is List) {
      likesCount = likesRaw.length;
      if (currentUserId != null) {
        liked = likesRaw
            .any((e) => (e is Map ? e['_id'] : e).toString() == currentUserId);
      }
    } else if (likesRaw is num) {
      likesCount = likesRaw.toInt();
    }
    final commentsList = (json['comments'] as List? ?? const [])
        .map((c) => CommunityCommentRecord.fromJson(
            Map<String, dynamic>.from(c as Map)))
        .toList();

    final aId = userObj is Map
        ? (userObj['_id'] ?? userObj['id'] ?? '').toString()
        : (json['authorId'] ?? userObj ?? '').toString();

    return CommunityPostRecord(
      localId: (json['localId'] ??
              json['_id'] ??
              DateTime.now().millisecondsSinceEpoch)
          .toString(),
      remoteId: json['_id']?.toString(),
      authorId: aId,
      authorName: userObj is Map
          ? (userObj['name'] ?? 'GRIND-X Athlete').toString()
          : (json['authorName'] ?? 'GRIND-X Athlete').toString(),
      category: (json['category'] ?? 'General').toString(),
      content: (json['content'] ?? '').toString(),
      likesCount: likesCount,
      likedByMe: liked,
      comments: commentsList,
      createdAt: DateTime.tryParse((json['createdAt'] ?? '').toString()) ??
          DateTime.now(),
      pending: json['pending'] == true,
    );
  }
}

class DailyStepRecord {
  final String dateKey;
  final int measuredSteps;
  final int manualSteps;
  final int goalSteps;
  final double distanceKm;
  final int caloriesBurned;
  final int activeMinutes;
  final Map<int, int> hourlyMeasuredSteps;
  final String source; // 'device_sensor' | 'manual' | 'hybrid'
  final bool synced;
  final DateTime updatedAt;

  const DailyStepRecord({
    required this.dateKey,
    this.measuredSteps = 0,
    this.manualSteps = 0,
    this.goalSteps = 8000,
    this.distanceKm = 0,
    this.caloriesBurned = 0,
    this.activeMinutes = 0,
    this.hourlyMeasuredSteps = const {},
    this.source = 'device_sensor',
    this.synced = false,
    required this.updatedAt,
  });

  int get totalSteps => measuredSteps + manualSteps;

  double get progress =>
      goalSteps <= 0 ? 0 : (totalSteps / goalSteps).clamp(0.0, 1.0);

  DailyStepRecord copyWith({
    int? measuredSteps,
    int? manualSteps,
    int? goalSteps,
    double? distanceKm,
    int? caloriesBurned,
    int? activeMinutes,
    Map<int, int>? hourlyMeasuredSteps,
    String? source,
    bool? synced,
    DateTime? updatedAt,
  }) {
    return DailyStepRecord(
      dateKey: dateKey,
      measuredSteps: measuredSteps ?? this.measuredSteps,
      manualSteps: manualSteps ?? this.manualSteps,
      goalSteps: goalSteps ?? this.goalSteps,
      distanceKm: distanceKm ?? this.distanceKm,
      caloriesBurned: caloriesBurned ?? this.caloriesBurned,
      activeMinutes: activeMinutes ?? this.activeMinutes,
      hourlyMeasuredSteps: hourlyMeasuredSteps ?? this.hourlyMeasuredSteps,
      source: source ?? this.source,
      synced: synced ?? this.synced,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory DailyStepRecord.fromJson(Map<String, dynamic> json) {
    return DailyStepRecord(
      dateKey: (json['dateKey'] ?? '').toString(),
      measuredSteps: (json['measuredSteps'] as num?)?.toInt() ?? 0,
      manualSteps: (json['manualSteps'] as num?)?.toInt() ?? 0,
      goalSteps: (json['goalSteps'] as num?)?.toInt() ?? 8000,
      distanceKm: (json['distanceKm'] as num?)?.toDouble() ?? 0,
      caloriesBurned: (json['caloriesBurned'] as num?)?.toInt() ?? 0,
      activeMinutes: (json['activeMinutes'] as num?)?.toInt() ?? 0,
      hourlyMeasuredSteps: decodeStepHours(json['hourlyMeasuredSteps']),
      source: (json['source'] ?? 'device_sensor').toString(),
      synced: json['synced'] != false,
      updatedAt: DateTime.tryParse((json['updatedAt'] ?? '').toString()) ??
          DateTime.now(),
    );
  }

  static Map<int, int> decodeStepHours(Object? raw) {
    if (raw is! Map) return const {};
    final result = <int, int>{};
    for (final entry in raw.entries) {
      final hour = int.tryParse(entry.key.toString());
      final count = entry.value;
      if (hour == null ||
          hour < 0 ||
          hour > 23 ||
          count is! int ||
          count <= 0) {
        continue;
      }
      result[hour] = count.clamp(1, 250000);
    }
    return result;
  }

  Map<String, dynamic> toJson() => {
        'dateKey': dateKey,
        'measuredSteps': measuredSteps,
        'manualSteps': manualSteps,
        'goalSteps': goalSteps,
        'distanceKm': distanceKm,
        'caloriesBurned': caloriesBurned,
        'activeMinutes': activeMinutes,
        if (hourlyMeasuredSteps.isNotEmpty)
          'hourlyMeasuredSteps': hourlyMeasuredSteps
              .map((hour, count) => MapEntry('$hour', count)),
        'source': source,
        'updatedAt': updatedAt.toIso8601String(),
      };
}

class CardioRoutePoint {
  const CardioRoutePoint({
    required this.lat,
    required this.lng,
    this.startsSegment = false,
    this.endsLap = false,
    this.timestamp,
    this.altitudeMeters,
    this.cumulativeMeters,
    this.movingSeconds,
  });

  final double lat;
  final double lng;
  final bool startsSegment;
  final bool endsLap;
  final DateTime? timestamp;
  final double? altitudeMeters;
  final double? cumulativeMeters;
  final double? movingSeconds;

  factory CardioRoutePoint.fromJson(Map<String, dynamic> json) =>
      CardioRoutePoint(
        lat: (json['lat'] as num?)?.toDouble() ?? double.nan,
        lng: (json['lng'] as num?)?.toDouble() ?? double.nan,
        startsSegment: json['startsSegment'] == true,
        endsLap: json['endsLap'] == true,
        timestamp: DateTime.tryParse(json['timestamp']?.toString() ?? ''),
        altitudeMeters: (json['altitudeMeters'] as num?)?.toDouble(),
        cumulativeMeters: (json['cumulativeMeters'] as num?)?.toDouble(),
        movingSeconds: (json['movingSeconds'] as num?)?.toDouble(),
      );

  Map<String, dynamic> toJson() => {
        'lat': double.parse(lat.toStringAsFixed(6)),
        'lng': double.parse(lng.toStringAsFixed(6)),
        if (startsSegment) 'startsSegment': true,
        if (endsLap) 'endsLap': true,
        if (timestamp != null)
          'timestamp': timestamp!.toUtc().toIso8601String(),
        if (altitudeMeters != null) 'altitudeMeters': altitudeMeters,
        if (cumulativeMeters != null) 'cumulativeMeters': cumulativeMeters,
        if (movingSeconds != null) 'movingSeconds': movingSeconds,
      };
}

class CardioSessionRecord {
  final String localId;
  final String? remoteId;
  final String activityType;
  final String title;
  final int durationMinutes;
  final int? recordedSeconds;
  int get durationSeconds => recordedSeconds ?? durationMinutes * 60;
  final double distanceKm;
  final String distanceSource; // 'none' | 'gps_measured' | 'manual'
  final List<CardioRoutePoint> routePoints;
  final int calories;
  final int? avgHeartRate;
  final int steps;
  final String intensity;
  final String source; // 'measured_timer' | 'manual'
  final String notes;
  final DateTime completedAt;
  final DateTime? startedAt;
  final bool synced;

  const CardioSessionRecord({
    required this.localId,
    this.remoteId,
    required this.activityType,
    required this.title,
    required this.durationMinutes,
    this.recordedSeconds,
    this.distanceKm = 0,
    this.distanceSource = 'none',
    this.routePoints = const [],
    this.calories = 0,
    this.avgHeartRate,
    this.steps = 0,
    this.intensity = 'Moderate',
    this.source = 'manual',
    this.notes = '',
    required this.completedAt,
    this.startedAt,
    this.synced = false,
  });

  bool get hasGpsRoute =>
      routePoints.length >= 2 || distanceSource == 'gps_measured';

  int? get totalSeconds => startedAt == null
      ? null
      : completedAt.difference(startedAt!).inSeconds.clamp(0, 86400);

  double? get elevationGainMeters {
    double? previous;
    var gain = 0.0;
    var hasAltitude = false;
    for (final point in routePoints) {
      if (point.startsSegment) previous = null;
      final altitude = point.altitudeMeters;
      if (altitude == null || !altitude.isFinite) continue;
      hasAltitude = true;
      if (previous == null) {
        previous = altitude;
      } else if ((altitude - previous).abs() >= 4) {
        if (altitude > previous) gain += altitude - previous;
        previous = altitude;
      }
    }
    return hasAltitude ? gain : null;
  }

  int? get movingSeconds => routePoints.lastOrNull?.movingSeconds?.round();

  List<({int seconds, double meters})> get laps {
    final laps = <({int seconds, double meters})>[];
    var previousTime = 0.0;
    var previousDistance = 0.0;
    for (final point in routePoints.where((point) => point.endsLap)) {
      final time = point.movingSeconds;
      final distance = point.cumulativeMeters;
      if (time == null ||
          distance == null ||
          time <= previousTime ||
          distance <= previousDistance) {
        continue;
      }
      laps.add((
        seconds: (time - previousTime).round(),
        meters: distance - previousDistance
      ));
      previousTime = time;
      previousDistance = distance;
    }
    return laps;
  }

  List<int> get kilometerSplits {
    final splits = <int>[];
    var target = 1000;
    var previousMeters = 0.0;
    var previousTime = 0.0;
    var splitStartTime = 0.0;
    for (final point in routePoints) {
      final meters = point.cumulativeMeters;
      final time = point.movingSeconds;
      if (meters == null ||
          time == null ||
          !meters.isFinite ||
          !time.isFinite ||
          meters < previousMeters ||
          time < previousTime) {
        continue;
      }
      while (
          meters >= target && meters > previousMeters && splits.length < 1000) {
        final fraction = (target - previousMeters) / (meters - previousMeters);
        final reached = previousTime + (time - previousTime) * fraction;
        splits.add((reached - splitStartTime).round());
        splitStartTime = reached;
        target += 1000;
      }
      previousMeters = meters;
      previousTime = time;
    }
    return splits;
  }

  double get paceMinPerKm =>
      distanceKm > 0.05 ? durationSeconds / 60 / distanceKm : 0;

  CardioSessionRecord copyWith({
    String? remoteId,
    bool? synced,
  }) {
    return CardioSessionRecord(
      localId: localId,
      remoteId: remoteId ?? this.remoteId,
      activityType: activityType,
      title: title,
      durationMinutes: durationMinutes,
      recordedSeconds: recordedSeconds,
      distanceKm: distanceKm,
      distanceSource: distanceSource,
      routePoints: routePoints,
      calories: calories,
      avgHeartRate: avgHeartRate,
      steps: steps,
      intensity: intensity,
      source: source,
      notes: notes,
      completedAt: completedAt,
      startedAt: startedAt,
      synced: synced ?? this.synced,
    );
  }

  factory CardioSessionRecord.fromJson(Map<String, dynamic> json) {
    final distKm = (json['distanceKm'] as num?)?.toDouble() ?? 0;
    final pts = (json['routePoints'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => CardioRoutePoint.fromJson(Map<String, dynamic>.from(e)))
        .where(
            (p) => p.lat >= -90 && p.lat <= 90 && p.lng >= -180 && p.lng <= 180)
        .toList();
    final rawDistSrc = (json['distanceSource'] ?? '').toString();
    final distSrc = (rawDistSrc == 'gps_measured' ||
            rawDistSrc == 'manual' ||
            rawDistSrc == 'step_estimate' ||
            rawDistSrc == 'none')
        ? rawDistSrc
        : (pts.length >= 2 ? 'gps_measured' : (distKm > 0 ? 'manual' : 'none'));
    return CardioSessionRecord(
      localId: (json['clientLocalId'] ??
              json['localId'] ??
              json['_id'] ??
              DateTime.now().millisecondsSinceEpoch)
          .toString(),
      remoteId: json['_id']?.toString(),
      activityType: (json['activityType'] ?? 'Running').toString(),
      title: (json['title'] ?? 'Cardio Session').toString(),
      durationMinutes: (json['durationMinutes'] as num?)?.toInt() ?? 1,
      recordedSeconds: (json['durationSeconds'] as num?)?.toInt(),
      distanceKm: distKm,
      distanceSource: distSrc,
      routePoints: pts,
      calories: (json['calories'] as num?)?.toInt() ?? 0,
      avgHeartRate: (json['avgHeartRate'] as num?)?.toInt(),
      steps: (json['steps'] as num?)?.toInt() ?? 0,
      intensity: (json['intensity'] ?? 'Moderate').toString(),
      source: (json['source'] ?? 'manual').toString(),
      notes: (json['notes'] ?? '').toString(),
      completedAt: DateTime.tryParse(
              (json['completedAt'] ?? json['createdAt'] ?? '').toString()) ??
          DateTime.now(),
      synced: json['synced'] != false,
      startedAt: DateTime.tryParse(json['startedAt']?.toString() ?? ''),
    );
  }

  Map<String, dynamic> toJson() => {
        'localId': localId,
        'clientLocalId': localId,
        if (remoteId != null) '_id': remoteId,
        'activityType': activityType,
        'title': title,
        'durationMinutes': durationMinutes,
        if (recordedSeconds != null) 'durationSeconds': recordedSeconds,
        'distanceKm': distanceKm,
        'distanceSource': distanceSource,
        if (routePoints.isNotEmpty)
          'routePoints': routePoints.map((p) => p.toJson()).toList(),
        'calories': calories,
        if (avgHeartRate != null) 'avgHeartRate': avgHeartRate,
        'steps': steps,
        'intensity': intensity,
        'source': source,
        'notes': notes,
        'completedAt': completedAt.toUtc().toIso8601String(),
        if (startedAt != null)
          'startedAt': startedAt!.toUtc().toIso8601String(),
      };
}

class TrainingNotificationRecord {
  const TrainingNotificationRecord({
    required this.id,
    required this.title,
    required this.body,
    required this.receivedAt,
  });

  final String id;
  final String title;
  final String body;
  final DateTime receivedAt;

  factory TrainingNotificationRecord.fromJson(Map<String, dynamic> json) =>
      TrainingNotificationRecord(
        id: json['id'] as String,
        title: json['title'] as String,
        body: json['body'] as String,
        receivedAt: DateTime.parse(json['receivedAt'] as String),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'body': body,
        'receivedAt': receivedAt.toIso8601String(),
      };
}

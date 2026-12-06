class UserProfile {
  final String id;
  final String name;
  final String email;
  final bool isOfflineGuest;
  final String? profileImage;
  final int currentStreak;
  final int longestStreak;

  const UserProfile({
    required this.id,
    required this.name,
    required this.email,
    this.isOfflineGuest = false,
    this.profileImage,
    this.currentStreak = 0,
    this.longestStreak = 0,
  });

  factory UserProfile.offlineGuest({String name = 'Gym Athlete'}) {
    return UserProfile(
      id: 'offline-guest',
      name: name,
      email: 'offline@grindx.local',
      isOfflineGuest: true,
    );
  }

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      id: (json['id'] ?? json['_id'] ?? 'offline-guest').toString(),
      name: (json['name'] ?? 'GrindX Athlete').toString(),
      email: (json['email'] ?? 'offline@grindx.local').toString(),
      isOfflineGuest: json['isOfflineGuest'] == true,
      profileImage: json['profileImage']?.toString(),
      currentStreak: (json['currentStreak'] as num?)?.toInt() ?? 0,
      longestStreak: (json['longestStreak'] as num?)?.toInt() ?? 0,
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
      formTips: (json['formTips'] as List?)?.map((e) => e.toString()).toList() ?? const [],
      commonMistakes:
          (json['commonMistakes'] as List?)?.map((e) => e.toString()).toList() ?? const [],
      breathingTip: (json['breathingTip'] ?? '').toString(),
      restPeriodTip: (json['restPeriodTip'] ?? '').toString(),
    );
  }
}

class ExerciseSetLog {
  final int reps;
  final double weight;
  final int restSeconds;
  final bool completed;

  const ExerciseSetLog({
    required this.reps,
    required this.weight,
    this.restSeconds = 60,
    this.completed = true,
  });

  ExerciseSetLog copyWith({
    int? reps,
    double? weight,
    int? restSeconds,
    bool? completed,
  }) {
    return ExerciseSetLog(
      reps: reps ?? this.reps,
      weight: weight ?? this.weight,
      restSeconds: restSeconds ?? this.restSeconds,
      completed: completed ?? this.completed,
    );
  }

  factory ExerciseSetLog.fromJson(Map<String, dynamic> json) => ExerciseSetLog(
        reps: (json['reps'] as num?)?.toInt() ?? 0,
        weight: (json['weight'] as num?)?.toDouble() ?? 0,
        restSeconds: (json['rest'] as num?)?.toInt() ?? 60,
        completed: json['completed'] != false,
      );

  Map<String, dynamic> toJson() => {
        'reps': reps,
        'weight': weight,
        'rest': restSeconds,
        'completed': completed,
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

  factory WorkoutExerciseLog.fromJson(Map<String, dynamic> json) => WorkoutExerciseLog(
        exerciseName: (json['exerciseName'] ?? json['name'] ?? 'Exercise').toString(),
        muscle: (json['muscle'] ?? 'Strength').toString(),
        category: (json['category'] ?? 'Strength').toString(),
        sets: (json['sets'] as List? ?? const [])
            .map((e) => ExerciseSetLog.fromJson(Map<String, dynamic>.from(e as Map)))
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
  final String title;
  final String category;
  final String muscle;
  final int durationMinutes;
  final int calories;
  final double totalVolume;
  final List<WorkoutExerciseLog> exercises;
  final DateTime completedAt;
  final bool synced;

  const WorkoutSessionRecord({
    required this.localId,
    this.remoteId,
    required this.title,
    this.category = 'Strength',
    this.muscle = 'Full Body',
    required this.durationMinutes,
    required this.calories,
    required this.totalVolume,
    required this.exercises,
    required this.completedAt,
    this.synced = false,
  });

  factory WorkoutSessionRecord.fromJson(Map<String, dynamic> json) {
    final exList = (json['exercises'] as List? ?? const [])
        .map((e) => WorkoutExerciseLog.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    final computedVol = exList.fold(0.0, (s, e) => s + e.volume);
    return WorkoutSessionRecord(
      localId: (json['localId'] ?? json['_id'] ?? DateTime.now().millisecondsSinceEpoch).toString(),
      remoteId: json['_id']?.toString(),
      title: (json['title'] ?? 'Workout Session').toString(),
      category: (json['category'] ?? 'Strength').toString(),
      muscle: (json['muscle'] ?? 'Full Body').toString(),
      durationMinutes: (json['durationMinutes'] as num?)?.toInt() ?? 30,
      calories: (json['calories'] as num?)?.toInt() ?? 200,
      totalVolume: (json['totalVolume'] as num?)?.toDouble() ?? computedVol,
      exercises: exList,
      completedAt: DateTime.tryParse((json['completedAt'] ?? json['date'] ?? json['createdAt'] ?? '').toString()) ??
          DateTime.now(),
      synced: json['synced'] == true || json['_id'] != null,
    );
  }

  Map<String, dynamic> toApiPayload() => {
        'title': title,
        'category': category,
        'muscle': muscle,
        'durationMinutes': durationMinutes,
        'calories': calories,
        'totalVolume': totalVolume,
        'status': 'completed',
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

  factory PlanExerciseItem.fromJson(Map<String, dynamic> json) => PlanExerciseItem(
        name: (json['name'] ?? '').toString(),
        sets: (json['sets'] as num?)?.toInt() ?? 3,
        reps: (json['reps'] ?? '10').toString(),
        weight: (json['weight'] as num?)?.toDouble() ?? 0,
        rest: (json['rest'] as num?)?.toInt() ?? 60,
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

  factory WorkoutPlanRecord.fromJson(Map<String, dynamic> json) => WorkoutPlanRecord(
        localId: (json['localId'] ?? json['_id'] ?? DateTime.now().millisecondsSinceEpoch).toString(),
        remoteId: json['_id']?.toString(),
        name: (json['name'] ?? 'Custom Plan').toString(),
        description: (json['description'] ?? '').toString(),
        category: (json['category'] ?? 'Strength').toString(),
        exercises: (json['exercises'] as List? ?? const [])
            .map((e) => PlanExerciseItem.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        updatedAt: DateTime.tryParse((json['updatedAt'] ?? json['createdAt'] ?? '').toString()) ??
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
        localId: (json['localId'] ?? json['_id'] ?? json['id'] ?? DateTime.now().millisecondsSinceEpoch).toString(),
        remoteId: (json['_id'] ?? json['id'])?.toString(),
        name: (json['name'] ?? json['parsedName'] ?? 'Meal').toString(),
        calories: (json['calories'] as num?)?.toDouble() ?? 0,
        protein: (json['protein'] as num?)?.toDouble() ?? 0,
        carbs: (json['carbs'] as num?)?.toDouble() ?? 0,
        fat: (json['fat'] as num?)?.toDouble() ?? 0,
        mealType: (json['mealType'] ?? 'lunch').toString(),
        consumedAt: DateTime.tryParse((json['consumedAt'] ?? json['createdAt'] ?? '').toString()) ??
            DateTime.now(),
        synced: json['synced'] == true || json['_id'] != null || json['id'] != null,
      );

  Map<String, dynamic> toApiPayload() => {
        'name': name,
        'calories': calories,
        'protein': protein,
        'carbs': carbs,
        'fat': fat,
        'mealType': mealType,
        'consumedAt': consumedAt.toIso8601String(),
      };
}

class FoodCatalogItem {
  final String name;
  final String serving;
  final double calories;
  final double protein;
  final double carbs;
  final double fat;
  final String category;

  const FoodCatalogItem({
    required this.name,
    required this.serving,
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
    required this.category,
  });

  factory FoodCatalogItem.fromJson(Map<String, dynamic> json) => FoodCatalogItem(
        name: (json['name'] ?? '').toString(),
        serving: (json['serving'] ?? '100g').toString(),
        calories: (json['calories'] as num?)?.toDouble() ?? 0,
        protein: (json['protein'] as num?)?.toDouble() ?? 0,
        carbs: (json['carbs'] as num?)?.toDouble() ?? 0,
        fat: (json['fat'] as num?)?.toDouble() ?? 0,
        category: (json['category'] ?? 'general').toString(),
      );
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
    final macros = json['macroTargets'] is Map ? json['macroTargets'] as Map : json;
    return NutritionTargets(
      calories: (json['calories'] ?? json['dailyCalories'] as num?)?.toDouble() ?? 2400,
      protein: (macros['protein'] ?? json['dailyProtein'] as num?)?.toDouble() ?? 160,
      carbs: (macros['carbs'] ?? json['dailyCarbs'] as num?)?.toDouble() ?? 260,
      fat: (macros['fat'] ?? json['dailyFat'] as num?)?.toDouble() ?? 70,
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

  factory BodyMetricRecord.fromJson(Map<String, dynamic> json) => BodyMetricRecord(
        localId: (json['localId'] ?? json['_id'] ?? json['id'] ?? DateTime.now().millisecondsSinceEpoch).toString(),
        remoteId: (json['_id'] ?? json['id'])?.toString(),
        weight: (json['weight'] as num?)?.toDouble() ?? 70.0,
        bodyFatPercentage: (json['bodyFatPercentage'] as num?)?.toDouble(),
        notes: (json['notes'] ?? '').toString(),
        date: DateTime.tryParse((json['date'] ?? json['createdAt'] ?? '').toString()) ?? DateTime.now(),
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
        achievedAt: DateTime.tryParse((json['latestDate'] ?? json['achievedAt'] ?? '').toString()) ??
            DateTime.now(),
      );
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
  });

  factory ChatMessageRecord.fromJson(Map<String, dynamic> json) {
    final senderObj = json['sender'];
    final sId = senderObj is Map ? (senderObj['_id'] ?? senderObj['id'] ?? '').toString() : (json['senderId'] ?? senderObj ?? '').toString();
    final sName = senderObj is Map
        ? (senderObj['name'] ?? json['senderName'] ?? 'Athlete').toString()
        : (json['senderName'] ?? 'Athlete').toString();
    return ChatMessageRecord(
      localId: (json['clientMessageId'] ?? json['localId'] ?? json['_id'] ?? DateTime.now().millisecondsSinceEpoch).toString(),
      remoteId: json['_id']?.toString(),
      room: (json['room'] ?? 'general').toString(),
      senderId: sId,
      senderName: sName,
      message: (json['message'] ?? '').toString(),
      messageType: (json['messageType'] ?? 'text').toString(),
      createdAt: DateTime.tryParse((json['createdAt'] ?? json['timestamp'] ?? '').toString()) ??
          DateTime.now(),
      pending: json['pending'] == true,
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
      };
}

class CommunityCommentRecord {
  final String id;
  final String authorName;
  final String content;
  final DateTime createdAt;

  const CommunityCommentRecord({
    required this.id,
    required this.authorName,
    required this.content,
    required this.createdAt,
  });

  factory CommunityCommentRecord.fromJson(Map<String, dynamic> json) {
    final userObj = json['user'];
    return CommunityCommentRecord(
      id: (json['_id'] ?? json['id'] ?? '').toString(),
      authorName: userObj is Map ? (userObj['name'] ?? 'Athlete').toString() : (json['authorName'] ?? 'Athlete').toString(),
      content: (json['content'] ?? '').toString(),
      createdAt: DateTime.tryParse((json['createdAt'] ?? '').toString()) ?? DateTime.now(),
    );
  }
}

class CommunityPostRecord {
  final String localId;
  final String? remoteId;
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
    required this.authorName,
    required this.category,
    required this.content,
    required this.likesCount,
    this.likedByMe = false,
    this.comments = const [],
    required this.createdAt,
    this.pending = false,
  });

  factory CommunityPostRecord.fromJson(Map<String, dynamic> json, {String? currentUserId}) {
    final userObj = json['user'];
    final likesRaw = json['likes'];
    int likesCount = 0;
    bool liked = false;
    if (likesRaw is List) {
      likesCount = likesRaw.length;
      if (currentUserId != null) {
        liked = likesRaw.any((e) => (e is Map ? e['_id'] : e).toString() == currentUserId);
      }
    } else if (likesRaw is num) {
      likesCount = likesRaw.toInt();
    }
    final commentsList = (json['comments'] as List? ?? const [])
        .map((c) => CommunityCommentRecord.fromJson(Map<String, dynamic>.from(c as Map)))
        .toList();

    return CommunityPostRecord(
      localId: (json['localId'] ?? json['_id'] ?? DateTime.now().millisecondsSinceEpoch).toString(),
      remoteId: json['_id']?.toString(),
      authorName: userObj is Map ? (userObj['name'] ?? 'GRIND-X Athlete').toString() : (json['authorName'] ?? 'GRIND-X Athlete').toString(),
      category: (json['category'] ?? 'General').toString(),
      content: (json['content'] ?? '').toString(),
      likesCount: likesCount,
      likedByMe: liked,
      comments: commentsList,
      createdAt: DateTime.tryParse((json['createdAt'] ?? '').toString()) ?? DateTime.now(),
      pending: json['pending'] == true,
    );
  }
}

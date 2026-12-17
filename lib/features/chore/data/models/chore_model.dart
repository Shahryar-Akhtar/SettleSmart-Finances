import 'package:flutter/material.dart';
import '../../domain/entities/chore.dart';

class ChoreModel extends Chore {
  const ChoreModel({
    required super.id,
    required super.householdId,
    required super.title,
    super.description,
    required super.assignedTo,
    super.assignedToName,
    required super.rotationList,
    required super.frequency,
    required super.isCompleted,
    super.lastCompletedAt,
    required super.dueDate,
    super.reminderTime,
    required super.createdBy,
    required super.createdAt,
    required super.updatedAt,
  });

  static TimeOfDay? _parseTime(String? timeStr) {
    if (timeStr == null || timeStr.isEmpty) return null;
    final parts = timeStr.split(':');
    if (parts.length >= 2) {
      return TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1]));
    }
    return null;
  }

  static String? _formatTime(TimeOfDay? time) {
    if (time == null) return null;
    return '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
  }

  factory ChoreModel.fromSupabase(Map<String, dynamic> json) {
    return ChoreModel(
      id: json['id'] as String? ?? '',
      householdId: json['household_id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      description: json['description'] as String?,
      assignedTo: json['assigned_to'] as String? ?? '',
      assignedToName: json['assigned_to_name'] as String?,
      rotationList: List<String>.from((json['rotation_list'] as Iterable?) ?? []),
      frequency: ChoreFrequency.values.firstWhere(
        (e) => e.name == json['frequency'],
        orElse: () => ChoreFrequency.once,
      ),
      isCompleted: json['is_completed'] as bool? ?? false,
      lastCompletedAt: json['last_completed_at'] != null
          ? DateTime.parse(json['last_completed_at'].toString())
          : null,
      dueDate: json['due_date'] != null ? DateTime.parse(json['due_date'].toString()) : DateTime.now(),
      reminderTime: _parseTime(json['reminder_time'] as String?),
      createdBy: json['created_by'] as String? ?? '',
      createdAt: json['created_at'] != null ? DateTime.parse(json['created_at'].toString()) : DateTime.now(),
      updatedAt: json['updated_at'] != null ? DateTime.parse(json['updated_at'].toString()) : DateTime.now(),
    );
  }

  Map<String, dynamic> toSupabase() {
    return {
      'id': id,
      'household_id': householdId,
      'title': title,
      'description': description,
      'assigned_to': assignedTo,
      'assigned_to_name': assignedToName,
      'rotation_list': rotationList,
      'frequency': frequency.name,
      'is_completed': isCompleted,
      'last_completed_at': lastCompletedAt?.toIso8601String(),
      'due_date': dueDate.toIso8601String(),
      'reminder_time': _formatTime(reminderTime),
      'created_by': createdBy,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  factory ChoreModel.fromJson(Map<dynamic, dynamic> json) {
    DateTime parseDate(dynamic date) {
      if (date is String) {
        try {
          return DateTime.parse(date);
        } catch (_) {}
      }
      return DateTime.now();
    }

    final rotListRaw = json['rotationList'] ?? json['rotation_list'];
    final rotList = (rotListRaw is Iterable)
        ? rotListRaw.map((e) => e.toString()).toList()
        : <String>[];

    final lastCompletedRaw = json['lastCompletedAt'] ?? json['last_completed_at'];

    return ChoreModel(
      id: json['id'] as String? ?? '',
      householdId: (json['householdId'] ?? json['household_id'] ?? '') as String,
      title: json['title'] as String? ?? '',
      description: json['description'] as String?,
      assignedTo: (json['assignedTo'] ?? json['assigned_to'] ?? '') as String,
      assignedToName: (json['assignedToName'] ?? json['assigned_to_name']) as String?,
      rotationList: rotList,
      frequency: ChoreFrequency.values.firstWhere(
        (e) => e.name == json['frequency'],
        orElse: () => ChoreFrequency.once,
      ),
      isCompleted: (json['isCompleted'] ?? json['is_completed']) as bool? ?? false,
      lastCompletedAt: lastCompletedRaw != null ? parseDate(lastCompletedRaw) : null,
      dueDate: parseDate(json['dueDate'] ?? json['due_date']),
      reminderTime: _parseTime((json['reminderTime'] ?? json['reminder_time']) as String?),
      createdBy: (json['createdBy'] ?? json['created_by'] ?? '') as String,
      createdAt: parseDate(json['createdAt'] ?? json['created_at']),
      updatedAt: parseDate(json['updatedAt'] ?? json['updated_at']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'householdId': householdId,
      'title': title,
      'description': description,
      'assignedTo': assignedTo,
      'assignedToName': assignedToName,
      'rotationList': rotationList,
      'frequency': frequency.name,
      'isCompleted': isCompleted,
      'lastCompletedAt': lastCompletedAt?.toIso8601String(),
      'dueDate': dueDate.toIso8601String(),
      'reminderTime': _formatTime(reminderTime),
      'createdBy': createdBy,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  factory ChoreModel.fromEntity(Chore chore) {
    return ChoreModel(
      id: chore.id,
      householdId: chore.householdId,
      title: chore.title,
      description: chore.description,
      assignedTo: chore.assignedTo,
      assignedToName: chore.assignedToName,
      rotationList: chore.rotationList,
      frequency: chore.frequency,
      isCompleted: chore.isCompleted,
      lastCompletedAt: chore.lastCompletedAt,
      dueDate: chore.dueDate,
      reminderTime: chore.reminderTime,
      createdBy: chore.createdBy,
      createdAt: chore.createdAt,
      updatedAt: chore.updatedAt,
    );
  }

  ChoreModel copyWithModel({
    String? id,
    String? householdId,
    String? title,
    String? description,
    String? assignedTo,
    String? assignedToName,
    List<String>? rotationList,
    ChoreFrequency? frequency,
    bool? isCompleted,
    DateTime? lastCompletedAt,
    DateTime? dueDate,
    TimeOfDay? reminderTime,
    String? createdBy,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return ChoreModel(
      id: id ?? this.id,
      householdId: householdId ?? this.householdId,
      title: title ?? this.title,
      description: description ?? this.description,
      assignedTo: assignedTo ?? this.assignedTo,
      assignedToName: assignedToName ?? this.assignedToName,
      rotationList: rotationList ?? this.rotationList,
      frequency: frequency ?? this.frequency,
      isCompleted: isCompleted ?? this.isCompleted,
      lastCompletedAt: lastCompletedAt ?? this.lastCompletedAt,
      dueDate: dueDate ?? this.dueDate,
      reminderTime: reminderTime ?? this.reminderTime,
      createdBy: createdBy ?? this.createdBy,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

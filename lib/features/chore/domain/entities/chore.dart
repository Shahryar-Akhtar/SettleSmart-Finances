import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart';

enum ChoreFrequency { once, daily, weekly, biweekly, monthly }

class Chore extends Equatable {
  final String id;
  final String householdId;
  final String title;
  final String? description;
  final String assignedTo;
  final String? assignedToName;
  final List<String> rotationList;
  final ChoreFrequency frequency;
  final bool isCompleted;
  final DateTime? lastCompletedAt;
  final DateTime dueDate;
  final TimeOfDay? reminderTime;
  final String createdBy;
  final DateTime createdAt;
  final DateTime updatedAt;

  const Chore({
    required this.id,
    required this.householdId,
    required this.title,
    this.description,
    required this.assignedTo,
    this.assignedToName,
    required this.rotationList,
    required this.frequency,
    required this.isCompleted,
    this.lastCompletedAt,
    required this.dueDate,
    this.reminderTime,
    required this.createdBy,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get isOverdue {
    if (isCompleted) return false;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final dueDay = DateTime(dueDate.year, dueDate.month, dueDate.day);
    return dueDay.isBefore(today);
  }

  bool get isDueToday {
    final now = DateTime.now();
    return dueDate.year == now.year &&
        dueDate.month == now.month &&
        dueDate.day == now.day;
  }

  Chore copyWith({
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
    return Chore(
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

  @override
  List<Object?> get props => [
        id,
        householdId,
        title,
        description,
        assignedTo,
        assignedToName,
        rotationList,
        frequency,
        isCompleted,
        lastCompletedAt,
        dueDate,
        reminderTime,
        createdBy,
        createdAt,
        updatedAt,
      ];
}


import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hive_ce/hive.dart';
import 'package:injectable/injectable.dart';
import 'package:homehq/core/services/chore_reminder_service.dart';
import 'package:homehq/features/budget/services/budget_service.dart';

import 'package:supabase_flutter/supabase_flutter.dart';

sealed class SettingsEvent extends Equatable {
  const SettingsEvent();
  @override
  List<Object> get props => [];
}

class UpdateCurrency extends SettingsEvent {
  final String currencyCode;
  const UpdateCurrency(this.currencyCode);
  @override
  List<Object> get props => [currencyCode];
}

class UpdateTheme extends SettingsEvent {
  final ThemeMode themeMode;
  const UpdateTheme(this.themeMode);
  @override
  List<Object> get props => [themeMode];
}

class UpdateNotifications extends SettingsEvent {
  final bool enabled;
  const UpdateNotifications(this.enabled);
  @override
  List<Object> get props => [enabled];
}

class SettingsState extends Equatable {
  final String currencyCode;
  final ThemeMode themeMode;
  final bool notificationsEnabled;

  const SettingsState({
    required this.currencyCode,
    required this.themeMode,
    required this.notificationsEnabled,
  });

  SettingsState copyWith({
    String? currencyCode,
    ThemeMode? themeMode,
    bool? notificationsEnabled,
  }) {
    return SettingsState(
      currencyCode: currencyCode ?? this.currencyCode,
      themeMode: themeMode ?? this.themeMode,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
    );
  }

  @override
  List<Object> get props => [currencyCode, themeMode, notificationsEnabled];
}

@injectable
class SettingsBloc extends Bloc<SettingsEvent, SettingsState> {
  final Box<dynamic> _box;

  SettingsBloc(@Named('settingsBox') this._box) : super(SettingsState(
    currencyCode: _box.get('currencyCode', defaultValue: 'USD') as String,
    themeMode: ThemeMode.values[_box.get('themeMode', defaultValue: 0) as int],
    notificationsEnabled: _box.get('notificationsEnabled', defaultValue: true) as bool,
  )) {
    on<UpdateCurrency>((event, emit) async {
      await _box.put('currencyCode', event.currencyCode);
      BudgetService.clearCache();
      emit(state.copyWith(currencyCode: event.currencyCode));

      try {
        final client = Supabase.instance.client;
        final currentUserId = client.auth.currentUser?.id;
        if (currentUserId != null) {
          await client
              .from('households')
              .update({'currency': event.currencyCode})
              .eq('created_by', currentUserId)
              .ilike('name', 'personal');
        }
      } catch (e) {
        debugPrint('Failed to sync personal household currency: $e');
      }
    });

    on<UpdateTheme>((event, emit) {
      _box.put('themeMode', event.themeMode.index);
      emit(state.copyWith(themeMode: event.themeMode));
    });

    on<UpdateNotifications>((event, emit) async {
      await _box.put('notificationsEnabled', event.enabled);
      emit(state.copyWith(notificationsEnabled: event.enabled));
      if (!event.enabled) {
        await ChoreReminderService.cancelAllReminders();
      } else {
        await ChoreReminderService.syncAllHouseholdReminders();
      }
    });
  }
}

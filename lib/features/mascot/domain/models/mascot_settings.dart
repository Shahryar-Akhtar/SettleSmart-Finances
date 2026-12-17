import 'package:equatable/equatable.dart';

class MascotSettings extends Equatable {
  final String name;
  final bool soundEnabled;
  final double volume;
  final bool hapticEnabled;
  final bool idleAnticsEnabled;
  final bool moodFollowsBudget;
  final bool reduceMotion;

  const MascotSettings({
    this.name = 'Notey',
    this.soundEnabled = true,
    this.volume = 1.0,
    this.hapticEnabled = true,
    this.idleAnticsEnabled = true,
    this.moodFollowsBudget = true,
    this.reduceMotion = false,
  });

  MascotSettings copyWith({
    String? name,
    bool? soundEnabled,
    double? volume,
    bool? hapticEnabled,
    bool? idleAnticsEnabled,
    bool? moodFollowsBudget,
    bool? reduceMotion,
  }) {
    return MascotSettings(
      name: name ?? this.name,
      soundEnabled: soundEnabled ?? this.soundEnabled,
      volume: volume ?? this.volume,
      hapticEnabled: hapticEnabled ?? this.hapticEnabled,
      idleAnticsEnabled: idleAnticsEnabled ?? this.idleAnticsEnabled,
      moodFollowsBudget: moodFollowsBudget ?? this.moodFollowsBudget,
      reduceMotion: reduceMotion ?? this.reduceMotion,
    );
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'soundEnabled': soundEnabled,
        'volume': volume,
        'hapticEnabled': hapticEnabled,
        'idleAnticsEnabled': idleAnticsEnabled,
        'moodFollowsBudget': moodFollowsBudget,
        'reduceMotion': reduceMotion,
      };

  factory MascotSettings.fromJson(Map<String, dynamic> json) {
    return MascotSettings(
      name: json['name'] as String? ?? 'Notey',
      soundEnabled: json['soundEnabled'] as bool? ?? true,
      volume: (json['volume'] as num?)?.toDouble() ?? 0.35,
      hapticEnabled: json['hapticEnabled'] as bool? ?? true,
      idleAnticsEnabled: json['idleAnticsEnabled'] as bool? ?? true,
      moodFollowsBudget: json['moodFollowsBudget'] as bool? ?? true,
      reduceMotion: json['reduceMotion'] as bool? ?? false,
    );
  }

  @override
  List<Object?> get props => [
        name,
        soundEnabled,
        volume,
        hapticEnabled,
        idleAnticsEnabled,
        moodFollowsBudget,
        reduceMotion,
      ];
}

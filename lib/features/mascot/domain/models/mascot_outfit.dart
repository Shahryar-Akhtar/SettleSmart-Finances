import 'package:equatable/equatable.dart';
import 'mascot_enums.dart';

class MascotOutfit extends Equatable {
  final HeadAccessory head;
  final FaceAccessory face;
  final BodyOutfit outfit;
  final ExtraAccessory extra;
  final int scarfPaletteIndex;

  const MascotOutfit({
    this.head = HeadAccessory.none,
    this.face = FaceAccessory.none,
    this.outfit = BodyOutfit.none,
    this.extra = ExtraAccessory.none,
    this.scarfPaletteIndex = 0,
  });

  ScarfColorPalette get scarfPalette {
    if (scarfPaletteIndex >= 0 && scarfPaletteIndex < ScarfColorPalette.options.length) {
      return ScarfColorPalette.options[scarfPaletteIndex];
    }
    return ScarfColorPalette.options[0];
  }

  MascotOutfit copyWith({
    HeadAccessory? head,
    FaceAccessory? face,
    BodyOutfit? outfit,
    ExtraAccessory? extra,
    int? scarfPaletteIndex,
  }) {
    return MascotOutfit(
      head: head ?? this.head,
      face: face ?? this.face,
      outfit: outfit ?? this.outfit,
      extra: extra ?? this.extra,
      scarfPaletteIndex: scarfPaletteIndex ?? this.scarfPaletteIndex,
    );
  }

  Map<String, dynamic> toJson() => {
        'head': head.id,
        'face': face.id,
        'outfit': outfit.id,
        'extra': extra.id,
        'scarfPaletteIndex': scarfPaletteIndex,
      };

  factory MascotOutfit.fromJson(Map<String, dynamic> json) {
    final head = HeadAccessory.fromId(json['head'] as String?);
    final face = FaceAccessory.fromId(json['face'] as String?);
    BodyOutfit outfit = BodyOutfit.fromId(json['outfit'] as String?);
    final extra = ExtraAccessory.values.firstWhere(
      (e) => e.id == json['extra'],
      orElse: () => ExtraAccessory.none,
    );
    if (outfit == BodyOutfit.none && extra == ExtraAccessory.winterScarf) {
      outfit = BodyOutfit.scarf;
    }
    return MascotOutfit(
      head: head,
      face: face,
      outfit: outfit,
      extra: extra,
      scarfPaletteIndex: (json['scarfPaletteIndex'] as num?)?.toInt() ?? 0,
    );
  }

  @override
  List<Object?> get props => [head, face, outfit, extra, scarfPaletteIndex];
}

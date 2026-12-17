import 'package:flutter/material.dart';

/// Moods Notey can express based on user budget and time of day.
enum MascotMood {
  happy,
  worried,
  sleepy,
  celebrate;

  String get displayName {
    switch (this) {
      case MascotMood.happy:
        return 'Happy';
      case MascotMood.worried:
        return 'Worried';
      case MascotMood.sleepy:
        return 'Sleepy';
      case MascotMood.celebrate:
        return 'Celebrating';
    }
  }

  Color get color {
    switch (this) {
      case MascotMood.happy:
        return const Color(0xFF7FD67A);
      case MascotMood.worried:
        return const Color(0xFFF2B45A);
      case MascotMood.sleepy:
        return const Color(0xFF35508F);
      case MascotMood.celebrate:
        return const Color(0xFFF6DFA4);
    }
  }
}

/// Eye shapes rendered on Notey's face.
enum EyeVariant {
  normal,
  happy,
  closed,
  sleepy,
  dizzy,
  heart,
}

/// Mouth shapes rendered on Notey's face.
enum MouthVariant {
  smile,
  big,
  o,
  chomp,
  worry,
  flat,
  soft,
}

/// Rarity tiers for wardrobe accessories.
enum ItemRarity {
  common,
  rare,
  legendary;

  String get label {
    switch (this) {
      case ItemRarity.common:
        return 'Common';
      case ItemRarity.rare:
        return 'Rare';
      case ItemRarity.legendary:
        return 'Legendary';
    }
  }

  Color get color {
    switch (this) {
      case ItemRarity.common:
        return const Color(0xFF7A8A84);
      case ItemRarity.rare:
        return const Color(0xFF5AB0FF);
      case ItemRarity.legendary:
        return const Color(0xFFCFA44E);
    }
  }
}

/// Head accessories unlocked via habits, streaks, or celebrations.
enum HeadAccessory {
  none(id: 'none', label: 'None', rarity: ItemRarity.common, requiredStreak: 0, unlockRequirement: null),
  crown(id: 'crown', label: 'Gold Crown', rarity: ItemRarity.legendary, requiredStreak: 30, unlockRequirement: '30-day streak'),
  top(id: 'top', label: 'Top Hat', rarity: ItemRarity.legendary, requiredStreak: 14, unlockRequirement: '14-day streak'),
  grad(id: 'grad', label: 'Graduation Cap', rarity: ItemRarity.rare, requiredStreak: 3, unlockRequirement: '3-day streak'),
  party(id: 'party', label: 'Party Hat', rarity: ItemRarity.common, requiredStreak: 0, unlockRequirement: null),
  wiz(id: 'wiz', label: 'Wizard Hat', rarity: ItemRarity.rare, requiredStreak: 3, unlockRequirement: '3-day streak'),
  cow(id: 'cow', label: 'Cowboy Hat', rarity: ItemRarity.common, requiredStreak: 0, unlockRequirement: null),
  bean(id: 'bean', label: 'Cosy Beanie', rarity: ItemRarity.common, requiredStreak: 0, unlockRequirement: null),
  night(id: 'night', label: 'Night Cap', rarity: ItemRarity.common, requiredStreak: 0, unlockRequirement: null),
  herit(id: 'herit', label: 'Heritage Cap', rarity: ItemRarity.rare, requiredStreak: 3, unlockRequirement: '3-day streak'),
  chef(id: 'chef', label: 'Chef Hat', rarity: ItemRarity.common, requiredStreak: 0, unlockRequirement: null),
  flow(id: 'flow', label: 'Flower Crown', rarity: ItemRarity.rare, requiredStreak: 5, unlockRequirement: '5-day streak'),
  halo(id: 'halo', label: 'Halo', rarity: ItemRarity.legendary, requiredStreak: 45, unlockRequirement: '45-day streak'),
  phones(id: 'phones', label: 'Headphones', rarity: ItemRarity.rare, requiredStreak: 5, unlockRequirement: '5-day streak'),

  // Legacy mappings for backwards compatibility
  santa(id: 'santa', label: 'Santa hat', rarity: ItemRarity.common, requiredStreak: 0, unlockRequirement: 'Christmas'),
  witch(id: 'witch', label: 'Witch hat', rarity: ItemRarity.rare, requiredStreak: 3, unlockRequirement: '3-day streak'),
  topHat(id: 'topHat', label: 'Top hat', rarity: ItemRarity.legendary, requiredStreak: 14, unlockRequirement: '14-day streak'),
  beanie(id: 'beanie', label: 'Cozy beanie', rarity: ItemRarity.common, requiredStreak: 0, unlockRequirement: null),
  hat(id: 'hat', label: 'Party hat', rarity: ItemRarity.common, requiredStreak: 0, unlockRequirement: null),
  eid(id: 'eid', label: 'Eid cap', rarity: ItemRarity.rare, requiredStreak: 3, unlockRequirement: '3-day streak'),
  sleep(id: 'sleep', label: 'Night cap', rarity: ItemRarity.common, requiredStreak: 0, unlockRequirement: null);

  final String id;
  final String label;
  final ItemRarity rarity;
  final int requiredStreak;
  final String? unlockRequirement;

  const HeadAccessory({
    required this.id,
    required this.label,
    this.rarity = ItemRarity.common,
    this.requiredStreak = 0,
    required this.unlockRequirement,
  });

  bool get isLockedByDefault => requiredStreak > 0;

  HeadAccessory get canonical {
    switch (this) {
      case HeadAccessory.topHat:
        return HeadAccessory.top;
      case HeadAccessory.hat:
        return HeadAccessory.party;
      case HeadAccessory.beanie:
        return HeadAccessory.bean;
      case HeadAccessory.sleep:
        return HeadAccessory.night;
      case HeadAccessory.eid:
        return HeadAccessory.herit;
      case HeadAccessory.witch:
        return HeadAccessory.wiz;
      default:
        return this;
    }
  }

  static const List<HeadAccessory> wardrobeHats = [
    crown,
    top,
    grad,
    party,
    wiz,
    cow,
    bean,
    night,
    herit,
    chef,
    flow,
    halo,
    phones,
  ];

  static HeadAccessory fromId(String? id) {
    if (id == null || id.isEmpty) return HeadAccessory.none;
    return HeadAccessory.values.firstWhere(
      (e) => e.id == id,
      orElse: () => HeadAccessory.none,
    );
  }
}

/// Eyewear accessories.
enum FaceAccessory {
  none(id: 'none', label: 'None', rarity: ItemRarity.common, requiredStreak: 0, unlockRequirement: null),
  round(id: 'round', label: 'Round Glasses', rarity: ItemRarity.common, requiredStreak: 0, unlockRequirement: null),
  sun(id: 'sun', label: 'Sunglasses', rarity: ItemRarity.common, requiredStreak: 0, unlockRequirement: null),
  avi(id: 'avi', label: 'Gold Aviators', rarity: ItemRarity.legendary, requiredStreak: 14, unlockRequirement: '14-day streak'),
  heart(id: 'heart', label: 'Heart Glasses', rarity: ItemRarity.rare, requiredStreak: 5, unlockRequirement: '5-day streak'),
  star(id: 'star', label: 'Star Shades', rarity: ItemRarity.rare, requiredStreak: 5, unlockRequirement: '5-day streak'),
  mono(id: 'mono', label: 'Gold Monocle', rarity: ItemRarity.legendary, requiredStreak: 21, unlockRequirement: '21-day streak'),
  d3(id: 'd3', label: '3D Glasses', rarity: ItemRarity.common, requiredStreak: 0, unlockRequirement: null),
  mask(id: 'mask', label: 'Masquerade', rarity: ItemRarity.legendary, requiredStreak: 30, unlockRequirement: '30-day streak'),
  must(id: 'must', label: 'Handlebar Moustache', rarity: ItemRarity.common, requiredStreak: 0, unlockRequirement: null),
  grou(id: 'grou', label: 'Disguise', rarity: ItemRarity.common, requiredStreak: 0, unlockRequirement: null),
  cat(id: 'cat', label: 'Cat Whiskers', rarity: ItemRarity.common, requiredStreak: 0, unlockRequirement: null),
  patch(id: 'patch', label: 'Pirate Patch', rarity: ItemRarity.common, requiredStreak: 0, unlockRequirement: null),
  vr(id: 'vr', label: 'VR Visor', rarity: ItemRarity.rare, requiredStreak: 5, unlockRequirement: '5-day streak'),

  // Legacy mappings for backwards compatibility
  shades(id: 'shades', label: 'Sunglasses', rarity: ItemRarity.common, requiredStreak: 0, unlockRequirement: null);

  final String id;
  final String label;
  final ItemRarity rarity;
  final int requiredStreak;
  final String? unlockRequirement;

  const FaceAccessory({
    required this.id,
    required this.label,
    this.rarity = ItemRarity.common,
    this.requiredStreak = 0,
    required this.unlockRequirement,
  });

  bool get isLockedByDefault => requiredStreak > 0;

  FaceAccessory get canonical => this == FaceAccessory.shades ? FaceAccessory.sun : this;

  static const List<FaceAccessory> wardrobeFace = [
    round,
    sun,
    avi,
    heart,
    star,
    mono,
    d3,
    mask,
    must,
    grou,
    cat,
    patch,
    vr,
  ];

  static FaceAccessory fromId(String? id) {
    if (id == null || id.isEmpty) return FaceAccessory.none;
    return FaceAccessory.values.firstWhere(
      (e) => e.id == id,
      orElse: () => FaceAccessory.none,
    );
  }
}

/// Outfits for Notey's body (with dual-layer support: back and front layers).
enum BodyOutfit {
  none(id: 'none', label: 'None', rarity: ItemRarity.common, requiredStreak: 0, unlockRequirement: null),
  bow(id: 'bow', label: 'Gold Bow Tie', rarity: ItemRarity.rare, requiredStreak: 7, unlockRequirement: '7-day streak'),
  tie(id: 'tie', label: 'Silk Necktie', rarity: ItemRarity.rare, requiredStreak: 7, unlockRequirement: '7-day streak'),
  tux(id: 'tux', label: 'Tuxedo', rarity: ItemRarity.legendary, requiredStreak: 21, unlockRequirement: '21-day streak'),
  scarf(id: 'scarf', label: 'Winter Scarf', rarity: ItemRarity.common, requiredStreak: 0, unlockRequirement: null),
  hood(id: 'hood', label: 'Hoodie', rarity: ItemRarity.common, requiredStreak: 0, unlockRequirement: null),
  cape(id: 'cape', label: 'Hero Cape', rarity: ItemRarity.legendary, requiredStreak: 30, unlockRequirement: '30-day streak'),
  vest(id: 'vest', label: 'Festive Waistcoat', rarity: ItemRarity.legendary, requiredStreak: 10, unlockRequirement: '10-day streak'),
  apron(id: 'apron', label: 'Chef Apron', rarity: ItemRarity.common, requiredStreak: 0, unlockRequirement: null),
  chain(id: 'chain', label: 'Gold Chain', rarity: ItemRarity.legendary, requiredStreak: 10, unlockRequirement: '10-day streak'),
  pack(id: 'pack', label: 'Explorer Backpack', rarity: ItemRarity.rare, requiredStreak: 7, unlockRequirement: '7-day streak'),
  wings(id: 'wings', label: 'Angel Wings', rarity: ItemRarity.legendary, requiredStreak: 45, unlockRequirement: '45-day streak'),
  life(id: 'life', label: 'Life Jacket', rarity: ItemRarity.common, requiredStreak: 0, unlockRequirement: null);

  final String id;
  final String label;
  final ItemRarity rarity;
  final int requiredStreak;
  final String? unlockRequirement;

  const BodyOutfit({
    required this.id,
    required this.label,
    this.rarity = ItemRarity.common,
    this.requiredStreak = 0,
    required this.unlockRequirement,
  });

  bool get isLockedByDefault => requiredStreak > 0;

  static const List<BodyOutfit> wardrobeOutfits = [
    bow,
    tie,
    tux,
    scarf,
    hood,
    cape,
    vest,
    apron,
    chain,
    pack,
    wings,
    life,
  ];

  static BodyOutfit fromId(String? id) {
    if (id == null || id.isEmpty) return BodyOutfit.none;
    if (id == 'winterScarf') return BodyOutfit.scarf;
    return BodyOutfit.values.firstWhere(
      (e) => e.id == id,
      orElse: () => BodyOutfit.none,
    );
  }
}

/// Extra items / seasonal attachments.
enum ExtraAccessory {
  none(id: 'none', label: 'None', unlockRequirement: null),
  winterScarf(id: 'winterScarf', label: 'Winter scarf', unlockRequirement: 'Holiday season'),
  pumpkin(id: 'pumpkin', label: 'Pumpkin badge', unlockRequirement: 'Halloween'),
  ramadan(id: 'ramadan', label: 'Ramadan lantern', unlockRequirement: 'Seasonal'),
  national(id: 'national', label: 'National-day scarf', unlockRequirement: 'Seasonal');

  final String id;
  final String label;
  final String? unlockRequirement;

  const ExtraAccessory({
    required this.id,
    required this.label,
    required this.unlockRequirement,
  });
}

/// Scarf color pairs for national day accessories.
class ScarfColorPalette {
  final Color primary;
  final Color stripe;
  final String name;

  const ScarfColorPalette({
    required this.primary,
    required this.stripe,
    required this.name,
  });

  static const List<ScarfColorPalette> options = [
    ScarfColorPalette(
      primary: Color(0xFF0F7A3D),
      stripe: Color(0xFFF5EFE0),
      name: 'Emerald & Ivory',
    ),
    ScarfColorPalette(
      primary: Color(0xFFD8453A),
      stripe: Color(0xFFF5EFE0),
      name: 'Crimson & Ivory',
    ),
    ScarfColorPalette(
      primary: Color(0xFF1C5AA8),
      stripe: Color(0xFFF6DFA4),
      name: 'Sapphire & Gold',
    ),
  ];
}

/// Individual animation states for Notey.
enum MascotAnimationType {
  idle('Idle breathing and floating'),
  giggle('Giggle squish with tickled mouth and cheeks'),
  wobble('Side-to-side playful wobble'),
  hop('Upward bounce hop with dynamic shadow'),
  shy('Blushing shy tilt with closed eyes'),
  wink('Playful wink shooting a gold spark'),
  twirl('Full horizontal spin in place'),
  wave('Right arm enthusiastic wave'),
  backflip('Acrobatic 360-degree backflip'),
  bellyCoin('Pop shiny gold coin out of belly slot'),
  dizzy('Spinning spiral dizzy eyes with orbiting stars'),
  hug('Fold arms inward with floating love hearts'),
  drag('Physics-based dangling while held by user'),
  land('Squash and stretch bounce upon landing on floor'),
  scanReceipt('Chomp receipt, chew 3 times, burp sparkle'),
  celebrate('Joyful jumps with fireworks & confetti burst'),
  yawn('Sleepy arm stretch with yawning mouth'),
  lookAround('Curious glance left, right, and center'),
  stretch('Full body arch and bilateral arm stretch'),
  twinsHug('The Twins leaning together in a celebratory hug');

  final String description;
  const MascotAnimationType(this.description);
}

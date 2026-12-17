import 'package:fpdart/fpdart.dart';
import 'package:homehq/core/error/exceptions.dart';
import 'package:homehq/core/error/failures.dart';
import 'package:injectable/injectable.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:homehq/core/services/network_info_service.dart';
import '../../domain/entities/household.dart';
import '../../domain/entities/household_member.dart';
import '../../domain/repositories/household_repository.dart';
import '../datasources/household_remote_data_source.dart';
import '../models/household_model.dart';
import '../models/household_member_model.dart';

@LazySingleton(as: HouseholdRepository)
class HouseholdRepositoryImpl implements HouseholdRepository {
  final HouseholdRemoteDataSource remoteDataSource;

  HouseholdRepositoryImpl(this.remoteDataSource);

  @override
  Future<Either<Failure, Household>> createHousehold(String name, String currency) async {
    try {
      final model = await remoteDataSource.createHousehold(name, currency);
      return Right(model);
    } on AuthException catch (e) {
      return Left(AuthFailure(message: e.message));
    } catch (e) {
      return Left(ServerFailure(message: e.toString()));
    }
  }

  @override
  Future<Either<Failure, Household>> joinHousehold(String inviteCode) async {
    try {
      final model = await remoteDataSource.joinHousehold(inviteCode);
      return Right(model);
    } on AuthException catch (e) {
      return Left(AuthFailure(message: e.message));
    } on ServerException catch (e) {
      return Left(ServerFailure(message: e.message));
    } catch (e) {
      return Left(ServerFailure(message: e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> addFriendToHousehold(String friendId, String householdId) async {
    try {
      await remoteDataSource.addFriendToHousehold(friendId, householdId);
      return const Right(null);
    } on ServerException catch (e) {
      return Left(ServerFailure(message: e.message));
    } catch (e) {
      return const Left(ServerFailure(message: 'Failed to add friend to household'));
    }
  }

  @override
  Future<Either<Failure, void>> deleteHousehold(String householdId) async {
    try {
      await remoteDataSource.deleteHousehold(householdId);
      return const Right(null);
    } catch (e) {
      return Left(ServerFailure(message: e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> leaveHousehold(String householdId, {bool keepExpenses = false, String? newAdminId}) async {
    try {
      await remoteDataSource.leaveHousehold(householdId, keepExpenses: keepExpenses, newAdminId: newAdminId);
      return const Right(null);
    } on AuthException catch (e) {
      return Left(AuthFailure(message: e.message));
    } catch (e) {
      return Left(ServerFailure(message: e.toString()));
    }
  }

  @override
  Future<Either<Failure, List<HouseholdMember>>> getHouseholdMembers(String householdId) async {
    final isOnline = NetworkInfoService.lastKnownOnline;
    if (!isOnline) {
      try {
        final box = Hive.box<dynamic>('settings_box');
        final raw = box.get('cached_members_$householdId');
        if (raw is List && raw.isNotEmpty) {
          final list = raw.map((item) => HouseholdMemberModel.fromJson(Map<String, dynamic>.from(item as Map))).toList();
          return Right(list);
        }
      } catch (_) {}
      return const Right([]);
    }

    try {
      final models = await remoteDataSource.getHouseholdMembers(householdId);
      try {
        final box = Hive.box<dynamic>('settings_box');
        final jsonList = models.map((m) => m.toJson()).toList();
        await box.put('cached_members_$householdId', jsonList);
      } catch (_) {}
      return Right(models);
    } catch (e) {
      try {
        final box = Hive.box<dynamic>('settings_box');
        final raw = box.get('cached_members_$householdId');
        if (raw is List && raw.isNotEmpty) {
          final list = raw.map((item) => HouseholdMemberModel.fromJson(Map<String, dynamic>.from(item as Map))).toList();
          return Right(list);
        }
      } catch (_) {}
      if (e is AuthException) {
        return Left(AuthFailure(message: e.message));
      }
      return Left(ServerFailure(message: e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> setActiveHousehold(String householdId) async {
    // 1. Immediately update Hive local cache (0ms)
    try {
      final box = Hive.box<dynamic>('settings_box');
      final profileRaw = box.get('cached_user_profile');
      if (profileRaw is Map) {
        final updated = Map<dynamic, dynamic>.from(profileRaw);
        updated['active_household_id'] = householdId;
        updated['activeHouseholdId'] = householdId;
        await box.put('cached_user_profile', updated);
      }
    } catch (_) {}

    // 2. If offline, succeed immediately without waiting
    final isOnline = NetworkInfoService.lastKnownOnline;
    if (!isOnline) {
      return const Right(null);
    }

    try {
      await remoteDataSource.setActiveHousehold(householdId);
      return const Right(null);
    } on AuthException catch (e) {
      return Left(AuthFailure(message: e.message));
    } catch (_) {
      return const Right(null);
    }
  }

  @override
  Stream<Either<Failure, Household>> watchHousehold(String householdId) {
    return remoteDataSource.watchHousehold(householdId).map<Either<Failure, Household>>(
      (model) => Right(model),
    ).handleError((Object error) {
      if (error is AuthException) {
        return Left<Failure, Household>(AuthFailure(message: error.message));
      }
      return Left<Failure, Household>(ServerFailure(message: error.toString()));
    });
  }

  static List<Household> _cachedHouseholds = [];

  List<Household> _loadHouseholdsFromCache() {
    try {
      final box = Hive.box<dynamic>('settings_box');
      final raw = box.get('cached_households');
      if (raw is List && raw.isNotEmpty) {
        final list = raw.map((item) => HouseholdModel.fromJson(Map<dynamic, dynamic>.from(item as Map))).toList();
        if (list.isNotEmpty) return list;
      }
      final profileRaw = box.get('cached_user_profile');
      if (profileRaw != null) {
        Map<dynamic, dynamic>? map;
        if (profileRaw is String) {
          try {
            map = Map<dynamic, dynamic>.from(
                (box.get('cached_user_profile') != null)
                    ? (HouseholdModel.fromJson({}).toJson())
                    : {});
          } catch (_) {}
        } else if (profileRaw is Map) {
          map = profileRaw;
        }
        if (map != null && map['id'] != null) {
          final activeHid = (map['active_household_id'] ?? map['activeHouseholdId'] ?? '') as String;
          final List<String> hhIds = ((map['household_ids'] ?? map['householdIds']) as List?)
              ?.map((e) => e.toString())
              .toList() ?? <String>[];
          final String fallbackId = activeHid.isNotEmpty
              ? activeHid
              : (hhIds.isNotEmpty ? hhIds.first : 'personal');
          final uid = (map['id'] ?? map['uid'] ?? '') as String;
          return [
            HouseholdModel(
              id: fallbackId,
              name: 'Personal',
              inviteCode: '',
              memberIds: uid.isNotEmpty ? [uid] : [],
              roles: uid.isNotEmpty ? {uid: 'admin'} : {},
              createdBy: uid,
              createdAt: DateTime.now(),
              updatedAt: DateTime.now(),
              currency: 'USD',
            ),
          ];
        }
      }
    } catch (_) {}
    return [];
  }

  @override
  Future<Either<Failure, List<Household>>> getUserHouseholds() async {
    final isOnline = NetworkInfoService.lastKnownOnline;
    if (!isOnline) {
      if (_cachedHouseholds.isNotEmpty) return Right(_cachedHouseholds);
      final fromCache = _loadHouseholdsFromCache();
      if (fromCache.isNotEmpty) {
        _cachedHouseholds = fromCache;
        return Right(fromCache);
      }
      return const Right([]);
    }

    try {
      final models = await remoteDataSource.getUserHouseholds();
      _cachedHouseholds = models;
      try {
        final box = Hive.box<dynamic>('settings_box');
        final jsonList = models.map((h) => h.toJson()).toList();
        await box.put('cached_households', jsonList);
      } catch (_) {}
      return Right(models);
    } catch (e) {
      if (_cachedHouseholds.isNotEmpty) return Right(_cachedHouseholds);
      final fromCache = _loadHouseholdsFromCache();
      if (fromCache.isNotEmpty) {
        _cachedHouseholds = fromCache;
        return Right(fromCache);
      }
      if (e is AuthException) {
        return Left(AuthFailure(message: e.message));
      }
      return Left(ServerFailure(message: e.toString()));
    }
  }
}




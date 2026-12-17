import 'package:fpdart/fpdart.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:injectable/injectable.dart';
import 'package:homehq/core/error/exceptions.dart';
import 'package:homehq/core/error/failures.dart';
import 'package:homehq/core/events/app_events.dart';
import '../../domain/entities/chore.dart';
import '../../domain/repositories/chore_repository.dart';
import '../datasources/chore_remote_data_source.dart';
import '../models/chore_model.dart';

@LazySingleton(as: ChoreRepository)
class ChoreRepositoryImpl implements ChoreRepository {
  final ChoreRemoteDataSource remoteDataSource;

  ChoreRepositoryImpl(this.remoteDataSource);

  @override
  Future<Either<Failure, void>> createChore(Chore chore) async {
    if (chore.householdId == 'demo') {
      try {
        final box = Hive.box('settings_box');
        final raw = box.get('cached_chores_demo');
        final List<Map<String, dynamic>> list = [];
        if (raw is List) {
          list.addAll(raw.map((item) => Map<String, dynamic>.from(item as Map)));
        }
        final model = ChoreModel.fromEntity(chore);
        list.removeWhere((item) => item['id'] == chore.id);
        list.add(model.toJson());
        await box.put('cached_chores_demo', list);
        AppEventBus.emit(const ChoresUpdatedEvent(householdId: 'demo'));
        return const Right(null);
      } catch (e) {
        return Left(ServerFailure(message: e.toString()));
      }
    }

    try {
      final model = ChoreModel.fromEntity(chore);
      await remoteDataSource.createChore(model);
      return const Right(null);
    } on ServerException catch (e) {
      return Left(ServerFailure(message: e.message));
    } catch (e) {
      return const Left(ServerFailure(message: 'An unexpected error occurred'));
    }
  }

  @override
  Future<Either<Failure, void>> updateChore(Chore chore) async {
    if (chore.householdId == 'demo') {
      try {
        final box = Hive.box('settings_box');
        final raw = box.get('cached_chores_demo');
        final List<Map<String, dynamic>> list = [];
        if (raw is List) {
          list.addAll(raw.map((item) => Map<String, dynamic>.from(item as Map)));
        }
        final model = ChoreModel.fromEntity(chore);
        final index = list.indexWhere((item) => item['id'] == chore.id);
        if (index != -1) {
          list[index] = model.toJson();
        } else {
          list.add(model.toJson());
        }
        await box.put('cached_chores_demo', list);
        AppEventBus.emit(const ChoresUpdatedEvent(householdId: 'demo'));
        return const Right(null);
      } catch (e) {
        return Left(ServerFailure(message: e.toString()));
      }
    }

    try {
      final model = ChoreModel.fromEntity(chore);
      await remoteDataSource.updateChore(model);
      return const Right(null);
    } on ServerException catch (e) {
      return Left(ServerFailure(message: e.message));
    } catch (e) {
      return const Left(ServerFailure(message: 'An unexpected error occurred'));
    }
  }

  @override
  Future<Either<Failure, void>> deleteChore(
      String householdId, String choreId) async {
    if (householdId == 'demo') {
      try {
        final box = Hive.box('settings_box');
        final raw = box.get('cached_chores_demo');
        if (raw is List) {
          final list = raw.map((item) => Map<String, dynamic>.from(item as Map)).where((item) => item['id'] != choreId).toList();
          await box.put('cached_chores_demo', list);
        }
        AppEventBus.emit(const ChoresUpdatedEvent(householdId: 'demo'));
        return const Right(null);
      } catch (e) {
        return Left(ServerFailure(message: e.toString()));
      }
    }

    try {
      await remoteDataSource.deleteChore(householdId, choreId);
      return const Right(null);
    } on ServerException catch (e) {
      return Left(ServerFailure(message: e.message));
    } catch (e) {
      return const Left(ServerFailure(message: 'An unexpected error occurred'));
    }
  }

  @override
  Future<Either<Failure, List<Chore>>> getChores(String householdId) async {
    if (householdId == 'demo') {
      try {
        final box = Hive.box('settings_box');
        final raw = box.get('cached_chores_demo');
        if (raw is List) {
          final chores = raw.map((item) => ChoreModel.fromJson(Map<String, dynamic>.from(item as Map))).toList();
          return Right(chores);
        }
        return const Right([]);
      } catch (e) {
        return const Right([]);
      }
    }

    try {
      final chores = await remoteDataSource.getChores(householdId);
      return Right(chores);
    } on ServerException catch (e) {
      return Left(ServerFailure(message: e.message));
    } catch (e) {
      return const Left(ServerFailure(message: 'An unexpected error occurred'));
    }
  }

  @override
  Stream<Either<Failure, List<Chore>>> watchChores(String householdId) {
    if (householdId == 'demo') {
      List<Chore> getDemoChores() {
        try {
          final box = Hive.box('settings_box');
          final raw = box.get('cached_chores_demo');
          if (raw is List) {
            return raw.map((item) => ChoreModel.fromJson(Map<String, dynamic>.from(item as Map))).toList();
          }
        } catch (_) {}
        return const [];
      }

      Stream<Either<Failure, List<Chore>>> demoStream() async* {
        yield Right<Failure, List<Chore>>(getDemoChores());
        await for (final event in AppEventBus.on<ChoresUpdatedEvent>()) {
          if (event.householdId == 'demo') {
            yield Right<Failure, List<Chore>>(getDemoChores());
          }
        }
      }

      return demoStream();
    }

    return remoteDataSource.watchChores(householdId).map((chores) {
      return Right<Failure, List<Chore>>(chores);
    }).handleError((error) {
      if (error is ServerException) {
        return Left<Failure, List<Chore>>(ServerFailure(message: error.message));
      }
      return const Left<Failure, List<Chore>>(
          ServerFailure(message: 'An unexpected error occurred'));
    });
  }

  @override
  Future<Either<Failure, void>> toggleChore(
      String householdId, String choreId, bool completed) async {
    if (householdId == 'demo') {
      try {
        final box = Hive.box('settings_box');
        final raw = box.get('cached_chores_demo');
        if (raw is List) {
          final list = raw.map((item) => Map<String, dynamic>.from(item as Map)).toList();
          final index = list.indexWhere((item) => item['id'] == choreId);
          if (index != -1) {
            list[index]['is_completed'] = completed;
            list[index]['isCompleted'] = completed;
            list[index]['last_completed_at'] = completed ? DateTime.now().toIso8601String() : null;
            await box.put('cached_chores_demo', list);
          }
        }
        AppEventBus.emit(const ChoresUpdatedEvent(householdId: 'demo'));
        return const Right(null);
      } catch (e) {
        return Left(ServerFailure(message: e.toString()));
      }
    }

    try {
      await remoteDataSource.toggleChore(householdId, choreId, completed);
      return const Right(null);
    } on ServerException catch (e) {
      return Left(ServerFailure(message: e.message));
    } catch (e) {
      return const Left(ServerFailure(message: 'An unexpected error occurred'));
    }
  }
}

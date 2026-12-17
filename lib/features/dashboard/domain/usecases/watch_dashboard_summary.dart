import 'package:fpdart/fpdart.dart';
import 'package:injectable/injectable.dart';
import 'package:homehq/core/error/failures.dart';
import 'package:homehq/features/dashboard/domain/entities/dashboard_summary.dart';
import 'package:homehq/features/dashboard/domain/repositories/dashboard_repository.dart';

@injectable
class WatchDashboardSummary {
  final DashboardRepository repository;

  WatchDashboardSummary(this.repository);

  Stream<Either<Failure, DashboardSummary>> call(String params) {
    return repository.watchDashboardSummary(params);
  }
}

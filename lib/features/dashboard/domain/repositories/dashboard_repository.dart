import 'package:fpdart/fpdart.dart';
import 'package:homehq/core/error/failures.dart';
import 'package:homehq/features/dashboard/domain/entities/dashboard_summary.dart';

abstract class DashboardRepository {
  Future<Either<Failure, DashboardSummary>> getDashboardSummary(String householdId);
  Stream<Either<Failure, DashboardSummary>> watchDashboardSummary(String householdId);
}

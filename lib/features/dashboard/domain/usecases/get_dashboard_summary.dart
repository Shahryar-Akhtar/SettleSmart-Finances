import 'package:fpdart/fpdart.dart';
import 'package:injectable/injectable.dart';
import 'package:homehq/core/error/failures.dart';
import 'package:homehq/core/usecases/usecase.dart';
import 'package:homehq/features/dashboard/domain/entities/dashboard_summary.dart';
import 'package:homehq/features/dashboard/domain/repositories/dashboard_repository.dart';

@injectable
class GetDashboardSummary implements UseCase<DashboardSummary, String> {
  final DashboardRepository repository;

  GetDashboardSummary(this.repository);

  @override
  Future<Either<Failure, DashboardSummary>> call(String params) async {
    return await repository.getDashboardSummary(params);
  }
}

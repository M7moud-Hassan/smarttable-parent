import 'package:dartz/dartz.dart';

import '../../../../core/errors/failure.dart';
import '../../data/models/removal_model.dart';
import '../entities/service_entities.dart';
import 'base_use_case.dart';

class SubmitRemovalUseCase extends BaseUseCase {
  const SubmitRemovalUseCase({required super.repo, required super.db});

  Future<Either<Failure, RemovalRequest>> call(RemovalRequestEntity entity) =>
      repo.calling(db: db.submitRemoval, entity: entity);
}

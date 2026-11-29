import 'package:dartz/dartz.dart';

import '../../../../core/errors/failure.dart';
import '../../data/models/removal_model.dart';
import '../entities/base_entity.dart';
import 'base_use_case.dart';

class WithdrawRemovalUseCase extends BaseUseCase {
  const WithdrawRemovalUseCase({required super.repo, required super.db});

  Future<Either<Failure, RemovalRequest>> call(IdEntity entity) =>
      repo.calling(db: db.withdrawRemoval, entity: entity);
}

import 'package:dartz/dartz.dart';

import '../../../../core/errors/failure.dart';
import '../../data/models/removal_model.dart';
import 'base_use_case.dart';

class GetRemovalFormUseCase extends BaseUseCase {
  const GetRemovalFormUseCase({required super.repo, required super.db});

  Future<Either<Failure, RemovalForm>> call() => repo.calling(db: db.removalForm);
}

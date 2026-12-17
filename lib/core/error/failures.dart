import 'package:equatable/equatable.dart';

sealed class Failure extends Equatable {
  final String message;
  final String? code;
  const Failure({required this.message, this.code});

  @override
  List<Object?> get props => [message, code];
}

final class ServerFailure extends Failure { 
  const ServerFailure({required super.message, super.code}); 
}

final class AuthFailure extends Failure { 
  const AuthFailure({required super.message, super.code}); 
}

final class ValidationFailure extends Failure { 
  const ValidationFailure({required super.message, super.code}); 
}

final class CacheFailure extends Failure { 
  const CacheFailure({required super.message, super.code}); 
}

final class NetworkFailure extends Failure { 
  const NetworkFailure({super.message = 'No internet connection', super.code = 'NO_NETWORK'}); 
}

final class PermissionFailure extends Failure { 
  const PermissionFailure({super.message = 'Permission denied', super.code = 'PERMISSION_DENIED'}); 
}

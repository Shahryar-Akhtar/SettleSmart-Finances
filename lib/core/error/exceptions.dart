class ServerException implements Exception {
  final String message;
  final String? code;
  const ServerException({required this.message, this.code});
  @override
  String toString() => message;
}

class CacheException implements Exception {
  final String message;
  final String? code;
  const CacheException({required this.message, this.code});
  @override
  String toString() => message;
}

class AuthException implements Exception {
  final String message;
  final String? code;
  const AuthException({required this.message, this.code});
  @override
  String toString() => message;
}

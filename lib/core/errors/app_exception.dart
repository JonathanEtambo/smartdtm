sealed class AppException implements Exception {
  const AppException(this.message);
  final String message;
  @override
  String toString() => message;
}

class NetworkException extends AppException {
  const NetworkException(super.message);
}

class TimeoutException extends AppException {
  const TimeoutException(super.message);
}

class ServerException extends AppException {
  const ServerException(super.message, this.statusCode);
  final int statusCode;
}

class InvalidResponseException extends AppException {
  const InvalidResponseException(super.message);
}

class MediaUnavailableException extends AppException {
  const MediaUnavailableException(super.message);
}

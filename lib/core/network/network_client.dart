import '../errors/app_exception.dart';

/// Minimal network client contract placeholder for future API integration.
///
/// No network endpoints are configured during the foundation phase.
abstract interface class NetworkClient {
  Future<T> get<T>(
    String path, {
    required T Function(Object? json) parser,
  });
}

/// Default unconfigured client that fails explicitly rather than returning fake data.
class UnconfiguredNetworkClient implements NetworkClient {
  const UnconfiguredNetworkClient();

  @override
  Future<T> get<T>(
    String path, {
    required T Function(Object? json) parser,
  }) {
    return Future<T>.error(
      const NetworkException('No API backend is configured yet.'),
    );
  }
}

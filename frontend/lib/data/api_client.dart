import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

abstract interface class TokenStorage {
  Future<String?> readAccessToken();
  Future<String?> readRefreshToken();
  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  });
  Future<void> clearTokens();
}

class SecureTokenStorage implements TokenStorage {
  SecureTokenStorage({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  static const _accessTokenKey = 'cultiva_access_token';
  static const _refreshTokenKey = 'cultiva_refresh_token';

  final FlutterSecureStorage _storage;
  String? _cachedAccessToken;
  String? _cachedRefreshToken;
  bool _accessLoaded = false;
  bool _refreshLoaded = false;
  Future<String?>? _accessReadInFlight;
  Future<String?>? _refreshReadInFlight;

  @override
  Future<String?> readAccessToken() {
    if (_accessLoaded) return Future.value(_cachedAccessToken);
    final pending = _accessReadInFlight;
    if (pending != null) return pending;

    final future = _storage
        .read(key: _accessTokenKey)
        .then((value) {
          _cachedAccessToken = value;
          _accessLoaded = true;
          return value;
        })
        .whenComplete(() => _accessReadInFlight = null);
    _accessReadInFlight = future;
    return future;
  }

  @override
  Future<String?> readRefreshToken() {
    if (_refreshLoaded) return Future.value(_cachedRefreshToken);
    final pending = _refreshReadInFlight;
    if (pending != null) return pending;

    final future = _storage
        .read(key: _refreshTokenKey)
        .then((value) {
          _cachedRefreshToken = value;
          _refreshLoaded = true;
          return value;
        })
        .whenComplete(() => _refreshReadInFlight = null);
    _refreshReadInFlight = future;
    return future;
  }

  @override
  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    _cachedAccessToken = accessToken;
    _accessLoaded = true;
    _cachedRefreshToken = refreshToken;
    _refreshLoaded = true;
    await Future.wait([
      _storage.write(key: _accessTokenKey, value: accessToken),
      _storage.write(key: _refreshTokenKey, value: refreshToken),
    ]);
  }

  @override
  Future<void> clearTokens() async {
    _cachedAccessToken = null;
    _accessLoaded = true;
    _cachedRefreshToken = null;
    _refreshLoaded = true;
    await Future.wait([
      _storage.delete(key: _accessTokenKey),
      _storage.delete(key: _refreshTokenKey),
    ]);
  }
}

class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode, this.code});

  factory ApiException.fromDio(DioException error) {
    final response = error.response;
    final body = response?.data;
    final messageValue = body is Map ? body['message'] : null;
    final message = switch (messageValue) {
      String value => value,
      List values => values.whereType<String>().join(' '),
      _ when response == null =>
        'No se pudo conectar con el servidor. Verifica la conexión y la URL de la API.',
      _ => 'Ocurrió un error al comunicarse con el servidor.',
    };
    final codeValue = body is Map ? body['codigo'] ?? body['code'] : null;
    return ApiException(
      message,
      statusCode: response?.statusCode,
      code: codeValue is String ? codeValue : null,
    );
  }

  final String message;
  final int? statusCode;
  final String? code;

  @override
  String toString() => message;
}

class ApiClient {
  factory ApiClient({TokenStorage? tokenStorage, Dio? dio, Dio? refreshDio}) {
    if (tokenStorage == null && dio == null && refreshDio == null) {
      return _shared ??= ApiClient._internal();
    }
    return ApiClient._internal(
      tokenStorage: tokenStorage,
      dio: dio,
      refreshDio: refreshDio,
    );
  }

  ApiClient._internal({TokenStorage? tokenStorage, Dio? dio, Dio? refreshDio})
    : tokenStorage = tokenStorage ?? SecureTokenStorage(),
      dio = dio ?? Dio(_buildBaseOptions()),
      refreshDio = refreshDio ?? Dio(_buildBaseOptions()) {
    this.dio.interceptors.add(
      _AuthInterceptor(
        dio: this.dio,
        refreshDio: this.refreshDio,
        tokenStorage: this.tokenStorage,
      ),
    );
  }

  static ApiClient? _shared;

  static const _connectTimeout = Duration(seconds: 25);
  static const _receiveTimeout = Duration(seconds: 65);

  static BaseOptions _buildBaseOptions() => BaseOptions(
    baseUrl: _apiBaseUrl,
    connectTimeout: _connectTimeout,
    receiveTimeout: _receiveTimeout,
    headers: const {'Accept': 'application/json'},
  );

  static const _configuredBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://localhost:3000/api/v1',
  );
  static bool get hasProductionBaseUrl {
    final uri = Uri.tryParse(_configuredBaseUrl.trim());
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host.isEmpty ||
        uri.hasQuery ||
        uri.hasFragment) {
      return false;
    }
    final host = uri.host.toLowerCase().replaceFirst(RegExp(r'\.$'), '');
    final reservedHost =
        host == 'localhost' ||
        host.endsWith('.localhost') ||
        host == 'test' ||
        host.endsWith('.test') ||
        host == 'example' ||
        host.endsWith('.example') ||
        host.endsWith('.invalid') ||
        host == 'example.com' ||
        host.endsWith('.example.com') ||
        host == 'ejemplo.com' ||
        host.endsWith('.ejemplo.com');
    final pathSegments =
        uri.pathSegments.where((segment) => segment.isNotEmpty).toList();
    return pathSegments.length >= 2 &&
        pathSegments[pathSegments.length - 2] == 'api' &&
        pathSegments.last == 'v1' &&
        !reservedHost;
  }

  static final _apiBaseUrl =
      _configuredBaseUrl.endsWith('/')
          ? _configuredBaseUrl
          : '$_configuredBaseUrl/';

  final Dio dio;
  final Dio refreshDio;
  final TokenStorage tokenStorage;
}

class _AuthInterceptor extends Interceptor {
  _AuthInterceptor({
    required this.dio,
    required this.refreshDio,
    required this.tokenStorage,
  });

  final Dio dio;
  final Dio refreshDio;
  final TokenStorage tokenStorage;
  Completer<String?>? _refreshCompleter;

  @override
  void onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final accessToken = await tokenStorage.readAccessToken();
    if (accessToken != null) {
      options.headers['Authorization'] = 'Bearer $accessToken';
    }
    handler.next(options);
  }

  @override
  void onError(DioException error, ErrorInterceptorHandler handler) async {
    if (error.response?.statusCode != 401 ||
        error.requestOptions.extra['skipAuthRefresh'] == true) {
      handler.next(error);
      return;
    }

    final currentAccessToken = await tokenStorage.readAccessToken();
    final sentAccessToken = error.requestOptions.headers['Authorization'];
    if (currentAccessToken != null &&
        sentAccessToken != 'Bearer $currentAccessToken') {
      await _retry(error.requestOptions, currentAccessToken, handler);
      return;
    }

    var completer = _refreshCompleter;
    if (completer == null) {
      completer = Completer<String?>();
      _refreshCompleter = completer;
      unawaited(_refreshTokens(completer));
    }

    final accessToken = await completer.future;
    if (accessToken == null) {
      handler.next(error);
      return;
    }
    await _retry(error.requestOptions, accessToken, handler);
  }

  Future<void> _refreshTokens(Completer<String?> completer) async {
    try {
      final refreshToken = await tokenStorage.readRefreshToken();
      if (refreshToken == null) {
        await tokenStorage.clearTokens();
        completer.complete(null);
        return;
      }

      final response = await refreshDio.post<Map<String, dynamic>>(
        'auth/refresh',
        data: {'refreshToken': refreshToken},
      );
      final accessToken = response.data?['accessToken'];
      final rotatedRefreshToken = response.data?['refreshToken'];
      if (accessToken is! String || rotatedRefreshToken is! String) {
        throw const FormatException('Respuesta inválida al renovar la sesión.');
      }
      await tokenStorage.saveTokens(
        accessToken: accessToken,
        refreshToken: rotatedRefreshToken,
      );
      completer.complete(accessToken);
    } on DioException catch (error) {
      if (error.response?.statusCode == 401) {
        await tokenStorage.clearTokens();
      }
      completer.complete(null);
    } on FormatException {
      completer.complete(null);
    } finally {
      if (identical(_refreshCompleter, completer)) {
        _refreshCompleter = null;
      }
    }
  }

  Future<void> _retry(
    RequestOptions request,
    String accessToken,
    ErrorInterceptorHandler handler,
  ) async {
    request
      ..headers['Authorization'] = 'Bearer $accessToken'
      ..extra['skipAuthRefresh'] = true;
    try {
      handler.resolve(await dio.fetch<dynamic>(request));
    } on DioException catch (error) {
      handler.next(error);
    }
  }
}

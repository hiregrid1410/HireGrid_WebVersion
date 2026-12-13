import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'api_config.dart';
import '../storage/token_storage.dart';
import '../../providers/app_providers.dart';

final realtimeServiceProvider = Provider<RealtimeService>((ref) {
  final service = RealtimeService(ref);
  service.initialize();
  ref.onDispose(() => service.dispose());
  return service;
});

class RealtimeService {
  final Ref _ref;
  HttpClient? _client;
  StreamSubscription<String>? _sub;
  bool _isDisposed = false;
  int _lastCursor = 0;
  Timer? _reconnectTimer;
  static const String _cursorPrefsKey = 'realtime_last_cursor';
  final StreamController<Map<String, dynamic>> _updateController =
      StreamController<Map<String, dynamic>>.broadcast();

  Stream<Map<String, dynamic>> get onUpdateAvailable => _updateController.stream;

  RealtimeService(this._ref);

  Future<void> initialize() async {
    final prefs = await SharedPreferences.getInstance();
    _lastCursor = prefs.getInt(_cursorPrefsKey) ?? 0;
    _connect();
  }

  /// Apply update when user taps "Update" on the live update popup
  Future<void> applyPendingUpdate() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('content_cache_companies_app_v2');
    await prefs.remove('content_cache_companies_app');
    await prefs.remove('content_cache_news_posts_app_v1');

    _ref.read(companiesForceRefreshProvider.notifier).state = true;
    _ref.read(newsForceRefreshProvider.notifier).state = true;
    _ref.invalidate(companiesListProvider);
    _ref.invalidate(newsListProvider);
    _ref.invalidate(currentMissionProvider);
    _ref.invalidate(leaderboardProvider);
    _ref.invalidate(branchesProvider);
    _ref.invalidate(plansListProvider);
    _ref.invalidate(continueLearningProvider);
    _ref.invalidate(subjectsProvider);
    _ref.invalidate(revisionSchedulesProvider);
    _ref.invalidate(notificationsListProvider);
  }

  /// Called when app resumes from background or opens fresh to ensure live data
  Future<void> syncOnResume() async {
    if (_isDisposed) return;
    final token = await _ref.read(tokenStorageProvider).readToken();
    if (token == null || token.isEmpty) return;

    _connect();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('content_cache_companies_app_v2');
    await prefs.remove('content_cache_companies_app');
    await prefs.remove('content_cache_news_posts_app_v1');

    _ref.read(companiesForceRefreshProvider.notifier).state = true;
    _ref.read(newsForceRefreshProvider.notifier).state = true;
    _ref.invalidate(companiesListProvider);
    _ref.invalidate(newsListProvider);
    _ref.invalidate(currentMissionProvider);
    _ref.invalidate(leaderboardProvider);
    _ref.invalidate(branchesProvider);
    _ref.invalidate(plansListProvider);
  }

  Future<void> _connect() async {
    if (_isDisposed || kIsWeb) return;

    _cleanup();

    try {
      final token = await _ref.read(tokenStorageProvider).readToken();
      if (token == null || token.isEmpty) return;
      final uri = Uri.parse(
        '${ApiConfig.baseUrl}/realtime/stream?platform=app${token != null ? '&token=${Uri.encodeComponent(token)}' : ''}${_lastCursor > 0 ? '&cursor=$_lastCursor' : ''}',
      );

      _client = HttpClient();
      final request = await _client!.getUrl(uri);
      request.headers.set('Accept', 'text/event-stream');
      request.headers.set('Cache-Control', 'no-cache');
      request.headers.set('x-platform', 'app');
      if (token != null) {
        request.headers.set('Authorization', 'Bearer $token');
      }

      final response = await request.close();

      if (response.statusCode == 200) {
        _sub = response
            .transform(utf8.decoder)
            .transform(const LineSplitter())
            .listen(
              _onLineReceived,
              onError: (error) {
                if (kDebugMode) {
                  debugPrint('[REALTIME] SSE connection error: $error');
                }
                _scheduleReconnect();
              },
              onDone: () {
                if (kDebugMode) {
                  debugPrint('[REALTIME] SSE stream closed by server');
                }
                _scheduleReconnect();
              },
              cancelOnError: true,
            );
      } else {
        _scheduleReconnect();
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[REALTIME] Connection failed: $e');
      }
      _scheduleReconnect();
    }
  }

  void _onLineReceived(String line) {
    if (line.startsWith('data: ')) {
      final dataStr = line.substring(6).trim();
      try {
        final Map<String, dynamic> event = jsonDecode(dataStr);
        _handleSyncEvent(event);
      } catch (e) {
        if (kDebugMode) {
          debugPrint('[REALTIME] JSON parse error on event: $e');
        }
      }
    }
  }

  Future<void> _handleSyncEvent(Map<String, dynamic> event) async {
    final prefs = await SharedPreferences.getInstance();
    if (event.containsKey('seq') && event['seq'] is int) {
      _lastCursor = event['seq'] as int;
      await prefs.setInt(_cursorPrefsKey, _lastCursor);
    }

    final entity = event['entity'] as String?;
    if (entity == null || entity == 'handshake') return;

    // Notify UI to show "Update Available" popup; when user clicks Update, applyPendingUpdate() runs
    if (!_updateController.isClosed) {
      _updateController.add(event);
    }
  }

  void _scheduleReconnect() {
    if (_isDisposed) return;
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(const Duration(seconds: 5), () {
      _connect();
    });
  }

  void _cleanup() {
    _sub?.cancel();
    _sub = null;
    _client?.close(force: true);
    _client = null;
  }

  void dispose() {
    _isDisposed = true;
    _reconnectTimer?.cancel();
    _updateController.close();
    _cleanup();
  }
}


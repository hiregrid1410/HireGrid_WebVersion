import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/network/dio_client.dart';
import '../../core/device/device_info_service.dart';
import '../../core/storage/token_storage.dart';
import '../models/user_model.dart';
import '../models/company_model.dart';
import '../models/module_model.dart';
import '../models/question_model.dart';
import '../models/mission_model.dart';
import '../models/plan_model.dart';
import '../models/device_model.dart';
import '../models/revision_model.dart';
import '../models/news_model.dart';
import '../repositories/app_repositories.dart';

// =========================================================
// 1. AUTH REPOSITORY (HTTP)
// =========================================================
class HttpAuthRepository implements AuthRepository {
  final DioClient _client;
  final TokenStorage _tokenStorage;
  final DeviceInfoService _deviceService;

  HttpAuthRepository(this._client, this._tokenStorage, this._deviceService);

  @override
  Future<UserModel> login(String emailOrMobile, String password) async {
    try {
      final deviceId = await _deviceService.getOrCreateDeviceId();
      final deviceName = await _deviceService.getDeviceName();
      final emailClean = emailOrMobile.trim().toLowerCase();

      final res = await _client.dio.post(
        '/auth/login',
        data: {
          'email': emailClean,
          'password': password,
          'isAdminLogin': false,
          'deviceId': deviceId,
          'deviceName': deviceName,
        },
      );

      final data = res.data;
      final token = data['token']?.toString() ?? '';
      final userMap = data['user'] as Map<String, dynamic>;

      await _tokenStorage.saveToken(token);
      await _tokenStorage.saveCachedUser(userMap);

      return UserModel.fromJson(userMap);
    } catch (e) {
      throw _client.mapDioException(e).message;
    }
  }

  @override
  Future<UserModel> signup({
    required String name,
    required String email,
    required String password,
    required String branch,
    required String semester,
  }) async {
    try {
      final res = await _client.dio.post(
        '/auth/signup',
        data: {
          'name': name.trim(),
          'email': email.trim().toLowerCase(),
          'password': password,
          'branch': branch,
          'semester': semester,
          'role': 'student',
        },
      );

      final data = res.data;
      final token = data['token']?.toString() ?? '';
      final userMap = data['user'] as Map<String, dynamic>;

      await _tokenStorage.saveToken(token);
      await _tokenStorage.saveCachedUser(userMap);

      return UserModel.fromJson(userMap);
    } catch (e) {
      throw _client.mapDioException(e).message;
    }
  }

  @override
  Future<bool> verifyOtp(String email, String otp) async {
    try {
      final res = await _client.dio.post(
        '/auth/verify-otp',
        data: {
          'email': email.trim().toLowerCase(),
          'otp': otp.trim(),
        },
      );
      return res.data['success'] == true;
    } catch (e) {
      throw _client.mapDioException(e).message;
    }
  }

  @override
  Future<bool> sendOtp(String email) async {
    try {
      final res = await _client.dio.post(
        '/auth/send-otp',
        data: {'email': email.trim().toLowerCase()},
      );
      return res.data['success'] == true;
    } catch (e) {
      throw _client.mapDioException(e).message;
    }
  }

  @override
  Future<bool> resendOtp(String email) async {
    try {
      final res = await _client.dio.post(
        '/auth/resend-otp',
        data: {'email': email.trim().toLowerCase()},
      );
      return res.data['success'] == true;
    } catch (e) {
      throw _client.mapDioException(e).message;
    }
  }

  @override
  Future<bool> sendPasswordReset(String email) async {
    try {
      final res = await _client.dio.post(
        '/auth/send-otp',
        data: {
          'email': email.trim().toLowerCase(),
        },
      );
      return res.data['success'] == true;
    } catch (e) {
      throw _client.mapDioException(e).message;
    }
  }

  @override
  Future<UserModel?> getCurrentUser() async {
    try {
      final cached = await _tokenStorage.readCachedUser();
      final token = await _tokenStorage.readToken();

      if (token == null || token.isEmpty) {
        return null;
      }

      // Background fresh fetch from /api/auth/me
      _fetchMeAndCache();

      if (cached != null) {
        return UserModel.fromJson(cached);
      }

      final res = await _client.dio.get('/auth/me');
      if (res.data['user'] != null) {
        final userMap = res.data['user'] as Map<String, dynamic>;
        await _tokenStorage.saveCachedUser(userMap);
        return UserModel.fromJson(userMap);
      }
      return null;
    } catch (e) {
      final cached = await _tokenStorage.readCachedUser();
      if (cached != null) {
        return UserModel.fromJson(cached);
      }
      return null;
    }
  }

  Future<void> _fetchMeAndCache() async {
    try {
      final res = await _client.dio.get('/auth/me');
      if (res.data['user'] != null) {
        final userMap = res.data['user'] as Map<String, dynamic>;
        await _tokenStorage.saveCachedUser(userMap);
      }
    } catch (_) {}
  }

  @override
  Future<void> logout() async {
    await _tokenStorage.clearSession();
  }
}

// =========================================================
// 2. COMPANY REPOSITORY (HTTP with In-Memory + Disk Cache)
// =========================================================
class HttpCompanyRepository implements CompanyRepository {
  final DioClient _client;
  static const String _cacheKey = 'content_cache_companies_app_v2';

  List<CompanyModel>? _memoryCache;
  DateTime? _lastFetchTime;
  static const Duration _cacheTtl = Duration(minutes: 5);

  HttpCompanyRepository(this._client);

  @override
  Future<List<CompanyModel>> getCompanies({String? filter, bool forceRefresh = false}) async {
    // 1. Fast in-memory cache return (< 0.1ms)
    if (!forceRefresh && _memoryCache != null && _lastFetchTime != null) {
      if (DateTime.now().difference(_lastFetchTime!) < _cacheTtl) {
        var cached = _memoryCache!;
        if (filter == 'premium') {
          return cached.where((c) => c.tier == CompanyTier.premium).toList();
        } else if (filter == 'free') {
          return cached.where((c) => c.tier == CompanyTier.free).toList();
        }
        return cached;
      }
    }

    final prefs = await SharedPreferences.getInstance();

    try {

      final res = await _client.deduplicatedGet('/companies');
      if (res.data['companies'] is List) {
        final list = res.data['companies'] as List;

        var companies = list
            .map((c) => CompanyModel.fromJson(c as Map<String, dynamic>))
            .where((c) => c.platform == 'app' || c.platform == 'both')
            .toList();

        // Platform-specific cache: Store ONLY filtered app + both content
        await prefs.setString(_cacheKey, jsonEncode(companies.map((c) => c.toJson()).toList()));
        _memoryCache = companies;
        _lastFetchTime = DateTime.now();

        if (filter == 'premium') {
          return companies.where((c) => c.tier == CompanyTier.premium).toList();
        } else if (filter == 'free') {
          return companies.where((c) => c.tier == CompanyTier.free).toList();
        }
        return companies;
      }
    } catch (e) {
      if (_memoryCache != null) {
        var companies = _memoryCache!.where((c) => c.platform == 'app' || c.platform == 'both').toList();
        if (filter == 'premium') {
          return companies.where((c) => c.tier == CompanyTier.premium).toList();
        } else if (filter == 'free') {
          return companies.where((c) => c.tier == CompanyTier.free).toList();
        }
        return companies;
      }

      final cachedStr = prefs.getString(_cacheKey);
      if (cachedStr != null) {
        final list = jsonDecode(cachedStr) as List;
        var companies = list
            .map((c) => CompanyModel.fromJson(c as Map<String, dynamic>))
            .where((c) => c.platform == 'app' || c.platform == 'both')
            .toList();
        _memoryCache = companies;
        if (filter == 'premium') {
          return companies.where((c) => c.tier == CompanyTier.premium).toList();
        } else if (filter == 'free') {
          return companies.where((c) => c.tier == CompanyTier.free).toList();
        }
        return companies;
      }
      throw _client.mapDioException(e).message;
    }

    return [];
  }

  @override
  Future<CompanyModel?> getCompanyById(String id) async {
    try {
      final companies = await getCompanies();
      final matches = companies.where((c) => c.id == id && (c.platform == 'app' || c.platform == 'both')).toList();
      return matches.isNotEmpty ? matches.first : null;
    } catch (e) {
      throw _client.mapDioException(e).message;
    }
  }

  @override
  Future<List<ModuleTestModel>> getCompanyAssessments(String companyId) async {
    try {
      final res = await _client.dio.get('/modules', queryParameters: {'where_parentId': '==:$companyId'});
      if (res.data['modules'] is List) {
        final list = res.data['modules'] as List;
        return list
            .map((m) => ModuleTestModel.fromJson(m as Map<String, dynamic>))
            .where((m) => m.platform == 'app' || m.platform == 'both')
            .toList();
      }
    } catch (e) {
      throw _client.mapDioException(e).message;
    }
    return [];
  }
}

// =========================================================
// 3. MODULE REPOSITORY (HTTP with In-Memory + Disk Cache)
// =========================================================
class HttpModuleRepository implements ModuleRepository {
  final DioClient _client;
  static const String _branchesCacheKey = 'content_cache_branches_app_v2';

  List<BranchModel>? _branchesMemoryCache;
  final Map<String, List<SubjectModel>> _subjectsMemoryCache = {};
  final Map<String, List<ModuleModel>> _modulesMemoryCache = {};
  DateTime? _branchesLastFetch;
  static const Duration _cacheTtl = Duration(minutes: 5);

  HttpModuleRepository(this._client);

  final Map<String, List<TopicModel>> _topicsMemoryCache = {};

  @override
  Future<List<BranchModel>> getBranches({bool forceRefresh = false}) async {
    if (!forceRefresh && _branchesMemoryCache != null && _branchesLastFetch != null) {
      if (DateTime.now().difference(_branchesLastFetch!) < _cacheTtl) {
        return _branchesMemoryCache!;
      }
    }

    final prefs = await SharedPreferences.getInstance();

    try {
      final List<BranchModel> combinedBranches = [];
      final Set<String> seenKeys = {};

      // 1. Fetch root hierarchy branch nodes matching website's StudentHierarchyView
      try {
        final res = await _client.deduplicatedGet('/hierarchy-nodes');
        if (res.data['nodes'] is List) {
          final nodes = res.data['nodes'] as List;
          for (final b in nodes) {
            final map = b as Map<String, dynamic>;
            final parentId = map['parentId'] ?? map['parent_id'];
            final type = map['type']?.toString();
            final isRoot = parentId == null || parentId.toString().isEmpty || parentId == 'null';
            if (isRoot && (type == 'general_branch' || type == null || type.isEmpty)) {
              final bm = BranchModel.fromJson(map);
              if (bm.platform == 'app' || bm.platform == 'both') {
                final key = bm.name.trim().toUpperCase();
                if (seenKeys.add(key)) {
                  combinedBranches.add(bm);
                }
              }
            }
          }
        }
      } catch (_) {}

      // 2. Fallback to /branches/active only if hierarchy nodes are empty
      if (combinedBranches.isEmpty) {
        try {
          final bRes = await _client.deduplicatedGet('/branches/active');
          if (bRes.data['branches'] is List) {
            for (final b in bRes.data['branches'] as List) {
              final bm = BranchModel.fromJson(b as Map<String, dynamic>);
              if (bm.platform == 'app' || bm.platform == 'both') {
                final key = bm.name.trim().toUpperCase();
                if (seenKeys.add(key)) {
                  combinedBranches.add(bm);
                }
              }
            }
          }
        } catch (_) {}
      }

      if (combinedBranches.isNotEmpty) {
        await prefs.setString(_branchesCacheKey, jsonEncode(combinedBranches.map((b) => b.toJson()).toList()));
        _branchesMemoryCache = combinedBranches;
        _branchesLastFetch = DateTime.now();
        return combinedBranches;
      }
    } catch (e) {
      if (_branchesMemoryCache != null) return _branchesMemoryCache!;

      final cachedStr = prefs.getString(_branchesCacheKey);
      if (cachedStr != null) {
        final list = jsonDecode(cachedStr) as List;
        final branches = list
            .map((b) => BranchModel.fromJson(b as Map<String, dynamic>))
            .where((b) => b.platform == 'app' || b.platform == 'both')
            .toList();
        _branchesMemoryCache = branches;
        return branches;
      }
      throw _client.mapDioException(e).message;
    }
    return [];
  }

  @override
  Future<List<SubjectModel>> getSubjectsByBranch(String branchId, {bool forceRefresh = false}) async {
    if (!forceRefresh && _subjectsMemoryCache.containsKey(branchId)) {
      return _subjectsMemoryCache[branchId]!;
    }

    try {
      final res = await _client.deduplicatedGet('/hierarchy-nodes', queryParameters: {'where_parentId': '==:$branchId'});
      if (res.data['nodes'] is List) {
        final list = res.data['nodes'] as List;
        final subjects = list
            .map((s) => SubjectModel.fromJson(s as Map<String, dynamic>))
            .where((s) => s.platform == 'app' || s.platform == 'both')
            .toList();
        _subjectsMemoryCache[branchId] = subjects;
        return subjects;
      }
    } catch (e) {
      if (_subjectsMemoryCache.containsKey(branchId)) {
        return _subjectsMemoryCache[branchId]!;
      }
      throw _client.mapDioException(e).message;
    }
    return [];
  }

  @override
  Future<List<TopicModel>> getTopicsBySubject(String subjectId, {bool forceRefresh = false}) async {
    if (!forceRefresh && _topicsMemoryCache.containsKey(subjectId)) {
      return _topicsMemoryCache[subjectId]!;
    }

    try {
      final res = await _client.deduplicatedGet('/hierarchy-nodes', queryParameters: {'where_parentId': '==:$subjectId'});
      if (res.data['nodes'] is List) {
        final list = res.data['nodes'] as List;
        final topics = list
            .map((t) => TopicModel.fromJson(t as Map<String, dynamic>))
            .where((t) => t.platform == 'app' || t.platform == 'both')
            .toList();
        _topicsMemoryCache[subjectId] = topics;
        return topics;
      }
    } catch (e) {
      if (_topicsMemoryCache.containsKey(subjectId)) {
        return _topicsMemoryCache[subjectId]!;
      }
      throw _client.mapDioException(e).message;
    }
    return [];
  }

  @override
  Future<List<ModuleModel>> getModules({String? category, String? subjectId, String? topicId, bool forceRefresh = false}) async {
    final parentFilter = topicId ?? subjectId;
    final cacheKey = '${category ?? "all"}_${parentFilter ?? "all"}';
    if (!forceRefresh && _modulesMemoryCache.containsKey(cacheKey)) {
      return _modulesMemoryCache[cacheKey]!;
    }

    try {
      final params = <String, dynamic>{};
      if (category != null && category != 'All') {
        params['where_category'] = '==:$category';
      }
      if (parentFilter != null) {
        params['where_parentId'] = '==:$parentFilter';
      }

      final res = await _client.deduplicatedGet('/modules', queryParameters: params);
      if (res.data['modules'] is List) {
        final list = res.data['modules'] as List;
        final modules = list
            .map((m) => ModuleModel.fromJson(m as Map<String, dynamic>))
            .where((m) => m.platform == 'app' || m.platform == 'both')
            .toList();

        // If direct modules were empty for a subject, try checking child topics to fetch modules under them
        if (modules.isEmpty && subjectId != null && topicId == null) {
          final topics = await getTopicsBySubject(subjectId);
          if (topics.isNotEmpty) {
            final List<ModuleModel> childModules = [];
            for (final t in topics.take(5)) {
              final tMods = await getModules(topicId: t.id);
              childModules.addAll(tMods);
            }
            if (childModules.isNotEmpty) {
              _modulesMemoryCache[cacheKey] = childModules;
              return childModules;
            }
          }
        }

        _modulesMemoryCache[cacheKey] = modules;
        return modules;
      }
    } catch (e) {
      if (_modulesMemoryCache.containsKey(cacheKey)) {
        return _modulesMemoryCache[cacheKey]!;
      }
      throw _client.mapDioException(e).message;
    }
    return [];
  }

  @override
  Future<ModuleModel?> getModuleById(String id) async {
    try {
      final res = await _client.dio.get('/modules', queryParameters: {'where_id': '==:$id'});
      if (res.data['modules'] is List && (res.data['modules'] as List).isNotEmpty) {
        final mod = ModuleModel.fromJson((res.data['modules'] as List).first as Map<String, dynamic>);
        if (mod.platform == 'app' || mod.platform == 'both') {
          return mod;
        }
        return null;
      }

      // Query all modules and find by id
      final allRes = await _client.dio.get('/modules');
      if (allRes.data['modules'] is List) {
        for (final m in allRes.data['modules']) {
          if (m['id'] == id) {
            final mod = ModuleModel.fromJson(m as Map<String, dynamic>);
            if (mod.platform == 'app' || mod.platform == 'both') {
              return mod;
            }
            return null;
          }
        }
      }
    } catch (e) {
      throw _client.mapDioException(e).message;
    }
    return null;
  }

  @override
  Future<ModuleModel?> getContinueLearningModule() async {
    try {
      final modules = await getModules();
      if (modules.isNotEmpty) return modules.first;
    } catch (_) {}
    return null;
  }
}

// =========================================================
// 4. EXAM REPOSITORY (HTTP with Sync & Anti-Cheat)
// =========================================================
class HttpExamRepository implements ExamRepository {
  final DioClient _client;

  HttpExamRepository(this._client);

  @override
  Future<AttemptModel> startExam(String testId) async {
    try {
      if (testId.startsWith('rev_') || testId.startsWith('revision_')) {
        final topicId = testId.replaceFirst('rev_', '').replaceFirst('revision_', '');
        final res = await _client.dio.post('/revisions/start/$topicId');
        final data = res.data;
        final attemptId = data['attemptId']?.toString() ?? 'rev_${DateTime.now().millisecondsSinceEpoch}';
        final timeLeft = (data['timeLeft'] is num) ? (data['timeLeft'] as num).toInt() : 1800;
        final rawQuestions = data['questions'] as List? ?? [];
        final questions = <QuestionModel>[];
        for (int i = 0; i < rawQuestions.length; i++) {
          questions.add(QuestionModel.fromBackendJson(rawQuestions[i] as Map<String, dynamic>, i + 1));
        }
        return AttemptModel(
          attemptId: attemptId,
          testTitle: data['topicTitle'] != null ? '${data['topicTitle']} Revision' : 'Topic Revision Test',
          moduleTitle: 'Spaced Repetition Revision',
          totalQuestions: questions.length,
          durationSeconds: timeLeft,
          questions: questions,
          savedAnswers: const {},
        );
      }

      final cleanModuleId = testId.replaceAll('att_', '').replaceAll('_easy', '').replaceAll('_med', '').replaceAll('_hard', '');

      final res = await _client.dio.post(
        '/attempts/start',
        data: {'moduleId': cleanModuleId},
      );

      final data = res.data;
      final attemptId = data['attemptId']?.toString() ?? 'att_${DateTime.now().millisecondsSinceEpoch}';
      final timeLeft = (data['timeLeft'] is num) ? (data['timeLeft'] as num).toInt() : 1800;
      final rawQuestions = data['questions'] as List? ?? [];
      final savedAnswers = data['answers'] as Map<String, dynamic>? ?? {};

      final questions = <QuestionModel>[];
      for (int i = 0; i < rawQuestions.length; i++) {
        questions.add(QuestionModel.fromBackendJson(rawQuestions[i] as Map<String, dynamic>, i + 1));
      }

      return AttemptModel(
        attemptId: attemptId,
        testTitle: 'Assessment Test',
        moduleTitle: 'Placement Preparation',
        totalQuestions: questions.length,
        durationSeconds: timeLeft,
        questions: questions,
        savedAnswers: savedAnswers,
      );
    } catch (e) {
      throw _client.mapDioException(e).message;
    }
  }

  @override
  Future<bool> syncExam({
    required String attemptId,
    required Map<String, dynamic> answers,
    int? violationCount,
  }) async {
    try {
      final res = await _client.dio.post(
        '/attempts/$attemptId/sync',
        data: {
          'answers': answers,
          if (violationCount != null) 'violationCount': violationCount,
        },
      );
      return res.data['success'] == true;
    } catch (_) {
      return false; // Silent sync failure
    }
  }

  final Map<String, ExamResultModel> _resultsCache = {};

  @override
  Future<ExamResultModel> submitExam({
    required String attemptId,
    required Map<String, String?> answers,
    required int timeTakenSeconds,
    int? violationCount,
    List<QuestionModel>? questions,
    String? testTitle,
  }) async {
    try {
      final res = await _client.dio.post(
        '/attempts/$attemptId/submit',
        data: {
          'answers': answers,
          'timeTaken': timeTakenSeconds,
          if (violationCount != null) 'violationCount': violationCount,
        },
      );

      final data = res.data;
      final score = (data['score'] is num) ? (data['score'] as num).toDouble() : 0.0;
      final correctCount = (data['correctCount'] is num) ? (data['correctCount'] as num).toInt() : 0;
      final totalQuestions = (data['totalQuestions'] is num) ? (data['totalQuestions'] as num).toInt() : (questions?.length ?? answers.length);
      final xp = (data['xpEarned'] is num) ? (data['xpEarned'] as num).toInt() : (correctCount * 10);

      final correctAnswersMap = (data['correctAnswers'] is Map) ? (data['correctAnswers'] as Map) : {};

      // Enrich questions with correct answers from backend response
      final List<QuestionModel> enrichedQuestions = [];
      if (questions != null && questions.isNotEmpty) {
        for (int i = 0; i < questions.length; i++) {
          final q = questions[i];
          final correctKey = correctAnswersMap[q.id]?.toString() ?? q.correctOptionId;
          enrichedQuestions.add(q.copyWith(correctOptionId: correctKey));
        }
      }

      int unattempted = 0;
      int wrong = 0;
      for (final q in enrichedQuestions) {
        final userAns = answers[q.id];
        if (userAns == null || userAns.isEmpty) {
          unattempted++;
        } else if (userAns != q.correctOptionId) {
          wrong++;
        }
      }
      if (wrong == 0 && enrichedQuestions.isEmpty) {
        wrong = (totalQuestions - correctCount).clamp(0, totalQuestions);
      }

      final attempted = correctCount + wrong;
      final result = ExamResultModel(
        attemptId: attemptId,
        testTitle: testTitle ?? 'Assessment Test',
        scorePercentage: score,
        accuracyPercentage: attempted > 0 ? ((correctCount / attempted) * 100).round() : 0,
        correctCount: correctCount,
        wrongCount: wrong,
        unattemptedCount: unattempted,
        timeTakenSeconds: timeTakenSeconds,
        xpEarned: xp,
        isPassed: score >= 60,
        userAnswers: answers,
        questions: enrichedQuestions,
      );

      _resultsCache[attemptId] = result;
      return result;
    } catch (e) {
      throw _client.mapDioException(e).message;
    }
  }

  @override
  Future<ExamResultModel?> getExamResult(String attemptId) async {
    if (_resultsCache.containsKey(attemptId)) {
      return _resultsCache[attemptId];
    }

    try {
      final res = await _client.dio.get('/attempts/$attemptId/review');
      final data = res.data;
      if (data != null && data['success'] == true) {
        final rawQuestions = data['questions'] as List? ?? [];
        final rawAnswers = data['userAnswers'] as Map<String, dynamic>? ?? {};
        final cleanAnswers = <String, String?>{};
        rawAnswers.forEach((k, v) {
          if (!k.startsWith('_')) cleanAnswers[k] = v?.toString();
        });

        final questions = <QuestionModel>[];
        for (int i = 0; i < rawQuestions.length; i++) {
          final qJson = rawQuestions[i] as Map<String, dynamic>;
          questions.add(QuestionModel.fromBackendJson(
            qJson,
            i + 1,
            correctKey: qJson['correctAnswerIndex']?.toString(),
          ));
        }

        final score = (data['score'] is num) ? (data['score'] as num).toDouble() : 0.0;
        final correctCount = (data['correctCount'] is num) ? (data['correctCount'] as num).toInt() : 0;
        final totalQuestions = (data['totalQuestions'] is num) ? (data['totalQuestions'] as num).toInt() : questions.length;
        final unattemptedCount = (data['unattemptedCount'] is num)
            ? (data['unattemptedCount'] as num).toInt()
            : questions.where((q) => cleanAnswers[q.id] == null || cleanAnswers[q.id]!.isEmpty).length;
        final wrongCount = (data['wrongCount'] is num)
            ? (data['wrongCount'] as num).toInt()
            : (totalQuestions - correctCount - unattemptedCount).clamp(0, totalQuestions);
        final timeTaken = (data['timeTakenSeconds'] is num) ? (data['timeTakenSeconds'] as num).toInt() : 0;
        final xp = (data['xpEarned'] is num) ? (data['xpEarned'] as num).toInt() : 0;

        final attempted = correctCount + wrongCount;
        final accuracy = (data['accuracy'] is num)
            ? (data['accuracy'] as num).round()
            : (attempted > 0 ? ((correctCount / attempted) * 100).round() : 0);

        final result = ExamResultModel(
          attemptId: attemptId,
          testTitle: data['testTitle']?.toString() ?? 'Assessment Test',
          scorePercentage: score,
          accuracyPercentage: accuracy,
          correctCount: correctCount,
          wrongCount: wrongCount,
          unattemptedCount: unattemptedCount,
          timeTakenSeconds: timeTaken,
          xpEarned: xp,
          isPassed: score >= 60,
          userAnswers: cleanAnswers,
          questions: questions,
        );

        _resultsCache[attemptId] = result;
        return result;
      }
    } catch (_) {}

    return null;
  }
}

// =========================================================
// 5. MISSION REPOSITORY (HTTP with In-Memory Cache)
// =========================================================
class HttpMissionRepository implements MissionRepository {
  final DioClient _client;

  MissionModel? _missionMemoryCache;
  List<LeaderboardEntryModel>? _leaderboardMemoryCache;
  DateTime? _lastLeaderboardFetch;
  static const Duration _cacheTtl = Duration(minutes: 3);

  HttpMissionRepository(this._client);

  @override
  Future<MissionModel> getCurrentMission({bool forceRefresh = false}) async {
    if (!forceRefresh && _missionMemoryCache != null) {
      return _missionMemoryCache!;
    }

    try {
      final res = await _client.deduplicatedGet('/placement-mission/missions');
      final data = res.data;
      final cycle = data['cycle'] as Map<String, dynamic>?;
      final rawMissions = data['missions'] as List? ?? [];
      final missions = rawMissions
          .where((m) {
            if (m is! Map) return false;
            final p = m['platform']?.toString().trim().toLowerCase();
            return p == 'app' || p == 'both';
          })
          .toList();

      final cyclePlatform = cycle?['platform']?.toString().trim().toLowerCase();
      if (cycle != null && (cyclePlatform == 'app' || cyclePlatform == 'both')) {
        final model = MissionModel.fromBackendJson(cycleJson: cycle, missionsList: missions);
        _missionMemoryCache = model;
        return model;
      }
    } catch (_) {}

    if (_missionMemoryCache != null) return _missionMemoryCache!;

    return const MissionModel(
      id: '',
      title: 'No Active Missions',
      bannerSubtitle: 'Check Back Soon',
      description: 'There are currently no active placement missions for the mobile application.',
      countdownText: 'No Active Cycle',
      participantCount: 0,
      liveExams: [],
      upcomingExams: [],
      platform: 'app',
    );
  }

  @override
  Future<List<LeaderboardEntryModel>> getLeaderboard({String tab = 'weekly', bool forceRefresh = false}) async {
    if (!forceRefresh && _leaderboardMemoryCache != null && _lastLeaderboardFetch != null) {
      if (DateTime.now().difference(_lastLeaderboardFetch!) < _cacheTtl) {
        return _leaderboardMemoryCache!;
      }
    }

    try {
      final res = await _client.deduplicatedGet('/placement-mission/leaderboard');
      if (res.data['leaderboard'] is List && (res.data['leaderboard'] as List).isNotEmpty) {
        final list = res.data['leaderboard'] as List;
        final leaderboard = list.map((l) => LeaderboardEntryModel.fromJson(l as Map<String, dynamic>)).toList();
        _leaderboardMemoryCache = leaderboard;
        _lastLeaderboardFetch = DateTime.now();
        return leaderboard;
      }
    } catch (_) {}

    if (_leaderboardMemoryCache != null) return _leaderboardMemoryCache!;

    return [];
  }
}

// =========================================================
// 6. PLAN REPOSITORY (HTTP with In-Memory + Disk Cache)
// =========================================================
class HttpPlanRepository implements PlanRepository {
  final DioClient _client;
  static const String _plansCacheKey = 'content_cache_plans_app_v2';

  List<PlanModel>? _plansMemoryCache;
  DateTime? _plansLastFetch;
  static const Duration _cacheTtl = Duration(minutes: 10);

  HttpPlanRepository(this._client);

  @override
  Future<List<PlanModel>> getPlans({PlanCategory category = PlanCategory.company, bool forceRefresh = false}) async {
    if (!forceRefresh && _plansMemoryCache != null && _plansLastFetch != null) {
      if (DateTime.now().difference(_plansLastFetch!) < _cacheTtl) {
        return _plansMemoryCache!.where((p) => p.platform == 'app' || p.platform == 'both').toList();
      }
    }

    final prefs = await SharedPreferences.getInstance();

    try {
      // Clean legacy cache keys if present
      await prefs.remove('cached_plans_json');

      final res = await _client.deduplicatedGet('/plans');
      if (res.data['plans'] is List) {
        final list = res.data['plans'] as List;
        final plans = list
            .map((p) => PlanModel.fromJson(p as Map<String, dynamic>))
            .where((p) => p.platform == 'app' || p.platform == 'both')
            .toList();

        // Platform-specific cache: Store ONLY filtered app + both content
        await prefs.setString(_plansCacheKey, jsonEncode(plans.map((p) => p.toJson()).toList()));
        _plansMemoryCache = plans;
        _plansLastFetch = DateTime.now();
        return plans;
      }
    } catch (_) {}

    final cachedStr = prefs.getString(_plansCacheKey);
    if (cachedStr != null) {
      final list = jsonDecode(cachedStr) as List;
      final cachedPlans = list
          .map((p) => PlanModel.fromJson(p as Map<String, dynamic>))
          .where((p) => p.platform == 'app' || p.platform == 'both')
          .toList();
      if (cachedPlans.isNotEmpty) {
        return cachedPlans;
      }
    }

    return [];
  }

  @override
  Future<PaymentRequestModel> submitPaymentProof({
    required String planId,
    required String transactionId,
    required String screenshotPath,
    required String paymentMethod,
  }) async {
    try {
      final res = await _client.dio.post(
        '/payment-requests',
        data: {
          'itemId': planId,
          'itemType': 'full_premium',
          'itemName': 'Premium Plan Access',
          'transactionId': transactionId,
          'amount': 1499,
          'duration': '3 months',
        },
      );

      return PaymentRequestModel(
        id: 'pay_${DateTime.now().millisecondsSinceEpoch}',
        planTitle: 'Premium Plan Access',
        amountInr: 1499,
        transactionId: transactionId,
        createdAt: DateTime.now(),
        status: PaymentRequestStatus.pending,
      );
    } catch (e) {
      throw _client.mapDioException(e).message;
    }
  }

  @override
  Future<List<PaymentRequestModel>> getPaymentHistory() async {
    try {
      final res = await _client.dio.get('/payment-requests');
      if (res.data['requests'] is List) {
        final list = res.data['requests'] as List;
        return list.map((r) => PaymentRequestModel.fromJson(r as Map<String, dynamic>)).toList();
      }
    } catch (e) {
      throw _client.mapDioException(e).message;
    }
    return [];
  }
}

// =========================================================
// 7. PROFILE REPOSITORY (HTTP)
// =========================================================
class HttpProfileRepository implements ProfileRepository {
  final DioClient _client;
  final DeviceInfoService _deviceService;
  final TokenStorage _tokenStorage;

  HttpProfileRepository(this._client, this._deviceService, this._tokenStorage);

  @override
  Future<UserModel> updateProfile({
    required String name,
    required String branch,
    required String semester,
  }) async {
    try {
      final cached = await _tokenStorage.readCachedUser();
      final userId = cached?['id'] ?? '';

      await _client.dio.post(
        '/users',
        data: {
          'id': userId,
          'name': name,
          'branch': branch,
          'semester': semester,
        },
      );

      final meRes = await _client.dio.get('/auth/me');
      final userMap = meRes.data['user'] as Map<String, dynamic>;
      await _tokenStorage.saveCachedUser(userMap);
      return UserModel.fromJson(userMap);
    } catch (e) {
      throw _client.mapDioException(e).message;
    }
  }

  @override
  Future<List<DeviceModel>> getDevices() async {
    try {
      final meRes = await _client.dio.get('/auth/me');
      final user = meRes.data['user'] as Map<String, dynamic>?;
      final curDeviceId = await _deviceService.getOrCreateDeviceId();

      if (user != null && user['allowedDevices'] is List) {
        final list = user['allowedDevices'] as List;
        return list.map((d) => DeviceModel.fromJson(d as Map<String, dynamic>, currentDeviceId: curDeviceId)).toList();
      }

      final curDeviceName = await _deviceService.getDeviceName();
      return [
        DeviceModel(
          id: curDeviceId,
          deviceName: curDeviceName,
          osVersion: 'Verified Hardware',
          location: 'Current Session',
          lastActiveTime: 'Active Now',
          status: DeviceStatus.active,
          isCurrentDevice: true,
        ),
      ];
    } catch (e) {
      throw _client.mapDioException(e).message;
    }
  }

  @override
  Future<bool> requestDeviceApproval(String deviceId) async {
    try {
      final devName = await _deviceService.getDeviceName();
      final res = await _client.dio.post(
        '/device-requests',
        data: {
          'deviceId': deviceId,
          'deviceName': devName,
        },
      );
      return res.data['success'] == true;
    } catch (e) {
      throw _client.mapDioException(e).message;
    }
  }

  @override
  Future<List<NotificationModel>> getNotifications() async {
    try {
      final res = await _client.dio.get('/notifications');
      if (res.data['notifications'] is List) {
        final list = res.data['notifications'] as List;
        return list.map((n) => NotificationModel.fromJson(n as Map<String, dynamic>)).toList();
      }
    } catch (_) {}
    return [];
  }

  @override
  Future<void> markNotificationsAsRead() async {
    try {
      await _client.dio.put('/notifications/read-all');
    } catch (_) {}
  }

  @override
  Future<void> markNotificationRead(String id) async {
    try {
      await _client.dio.patch('/notifications/$id/read');
    } catch (_) {}
  }

  @override
  Future<bool> submitFeedback({
    required String category,
    required String message,
    String? screenshotPath,
  }) async {
    try {
      final res = await _client.dio.post(
        '/feedbacks',
        data: {
          'category': category,
          'message': message,
          if (screenshotPath != null) 'screenshotUrl': screenshotPath,
        },
      );
      return res.data['success'] == true;
    } catch (e) {
      throw _client.mapDioException(e).message;
    }
  }
}

// =========================================================
// 8. REVISION REPOSITORY (Spaced Repetition & Unseen Random MCQ)
// =========================================================
class HttpRevisionRepository implements RevisionRepository {
  final DioClient _client;

  HttpRevisionRepository(this._client);

  @override
  Future<RevisionSchedulesResponse> getRevisionSchedules() async {
    try {
      final res = await _client.dio.get('/revisions/schedules');
      if (res.data['success'] == true) {
        return RevisionSchedulesResponse.fromJson(res.data as Map<String, dynamic>);
      }
      return RevisionSchedulesResponse(todayDue: [], upcoming: [], completed: [], allModules: []);
    } catch (e) {
      throw _client.mapDioException(e).message;
    }
  }

  @override
  Future<AttemptModel> startRevisionExam(String topicId, {String stage = 'day1'}) async {
    try {
      final res = await _client.dio.post(
        '/revisions/start/$topicId',
        data: {'stage': stage},
      );
      final data = res.data;
      final attemptId = data['attemptId']?.toString() ?? 'rev_${DateTime.now().millisecondsSinceEpoch}';
      final timeLeft = (data['timeLeft'] is num) ? (data['timeLeft'] as num).toInt() : 1800;
      final rawQuestions = data['questions'] as List? ?? [];
      final questions = <QuestionModel>[];
      for (int i = 0; i < rawQuestions.length; i++) {
        questions.add(QuestionModel.fromBackendJson(rawQuestions[i] as Map<String, dynamic>, i + 1));
      }

      return AttemptModel(
        attemptId: attemptId,
        testTitle: data['testTitle']?.toString() ?? 'Revision Assessment',
        moduleTitle: 'Spaced Repetition Revision',
        totalQuestions: questions.length,
        durationSeconds: timeLeft,
        questions: questions,
        savedAnswers: const {},
      );
    } catch (e) {
      throw _client.mapDioException(e).message;
    }
  }

  @override
  Future<ExamResultModel> submitRevisionExam({
    required String attemptId,
    required Map<String, String?> answers,
    required int timeTakenSeconds,
    List<QuestionModel>? questions,
    String? testTitle,
  }) async {
    try {
      final res = await _client.dio.post(
        '/revisions/submit',
        data: {
          'attemptId': attemptId,
          'answers': answers,
          'timeTaken': timeTakenSeconds,
        },
      );

      final data = res.data;
      final score = (data['score'] is num) ? (data['score'] as num).toDouble() : 0.0;
      final correctCount = (data['correctCount'] is num) ? (data['correctCount'] as num).toInt() : 0;
      final totalQuestions = (data['totalQuestions'] is num) ? (data['totalQuestions'] as num).toInt() : (questions?.length ?? 0);
      final xpEarned = (data['xpEarned'] is num) ? (data['xpEarned'] as num).toInt() : correctCount * 15;

      final wrongCount = (totalQuestions - correctCount).clamp(0, totalQuestions);
      final accuracy = totalQuestions > 0 ? ((correctCount / totalQuestions) * 100).round() : 0;

      return ExamResultModel(
        attemptId: attemptId,
        testTitle: testTitle ?? 'Revision Assessment',
        scorePercentage: score,
        accuracyPercentage: accuracy,
        correctCount: correctCount,
        wrongCount: wrongCount,
        unattemptedCount: 0,
        timeTakenSeconds: timeTakenSeconds,
        xpEarned: xpEarned,
        isPassed: score >= 60.0,
        userAnswers: answers,
        questions: questions ?? [],
      );
    } catch (e) {
      throw _client.mapDioException(e).message;
    }
  }

  @override
  Future<bool> completeTopicRevision({
    required String topicId,
    String? topicName,
    String? subjectId,
    String? moduleId,
    int? score,
  }) async {
    try {
      final res = await _client.dio.post(
        '/revisions/complete-topic',
        data: {
          'topicId': topicId,
          'topicName': topicName,
          'subjectId': subjectId,
          'moduleId': moduleId,
          'score': score ?? 100,
        },
      );
      return res.data['success'] == true;
    } catch (_) {
      return false;
    }
  }
}

// =========================================================
// 9. NEWS REPOSITORY (HTTP + CACHE)
// =========================================================
class HttpNewsRepository implements NewsRepository {
  final DioClient _client;
  static const String _cacheKey = 'content_cache_news_posts_app_v1';
  static const Duration _cacheTtl = Duration(minutes: 5);

  List<NewsPostModel>? _memoryCache;
  DateTime? _lastFetchTime;

  HttpNewsRepository(this._client);

  @override
  Future<List<NewsPostModel>> getPublishedNews({bool forceRefresh = false}) async {
    // 1. In-memory fast return
    if (!forceRefresh && _memoryCache != null && _lastFetchTime != null) {
      if (DateTime.now().difference(_lastFetchTime!) < _cacheTtl) {
        return _memoryCache!;
      }
    }

    final prefs = await SharedPreferences.getInstance();

    try {
      final res = await _client.deduplicatedGet('/news/published?limit=10');
      if (res.data['news'] is List) {
        final list = res.data['news'] as List;
        final news = list
            .map((item) => NewsPostModel.fromJson(item as Map<String, dynamic>))
            .where((item) => item.status == 'published' && (item.platform == 'app' || item.platform == 'both'))
            .toList();

        await prefs.setString(_cacheKey, jsonEncode(news.map((n) => n.toJson()).toList()));
        _memoryCache = news;
        _lastFetchTime = DateTime.now();
        return news;
      }
    } catch (_) {
      if (_memoryCache != null) return _memoryCache!;

      final cachedStr = prefs.getString(_cacheKey);
      if (cachedStr != null) {
        try {
          final list = jsonDecode(cachedStr) as List;
          final news = list
              .map((item) => NewsPostModel.fromJson(item as Map<String, dynamic>))
              .toList();
          _memoryCache = news;
          return news;
        } catch (_) {}
      }
    }

    return _memoryCache ?? [];
  }
}



import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/storage/token_storage.dart';
import '../core/device/device_info_service.dart';
import '../core/network/dio_client.dart';
import '../data/repositories/app_repositories.dart';
import '../data/network/http_repositories.dart';
import '../data/mock/mock_repositories.dart';
import '../data/models/user_model.dart';
import '../data/models/company_model.dart';
import '../data/models/module_model.dart';
import '../data/models/mission_model.dart';
import '../data/models/plan_model.dart';
import '../data/models/device_model.dart';
import '../data/models/revision_model.dart';
import '../data/models/news_model.dart';

// ==========================================
// CORE INFRASTRUCTURE PROVIDERS
// ==========================================

final tokenStorageProvider = Provider<TokenStorage>((ref) {
  return TokenStorage();
});

class ThemeModeNotifier extends StateNotifier<ThemeMode> {
  static const String _prefKey = 'app_theme_mode';

  ThemeModeNotifier() : super(ThemeMode.light) {
    _loadTheme();
  }

  Future<void> _loadTheme() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_prefKey);
    if (saved == 'dark') {
      state = ThemeMode.dark;
    } else {
      state = ThemeMode.light;
    }
  }

  Future<void> toggleTheme() async {
    final next = state == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    state = next;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefKey, next == ThemeMode.dark ? 'dark' : 'light');
  }
}

final themeModeProvider = StateNotifierProvider<ThemeModeNotifier, ThemeMode>((ref) {
  return ThemeModeNotifier();
});

final deviceInfoServiceProvider = Provider<DeviceInfoService>((ref) {
  final tokenStorage = ref.watch(tokenStorageProvider);
  return DeviceInfoService(tokenStorage);
});

final dioClientProvider = Provider<DioClient>((ref) {
  final tokenStorage = ref.watch(tokenStorageProvider);
  return DioClient(
    tokenStorage,
    onUnauthorized: () {
      // Clear token and session
      tokenStorage.clearSession();
    },
  );
});

// Toggle between Real HTTP and Mock Repositories (Defaults to Real HTTP)
final useMockRepositoriesProvider = StateProvider<bool>((ref) => false);

// ==========================================
// REPOSITORY PROVIDERS (WIRED TO REAL BACKEND)
// ==========================================

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  final useMock = ref.watch(useMockRepositoriesProvider);
  if (useMock) return MockAuthRepository();

  final client = ref.watch(dioClientProvider);
  final tokenStorage = ref.watch(tokenStorageProvider);
  final deviceService = ref.watch(deviceInfoServiceProvider);
  return HttpAuthRepository(client, tokenStorage, deviceService);
});

final companyRepositoryProvider = Provider<CompanyRepository>((ref) {
  final useMock = ref.watch(useMockRepositoriesProvider);
  if (useMock) return MockCompanyRepository();

  final client = ref.watch(dioClientProvider);
  return HttpCompanyRepository(client);
});

final moduleRepositoryProvider = Provider<ModuleRepository>((ref) {
  final useMock = ref.watch(useMockRepositoriesProvider);
  if (useMock) return MockModuleRepository();

  final client = ref.watch(dioClientProvider);
  return HttpModuleRepository(client);
});

final examRepositoryProvider = Provider<ExamRepository>((ref) {
  final useMock = ref.watch(useMockRepositoriesProvider);
  if (useMock) return MockExamRepository();

  final client = ref.watch(dioClientProvider);
  return HttpExamRepository(client);
});

final missionRepositoryProvider = Provider<MissionRepository>((ref) {
  final useMock = ref.watch(useMockRepositoriesProvider);
  if (useMock) return MockMissionRepository();

  final client = ref.watch(dioClientProvider);
  return HttpMissionRepository(client);
});

final planRepositoryProvider = Provider<PlanRepository>((ref) {
  final useMock = ref.watch(useMockRepositoriesProvider);
  if (useMock) return MockPlanRepository();

  final client = ref.watch(dioClientProvider);
  return HttpPlanRepository(client);
});

final profileRepositoryProvider = Provider<ProfileRepository>((ref) {
  final useMock = ref.watch(useMockRepositoriesProvider);
  if (useMock) return MockProfileRepository();

  final client = ref.watch(dioClientProvider);
  final deviceService = ref.watch(deviceInfoServiceProvider);
  final tokenStorage = ref.watch(tokenStorageProvider);
  return HttpProfileRepository(client, deviceService, tokenStorage);
});

final revisionRepositoryProvider = Provider<RevisionRepository>((ref) {
  final client = ref.watch(dioClientProvider);
  return HttpRevisionRepository(client);
});

final newsRepositoryProvider = Provider<NewsRepository>((ref) {
  final useMock = ref.watch(useMockRepositoriesProvider);
  if (useMock) return MockNewsRepository();
  final client = ref.watch(dioClientProvider);
  return HttpNewsRepository(client);
});

final newsForceRefreshProvider = StateProvider<bool>((ref) => false);

final newsListProvider = FutureProvider<List<NewsPostModel>>((ref) async {
  final repo = ref.watch(newsRepositoryProvider);
  final forceRefresh = ref.watch(newsForceRefreshProvider);
  if (forceRefresh) {
    Future.microtask(() => ref.read(newsForceRefreshProvider.notifier).state = false);
  }
  return repo.getPublishedNews(forceRefresh: forceRefresh);
});

final revisionSchedulesProvider = FutureProvider.autoDispose<RevisionSchedulesResponse>((ref) async {
  final repo = ref.watch(revisionRepositoryProvider);
  return repo.getRevisionSchedules();
});

// ==========================================
// STATE & FUTURE PROVIDERS
// ==========================================

// Current User state provider
final currentUserProvider = StateNotifierProvider<CurrentUserNotifier, AsyncValue<UserModel?>>((ref) {
  return CurrentUserNotifier(ref.watch(authRepositoryProvider), ref.watch(profileRepositoryProvider));
});

class CurrentUserNotifier extends StateNotifier<AsyncValue<UserModel?>> {
  final AuthRepository _authRepo;
  final ProfileRepository _profileRepo;

  CurrentUserNotifier(this._authRepo, this._profileRepo) : super(const AsyncValue.loading()) {
    loadUser();
  }

  Future<void> loadUser() async {
    try {
      final user = await _authRepo.getCurrentUser();
      state = AsyncValue.data(user);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> updateProfile({required String name, required String branch, required String semester}) async {
    state = const AsyncValue.loading();
    try {
      final updated = await _profileRepo.updateProfile(name: name, branch: branch, semester: semester);
      state = AsyncValue.data(updated);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  void setUser(UserModel user) {
    state = AsyncValue.data(user);
  }

  void clearUser() {
    state = const AsyncValue.data(null);
  }
}

// Companies List provider
final companiesFilterProvider = StateProvider<String>((ref) => 'All');

final companiesForceRefreshProvider = StateProvider<bool>((ref) => false);

final companiesListProvider = FutureProvider<List<CompanyModel>>((ref) async {
  final repo = ref.watch(companyRepositoryProvider);
  final filter = ref.watch(companiesFilterProvider);
  final forceRefresh = ref.watch(companiesForceRefreshProvider);
  if (forceRefresh) {
    // Reset back to false for subsequent normal reads
    Future.microtask(() => ref.read(companiesForceRefreshProvider.notifier).state = false);
  }
  return repo.getCompanies(filter: filter.toLowerCase(), forceRefresh: forceRefresh);
});

final companyDetailProvider = FutureProvider.autoDispose.family<CompanyModel?, String>((ref, id) async {
  final repo = ref.watch(companyRepositoryProvider);
  return repo.getCompanyById(id);
});

final companyAssessmentsProvider = FutureProvider.autoDispose.family<List<ModuleTestModel>, String>((ref, companyId) async {
  final repo = ref.watch(companyRepositoryProvider);
  return repo.getCompanyAssessments(companyId);
});

// Learning & Modules provider
final branchesProvider = FutureProvider<List<BranchModel>>((ref) async {
  return ref.watch(moduleRepositoryProvider).getBranches();
});

final selectedBranchIdProvider = StateProvider<String>((ref) {
  final branchesAsync = ref.watch(branchesProvider);
  return branchesAsync.when(
    data: (branches) => branches.isNotEmpty ? branches.first.id : 'branch_general',
    loading: () => 'branch_general',
    error: (_, __) => 'branch_general',
  );
});

final subjectsProvider = FutureProvider<List<SubjectModel>>((ref) async {
  final branchId = ref.watch(selectedBranchIdProvider);
  return ref.watch(moduleRepositoryProvider).getSubjectsByBranch(branchId);
});

final subjectsByBranchProvider = FutureProvider.autoDispose.family<List<SubjectModel>, String>((ref, branchId) async {
  return ref.watch(moduleRepositoryProvider).getSubjectsByBranch(branchId);
});

final topicsBySubjectProvider = FutureProvider.autoDispose.family<List<TopicModel>, String>((ref, subjectId) async {
  return ref.watch(moduleRepositoryProvider).getTopicsBySubject(subjectId);
});

final modulesByTopicProvider = FutureProvider.autoDispose.family<List<ModuleModel>, String>((ref, topicId) async {
  return ref.watch(moduleRepositoryProvider).getModules(topicId: topicId);
});

final modulesBySubjectProvider = FutureProvider.autoDispose.family<List<ModuleModel>, String>((ref, subjectId) async {
  return ref.watch(moduleRepositoryProvider).getModules(subjectId: subjectId);
});

final modulesListProvider = FutureProvider.family<List<ModuleModel>, String?>((ref, category) async {
  return ref.watch(moduleRepositoryProvider).getModules(category: category);
});

final moduleDetailProvider = FutureProvider.autoDispose.family<ModuleModel?, String>((ref, id) async {
  return ref.watch(moduleRepositoryProvider).getModuleById(id);
});

final continueLearningProvider = FutureProvider<ModuleModel?>((ref) async {
  return ref.watch(moduleRepositoryProvider).getContinueLearningModule();
});

// Missions & Leaderboard
final currentMissionProvider = FutureProvider<MissionModel>((ref) async {
  return ref.watch(missionRepositoryProvider).getCurrentMission();
});

final leaderboardTabProvider = StateProvider<String>((ref) => 'weekly');

final leaderboardProvider = FutureProvider<List<LeaderboardEntryModel>>((ref) async {
  final tab = ref.watch(leaderboardTabProvider);
  return ref.watch(missionRepositoryProvider).getLeaderboard(tab: tab);
});

// Plans & Pricing
final selectedPlanCategoryProvider = StateProvider<PlanCategory>((ref) => PlanCategory.company);

final plansListProvider = FutureProvider<List<PlanModel>>((ref) async {
  return ref.watch(planRepositoryProvider).getPlans();
});

final paymentHistoryProvider = FutureProvider<List<PaymentRequestModel>>((ref) async {
  return ref.watch(planRepositoryProvider).getPaymentHistory();
});

// Profile, Devices, Notifications
final devicesListProvider = FutureProvider<List<DeviceModel>>((ref) async {
  return ref.watch(profileRepositoryProvider).getDevices();
});

final notificationsListProvider = FutureProvider<List<NotificationModel>>((ref) async {
  return ref.watch(profileRepositoryProvider).getNotifications();
});

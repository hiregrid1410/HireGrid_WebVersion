import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../shared/widgets/stat_widgets.dart';
import '../../shared/widgets/card_widgets.dart';
import '../../shared/widgets/utility_widgets.dart';
import '../../providers/app_providers.dart';
import '../../data/models/news_model.dart';
import '../../data/models/mission_model.dart';
import '../../core/notifications/notification_permission_service.dart';

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      NotificationPermissionService.promptPermissionOnStartup(context);
    });
  }

  @override
  Widget build(BuildContext context) {
    final ref = this.ref;
    final userAsync = ref.watch(currentUserProvider);
    final continueModuleAsync = ref.watch(continueLearningProvider);
    final companiesAsync = ref.watch(companiesListProvider);
    final missionAsync = ref.watch(currentMissionProvider);
    final leaderboardAsync = ref.watch(leaderboardProvider);
    final newsAsync = ref.watch(newsListProvider);

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.primaryGreen,
          backgroundColor: context.cardColorElevated,
          onRefresh: () async {
            ref.refresh(currentUserProvider);
            ref.refresh(continueLearningProvider);
            ref.read(companiesForceRefreshProvider.notifier).state = true;
            ref.refresh(companiesListProvider);
            ref.refresh(currentMissionProvider);
            ref.refresh(leaderboardProvider);
            ref.read(newsForceRefreshProvider.notifier).state = true;
            ref.refresh(newsListProvider);
            ref.refresh(notificationsListProvider);
          },
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. Top Bar: Compact Avatar (taps to Profile) + Streak & Medal Pills + Notification Bell
                userAsync.when(
                  loading: () => const ShimmerCard(height: 50, borderRadius: 16),
                  error: (_, __) => const SizedBox(),
                  data: (user) {
                    final name = user?.name ?? 'Student';
                    final streak = user?.currentStreak ?? 0;
                    final medal = user?.medalTier ?? 'Bronze V';

                    return Row(
                      children: [
                        // Compact User Avatar Button (Tapping pushes to Profile)
                        InkWell(
                          borderRadius: BorderRadius.circular(20),
                          onTap: () => context.go('/profile'),
                          child: CircleAvatar(
                            radius: 20,
                            backgroundColor: context.cardColorElevated,
                            child: Text(
                              name.isNotEmpty ? name.substring(0, 1).toUpperCase() : 'S',
                              style: AppTextStyles.h3.copyWith(color: context.primaryGreen, fontWeight: FontWeight.w700),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        // Streak & Medal Pills Row
                        Expanded(
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              StreakPill(streakDays: streak),
                              MedalRankPill(
                                medalTier: medal,
                                onTap: () => context.go('/missions'),
                              ),
                            ],
                          ),
                        ),
                        (() {
                          final notifsAsync = ref.watch(notificationsListProvider);
                          final unreadCount = notifsAsync.valueOrNull?.where((n) => !n.isRead).length ?? 0;
                          return Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: ref.watch(themeModeProvider) == ThemeMode.dark ? 'Light Mode' : 'Dark Mode',
                                icon: Icon(
                                  ref.watch(themeModeProvider) == ThemeMode.dark
                                      ? Icons.light_mode_rounded
                                      : Icons.dark_mode_rounded,
                                  size: 22,
                                  color: Theme.of(context).iconTheme.color ?? context.textPrimary,
                                ),
                                onPressed: () => ref.read(themeModeProvider.notifier).toggleTheme(),
                              ),
                              IconButton(
                                tooltip: 'Latest News',
                                icon: Icon(
                                  Icons.newspaper_rounded,
                                  size: 23,
                                  color: Theme.of(context).iconTheme.color ?? context.textPrimary,
                                ),
                                onPressed: () => context.push('/news'),
                              ),
                              Stack(
                            clipBehavior: Clip.none,
                            children: [
                              IconButton(
                                icon: Icon(Icons.notifications_outlined, size: 24, color: context.textPrimary),
                                onPressed: () => context.push('/notifications'),
                              ),
                              if (unreadCount > 0)
                                Positioned(
                                  top: 8,
                                  right: 8,
                                  child: Container(
                                    padding: const EdgeInsets.all(4),
                                    decoration: const BoxDecoration(
                                      color: AppColors.primaryGreen,
                                      shape: BoxShape.circle,
                                    ),
                                    constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                                    child: Center(
                                      child: Text(
                                        unreadCount > 9 ? '9+' : '$unreadCount',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 9,
                                          fontWeight: FontWeight.bold,
                                          height: 1,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                            ],
                          );
                        })(),
                      ],
                    );
                  },
                ).animate().fadeIn(duration: 400.ms),
                const SizedBox(height: 18),

                // 2. Telemetry 5 Stat Cards (Enrolled Courses, Tests Attempted, Avg Score, XP Earned, Platform Rank)
                userAsync.when(
                  loading: () => const Row(
                    children: [
                      Expanded(child: ShimmerCard(height: 90)),
                      SizedBox(width: 8),
                      Expanded(child: ShimmerCard(height: 90)),
                    ],
                  ),
                  error: (_, __) => const SizedBox(),
                  data: (user) {
                    final xp = user?.totalXp ?? 0;
                    final testsAttempted = user?.moduleScores.length ?? 0;

                    // Calculate average score
                    double avgScore = 0.0;
                    if (user != null && user.moduleScores.isNotEmpty) {
                      final sum = user.moduleScores.values.fold(0.0, (prev, element) => prev + element);
                      avgScore = sum / user.moduleScores.length;
                    }

                    // Platform Rank calculation from leaderboard
                    String rankDisplay = '#--';
                    String rankSubtitle = 'Not ranked yet';
                    if (leaderboardAsync.hasValue) {
                      final list = leaderboardAsync.value ?? [];
                      final userEntry = list.where((l) => l.isCurrentUser || l.name == user?.name).toList();
                      if (userEntry.isNotEmpty) {
                        rankDisplay = '#${userEntry.first.rank}';
                        rankSubtitle = 'Global Rank';
                      }
                    }

                    return Column(
                      children: [
                        // Row 1: 3 cards
                        Row(
                          children: [
                            Expanded(
                              child: StatCardMini(
                                icon: Icons.menu_book_rounded,
                                iconColor: AppColors.primaryGreen,
                                title: 'Courses',
                                value: '${(user?.grantedModuleAccess.length ?? 0) + (user?.grantedCompanyAccess.length ?? 0)}',
                                subtitle: 'Enrolled',
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: StatCardMini(
                                icon: Icons.assignment_turned_in_rounded,
                                iconColor: const Color(0xFF38BDF8),
                                title: 'Attempted',
                                value: '$testsAttempted',
                                subtitle: 'Tests',
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: StatCardMini(
                                icon: Icons.track_changes_rounded,
                                iconColor: const Color(0xFFA855F7),
                                title: 'Avg Score',
                                value: '${avgScore.toStringAsFixed(0)}%',
                                subtitle: 'Accuracy',
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        // Row 2: 2 cards (XP Earned & Platform Rank)
                        Row(
                          children: [
                            Expanded(
                              child: StatCardMini(
                                icon: Icons.bolt_rounded,
                                iconColor: AppColors.accentYellow,
                                title: 'XP Earned',
                                value: '$xp XP',
                                subtitle: 'Total XP',
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: StatCardMini(
                                icon: Icons.emoji_events_rounded,
                                iconColor: const Color(0xFFF97316),
                                title: 'Platform Rank',
                                value: rankDisplay,
                                subtitle: rankSubtitle,
                              ),
                            ),
                          ],
                        ),
                      ],
                    );
                  },
                ).animate().fadeIn(delay: 100.ms),
                const SizedBox(height: 20),

                // 4. Upgrade Banner for Free Accounts
                userAsync.when(
                  loading: () => const SizedBox(),
                  error: (_, __) => const SizedBox(),
                  data: (user) {
                    if (user?.planStatus == 'premium') return const SizedBox();

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 24),
                      child: GradientBannerCard(
                        title: 'Unlock Full Placement Access ⚡',
                        subtitle: 'Get unlimited company mocks, weekly missions, and verified readiness badges.',
                        actionText: 'Explore Premium Plans →',
                        onTap: () => context.go('/plans'),
                      ),
                    );
                  },
                ),

                // 5. Quick-Action 4-icon Row
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _buildQuickAction(
                      icon: Icons.code_rounded,
                      label: 'Practice',
                      onTap: () => context.go('/learn'),
                    ),
                    _buildQuickAction(
                      icon: Icons.business_rounded,
                      label: 'Companies',
                      onTap: () => context.push('/companies'),
                    ),
                    _buildQuickAction(
                      icon: Icons.flag_rounded,
                      label: 'Missions',
                      onTap: () => context.go('/missions'),
                    ),
                    _buildQuickAction(
                      icon: Icons.leaderboard_rounded,
                      label: 'Leaderboard',
                      onTap: () => context.go('/missions'),
                    ),
                  ],
                ).animate().fadeIn(delay: 200.ms),
                const SizedBox(height: 28),

                // 6. Continue Learning Section (with web empty state parity)
                SectionHeader(
                  title: 'Continue Learning',
                  actionText: 'View All',
                  onActionTap: () => context.go('/learn'),
                ),
                const SizedBox(height: 12),
                continueModuleAsync.when(
                  loading: () => const ShimmerCard(height: 90, borderRadius: 18),
                  error: (_, __) => const SizedBox(),
                  data: (module) {
                    if (module == null) {
                      return Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: context.cardColor,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: context.borderColor),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.info_outline_rounded, color: AppColors.textMuted, size: 22),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'No active learning modules in your branch. Select a branch in profile settings.',
                                style: AppTextStyles.bodySm.copyWith(color: context.textSecondary),
                              ),
                            ),
                          ],
                        ),
                      );
                    }
                    return ModuleProgressCard(
                      module: module,
                      onTap: () => context.push('/learn/module/${module.id}'),
                    );
                  },
                ).animate().fadeIn(delay: 250.ms),
                const SizedBox(height: 28),

                // 7. Active Placement Missions Section
                SectionHeader(
                  title: 'Active Placement Missions',
                  actionText: 'View All',
                  onActionTap: () => context.go('/missions'),
                ),
                const SizedBox(height: 12),
                missionAsync.when(
                  loading: () => const ShimmerCard(height: 80, borderRadius: 16),
                  error: (_, __) => const SizedBox(),
                  data: (mission) {
                    if (mission.id.isEmpty || mission.title == 'No Active Missions' || (mission.liveExams.isEmpty && mission.upcomingExams.isEmpty)) {
                      return Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: context.cardColor,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: context.borderColor),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.military_tech_outlined, color: AppColors.textMuted, size: 24),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Text(
                                'No active placement missions for the application right now.',
                                style: AppTextStyles.bodySm.copyWith(color: context.textSecondary),
                              ),
                            ),
                          ],
                        ),
                      );
                    }
                    return InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => context.go('/missions'),
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: context.cardColor,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: context.borderColor),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: AppColors.accentYellow.withOpacity(0.15),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(Icons.military_tech_rounded, color: AppColors.accentYellow, size: 24),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    mission.title,
                                    style: AppTextStyles.h3.copyWith(fontSize: 14, fontWeight: FontWeight.w700),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    mission.countdownText,
                                    style: AppTextStyles.bodySm.copyWith(color: AppColors.accentYellow, fontSize: 11),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(Icons.arrow_forward_ios_rounded, color: AppColors.textMuted, size: 14),
                          ],
                        ),
                      ),
                    );
                  },
                ).animate().fadeIn(delay: 280.ms),
                const SizedBox(height: 28),

                // 8. Top Companies Horizontal Directory
                SectionHeader(
                  title: 'Top Companies',
                  actionText: 'Directory',
                  onActionTap: () => context.push('/companies'),
                ),
                const SizedBox(height: 12),
                companiesAsync.when(
                  loading: () => const ShimmerCard(height: 60, borderRadius: 14),
                  error: (_, __) => const SizedBox(),
                  data: (companies) {
                    if (companies.isEmpty) {
                      return Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: context.cardColor,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: context.borderColor),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.business_outlined, color: AppColors.textMuted, size: 22),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'No companies available for the application.',
                                style: AppTextStyles.bodySm.copyWith(color: context.textSecondary),
                              ),
                            ),
                          ],
                        ),
                      );
                    }
                    final displayCompanies = companies.take(6).toList();
                    return GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                        childAspectRatio: 1.55,
                      ),
                      itemCount: displayCompanies.length,
                      itemBuilder: (context, index) {
                        final c = displayCompanies[index];
                        final isDark = Theme.of(context).brightness == Brightness.dark;
                        return InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () => context.push('/companies/${c.id}'),
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: isDark ? const Color(0xFF1F2937) : context.cardColor,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: isDark ? const Color(0xFF374151) : context.borderColor,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.03),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Container(
                                      width: 36,
                                      height: 36,
                                      decoration: BoxDecoration(
                                        color: isDark
                                            ? const Color(0xFF14532D)
                                            : const Color(0xFFDCFCE7),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Center(
                                        child: Text(
                                          c.name.isNotEmpty ? c.name.substring(0, 1).toUpperCase() : 'C',
                                          style: AppTextStyles.h3.copyWith(
                                            color: isDark ? const Color(0xFF22C55E) : AppColors.primaryGreen,
                                            fontSize: 16,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: AppColors.textMuted),
                                  ],
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      c.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTextStyles.bodyMd.copyWith(
                                        fontWeight: FontWeight.w700,
                                        color: isDark ? const Color(0xFFF9FAFB) : context.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      c.tier.name.toUpperCase(),
                                      style: AppTextStyles.bodySm.copyWith(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        color: isDark ? const Color(0xFF22C55E) : AppColors.primaryGreen,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    );
                  },
                ).animate().fadeIn(delay: 300.ms),
                const SizedBox(height: 28),

                // 9. LATEST NEWS & ANNOUNCEMENTS SECTION
                _buildNewsSection(context, newsAsync),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNewsSection(BuildContext context, AsyncValue<List<NewsPostModel>> newsAsync) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                const Icon(Icons.newspaper_rounded, size: 20, color: AppColors.primaryGreen),
                const SizedBox(width: 8),
                Text('Latest News & Updates', style: AppTextStyles.h3),
              ],
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: AppColors.primaryGreen.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                'LIVE',
                style: AppTextStyles.bodySm.copyWith(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primaryGreen,
                  letterSpacing: 0.5,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        newsAsync.when(
          loading: () => SizedBox(
            height: 190,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: 3,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (_, __) => const ShimmerCard(width: 250, height: 190, borderRadius: 16),
            ),
          ),
          error: (err, _) => Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: context.cardColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: context.borderColor),
            ),
            child: Row(
              children: [
                Icon(Icons.info_outline, size: 18, color: context.textSecondary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Unable to load announcements right now.',
                    style: AppTextStyles.bodySm.copyWith(color: context.textSecondary),
                  ),
                ),
              ],
            ),
          ),
          data: (newsList) {
            if (newsList.isEmpty) {
              return Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: context.cardColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: context.borderColor),
                ),
                child: Row(
                  children: [
                    Icon(Icons.campaign_outlined, size: 20, color: context.textSecondary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'No new announcements for today. Check back later!',
                        style: AppTextStyles.bodySm.copyWith(color: context.textSecondary),
                      ),
                    ),
                  ],
                ),
              );
            }

            return SizedBox(
              height: 220,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                itemCount: newsList.length,
                separatorBuilder: (_, __) => const SizedBox(width: 14),
                itemBuilder: (context, index) {
                  final post = newsList[index];
                  return InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => _showNewsDetailModal(context, post),
                    child: Container(
                      width: 260,
                      decoration: BoxDecoration(
                        color: context.cardColor,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: context.borderColor),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.03),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (post.imageUrl != null && post.imageUrl!.isNotEmpty)
                            Container(
                              height: 105,
                              width: double.infinity,
                              color: context.inputColor,
                              child: Image.network(
                                post.imageUrl!,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => Container(
                                  color: context.inputColor,
                                  child: Center(
                                    child: Icon(Icons.image_not_supported_outlined, size: 24, color: context.textSecondary),
                                  ),
                                ),
                              ),
                            )
                          else
                            Container(
                              height: 70,
                              width: double.infinity,
                              color: AppColors.primaryGreen.withOpacity(0.08),
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    radius: 16,
                                    backgroundColor: AppColors.primaryGreen.withOpacity(0.15),
                                    child: const Icon(Icons.notifications_active_outlined, size: 16, color: AppColors.primaryGreen),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Campus Update',
                                    style: AppTextStyles.bodySm.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.primaryGreen,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  post.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTextStyles.bodyMd.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: context.textPrimary,
                                    height: 1.25,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  post.body,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTextStyles.bodySm.copyWith(
                                    color: context.textSecondary,
                                    fontSize: 11,
                                    height: 1.3,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            );
          },
        ),
      ],
    ).animate().fadeIn(duration: 350.ms);
  }

  void _showNewsDetailModal(BuildContext context, NewsPostModel post) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.85),
          decoration: BoxDecoration(
            color: context.cardColor,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Pull handle
              Container(
                margin: const EdgeInsets.only(top: 10, bottom: 6),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: context.borderColor,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (post.imageUrl != null && post.imageUrl!.isNotEmpty)
                        ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: Container(
                            constraints: const BoxConstraints(maxHeight: 220),
                            width: double.infinity,
                            child: Image.network(
                              post.imageUrl!,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => const SizedBox(),
                            ),
                          ),
                        ),
                      if (post.imageUrl != null && post.imageUrl!.isNotEmpty)
                        const SizedBox(height: 16),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppColors.primaryGreen.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              'ANNOUNCEMENT',
                              style: AppTextStyles.bodySm.copyWith(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: AppColors.primaryGreen,
                              ),
                            ),
                          ),
                          const Spacer(),
                          if (post.publishedAt != null)
                            Text(
                              '${post.publishedAt!.day}/${post.publishedAt!.month}/${post.publishedAt!.year}',
                              style: AppTextStyles.bodySm.copyWith(color: context.textSecondary, fontSize: 11),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        post.title,
                        style: AppTextStyles.h2.copyWith(color: context.textPrimary, height: 1.25),
                      ),
                      const SizedBox(height: 14),
                      Divider(color: context.borderColor),
                      const SizedBox(height: 14),
                      Text(
                        post.body,
                        style: AppTextStyles.bodyMd.copyWith(
                          color: context.textPrimary.withOpacity(0.9),
                          height: 1.55,
                        ),
                      ),
                      const SizedBox(height: 24),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primaryGreen,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('Close Announcement', style: TextStyle(fontWeight: FontWeight.bold)),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildDashboardLeaderboardSection(
    BuildContext context,
    AsyncValue<List<LeaderboardEntryModel>> leaderboardAsync,
    AsyncValue<dynamic> userAsync,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                const Icon(Icons.emoji_events_rounded, size: 20, color: Color(0xFFD97706)),
                const SizedBox(width: 8),
                Text('Top Students', style: AppTextStyles.h3),
              ],
            ),
            InkWell(
              onTap: () => context.go('/missions'),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 6),
                child: Row(
                  children: [
                    Text(
                      'View All',
                      style: AppTextStyles.bodySm.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.primaryGreen,
                      ),
                    ),
                    const Icon(Icons.chevron_right, size: 16, color: AppColors.primaryGreen),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        leaderboardAsync.when(
          loading: () => ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: 5,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (_, __) => const ShimmerCard(height: 54, borderRadius: 12),
          ),
          error: (err, _) => Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: context.cardColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: context.borderColor),
            ),
            child: Row(
              children: [
                Icon(Icons.error_outline, size: 18, color: context.textSecondary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Leaderboard currently unavailable.',
                    style: AppTextStyles.bodySm.copyWith(color: context.textSecondary),
                  ),
                ),
              ],
            ),
          ),
          data: (entries) {
            if (entries.isEmpty) {
              return Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: context.cardColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: context.borderColor),
                ),
                child: Row(
                  children: [
                    Icon(Icons.emoji_events_outlined, size: 20, color: context.textSecondary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'No leaderboard rankings yet. Participate in weekly missions to earn rank!',
                        style: AppTextStyles.bodySm.copyWith(color: context.textSecondary),
                      ),
                    ),
                  ],
                ),
              );
            }

            final user = userAsync.value;
            final topEntries = entries.take(7).toList();

            return Container(
              decoration: BoxDecoration(
                color: context.cardColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: context.borderColor),
              ),
              clipBehavior: Clip.antiAlias,
              child: ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: topEntries.length,
                separatorBuilder: (_, __) => Divider(height: 1, color: context.borderColor),
                itemBuilder: (context, index) {
                  final entry = topEntries[index];
                  final isUser = entry.isCurrentUser || (user != null && entry.name == user.name);

                  Widget rankBadge;
                  if (entry.rank == 1) {
                    rankBadge = const CircleAvatar(
                      radius: 12,
                      backgroundColor: Color(0xFFFEF3C7),
                      child: Text('🥇', style: TextStyle(fontSize: 12)),
                    );
                  } else if (entry.rank == 2) {
                    rankBadge = const CircleAvatar(
                      radius: 12,
                      backgroundColor: Color(0xFFF3F4F6),
                      child: Text('🥈', style: TextStyle(fontSize: 12)),
                    );
                  } else if (entry.rank == 3) {
                    rankBadge = const CircleAvatar(
                      radius: 12,
                      backgroundColor: Color(0xFFFEF2F2),
                      child: Text('🥉', style: TextStyle(fontSize: 12)),
                    );
                  } else {
                    rankBadge = Container(
                      width: 24,
                      alignment: Alignment.center,
                      child: Text(
                        '#${entry.rank}',
                        style: AppTextStyles.bodySm.copyWith(
                          fontWeight: FontWeight.w700,
                          color: context.textSecondary,
                        ),
                      ),
                    );
                  }

                  return Container(
                    color: isUser ? AppColors.primaryGreen.withOpacity(0.08) : Colors.transparent,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    child: Row(
                      children: [
                        rankBadge,
                        const SizedBox(width: 12),
                        CircleAvatar(
                          radius: 16,
                          backgroundColor: isUser ? AppColors.primaryGreen : context.inputColor,
                          child: Text(
                            entry.name.isNotEmpty ? entry.name.substring(0, 1).toUpperCase() : 'S',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: isUser ? Colors.white : context.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      entry.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTextStyles.bodySm.copyWith(
                                        fontWeight: isUser ? FontWeight.w800 : FontWeight.w600,
                                        color: isUser ? AppColors.primaryGreen : context.textPrimary,
                                      ),
                                    ),
                                  ),
                                  if (isUser) ...[
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                      decoration: BoxDecoration(
                                        color: AppColors.primaryGreen,
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: const Text(
                                        'YOU',
                                        style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: Colors.white),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                        Text(
                          '${entry.score} XP',
                          style: AppTextStyles.bodySm.copyWith(
                            fontWeight: FontWeight.w800,
                            color: AppColors.primaryGreen,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            );
          },
        ),
      ],
    ).animate().fadeIn(duration: 400.ms);
  }

  String _getNextTierName(String currentTier) {
    if (currentTier.contains('Bronze')) return 'Silver V';
    if (currentTier.contains('Silver')) return 'Gold V';
    if (currentTier.contains('Gold')) return 'Platinum V';
    if (currentTier.contains('Platinum')) return 'Diamond V';
    if (currentTier.contains('Diamond')) return 'Crown V';
    return 'Ace';
  }

  Widget _buildQuickAction({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: context.cardColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: context.borderColor),
            ),
            child: Icon(icon, color: AppColors.primaryGreen, size: 24),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            style: AppTextStyles.bodySm.copyWith(
              color: context.textSecondary,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

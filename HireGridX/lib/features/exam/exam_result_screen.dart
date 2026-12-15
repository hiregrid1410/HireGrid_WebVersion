import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:confetti/confetti.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../providers/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../data/models/question_model.dart';
import '../../shared/widgets/app_buttons.dart';
import '../../shared/widgets/exam_widgets.dart';
import '../../core/security/secure_screen_wrapper.dart';

class ExamResultScreen extends ConsumerStatefulWidget {
  final String attemptId;

  const ExamResultScreen({super.key, required this.attemptId});

  @override
  ConsumerState<ExamResultScreen> createState() => _ExamResultScreenState();
}

class _ExamResultScreenState extends ConsumerState<ExamResultScreen> {
  late ConfettiController _confettiController;
  bool _showDetailedReport = false;
  bool _isLoading = true;
  ExamResultModel? _result;

  @override
  void initState() {
    super.initState();
    _confettiController = ConfettiController(duration: const Duration(seconds: 3));
    _confettiController.play();
    _loadResult();
  }

  void _loadResult() async {
    try {
      final result = await ref.read(examRepositoryProvider).getExamResult(widget.attemptId);
      if (mounted) {
        setState(() {
          _result = result;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  void dispose() {
    _confettiController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SecureScreenWrapper(
      screenTitle: 'Exam Results',
      isSensitive: true,
      enableWatermark: false,
      child: Scaffold(
      body: Stack(
        children: [
          SafeArea(
            child: _isLoading
                ? Center(
                    child: CircularProgressIndicator(color: context.primaryGreen),
                  )
                : SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: Column(
                children: [
                  const SizedBox(height: 12),
                  // Trophy Icon & Completion Banner
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: AppColors.warning.withOpacity(0.15),
                      shape: BoxShape.circle,
                    ),
                    child: const Center(
                      child: Icon(Icons.emoji_events_rounded, color: AppColors.warning, size: 40),
                    ),
                  ).animate().scale(curve: Curves.easeOutBack),
                  const SizedBox(height: 16),

                  Text(
                    _result?.testTitle ?? 'Exam Completed!',
                    style: AppTextStyles.h1,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 4),
                  Consumer(
                    builder: (context, ref, _) {
                      final user = ref.watch(currentUserProvider).valueOrNull;
                      final userName = user?.name.split(' ').first ?? 'Student';
                      return Text(
                        'Great job, $userName! Here\'s your performance breakdown.',
                        textAlign: TextAlign.center,
                        style: AppTextStyles.bodySm.copyWith(color: context.textSecondary),
                      );
                    },
                  ),
                  const SizedBox(height: 24),

                  // Score Summary Grid
                  Row(
                    children: [
                      Expanded(
                        child: _buildScoreStatCard(
                          label: 'Score',
                          value: _result != null ? _result!.scorePercentage.toStringAsFixed(1) : '0.0',
                          subvalue: '/ 100',
                          valueColor: AppColors.primaryGreen,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildScoreStatCard(
                          label: 'Accuracy',
                          value: _result != null ? '${_result!.accuracyPercentage}%' : '0%',
                          subvalue: '',
                          valueColor: AppColors.info,
                        ),
                      ),
                    ],
                  ).animate().fadeIn(delay: 100.ms),
                  const SizedBox(height: 12),

                  Row(
                    children: [
                      Expanded(
                        child: _buildScoreStatCard(
                          label: 'Correct',
                          value: _result != null ? '${_result!.correctCount}' : '0',
                          subvalue: '',
                          valueColor: AppColors.primaryGreen,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildScoreStatCard(
                          label: 'Wrong',
                          value: _result != null ? '${_result!.wrongCount}' : '0',
                          subvalue: '',
                          valueColor: AppColors.danger,
                        ),
                      ),
                    ],
                  ).animate().fadeIn(delay: 150.ms),
                  const SizedBox(height: 12),

                  Row(
                    children: [
                      Expanded(
                        child: _buildScoreStatCard(
                          label: 'Unattempted',
                          value: _result != null ? '${_result!.unattemptedCount}' : '0',
                          subvalue: '',
                          valueColor: AppColors.textMuted,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildScoreStatCard(
                          label: 'Time Taken',
                          value: _result != null
                              ? '${_result!.timeTakenSeconds ~/ 60}m ${_result!.timeTakenSeconds % 60}s'
                              : '0m 0s',
                          subvalue: '',
                          valueColor: context.textPrimary,
                        ),
                      ),
                    ],
                  ).animate().fadeIn(delay: 200.ms),
                  const SizedBox(height: 18),

                  // XP Earned Banner
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                    decoration: BoxDecoration(
                      color: AppColors.accentYellow.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.accentYellow.withOpacity(0.4)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.star_rounded, color: AppColors.warning, size: 24),
                        const SizedBox(width: 8),
                        Text('XP Earned: ', style: AppTextStyles.bodyMd.copyWith(fontWeight: FontWeight.w600)),
                        Text(
                          _result != null ? '+${_result!.xpEarned} XP' : '+0 XP',
                          style: AppTextStyles.h3.copyWith(
                            color: AppColors.warning,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ).animate().fadeIn(delay: 250.ms),
                  const SizedBox(height: 24),

                  // Action Buttons
                  SecondaryButton(
                    text: _showDetailedReport ? 'Hide Detailed Report' : 'View Detailed Report',
                    icon: Icon(
                      _showDetailedReport ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                      color: AppColors.primaryGreen,
                    ),
                    onPressed: () {
                      setState(() {
                        _showDetailedReport = !_showDetailedReport;
                      });
                    },
                  ),
                  const SizedBox(height: 12),

                  PrimaryButton(
                    text: 'Back to Dashboard',
                    onPressed: () => context.go('/home'),
                  ),
                  const SizedBox(height: 20),

                  // Expandable Detailed Report View
                  if (_showDetailedReport) ...[
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text('Questions Review', style: AppTextStyles.h2),
                    ),
                    const SizedBox(height: 12),
                    if (_result != null && _result!.questions.isNotEmpty)
                      ..._result!.questions.map((q) {
                        final userAns = _result!.userAnswers[q.id]?.toString();
                        final correctAns = q.correctOptionId;
                        final isAnswered = userAns != null && userAns.isNotEmpty;
                        final isCorrect = isAnswered && (userAns == correctAns || userAns == q.correctOptionId);

                        Color badgeColor = AppColors.danger;
                        String badgeText = 'Incorrect';
                        if (isCorrect) {
                          badgeColor = AppColors.primaryGreen;
                          badgeText = 'Correct';
                        } else if (!isAnswered) {
                          badgeColor = AppColors.textMuted;
                          badgeText = 'Unattempted';
                        }

                        return Container(
                          margin: const EdgeInsets.only(bottom: 16),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: context.cardColor,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: isCorrect
                                  ? AppColors.primaryGreen.withOpacity(0.4)
                                  : (isAnswered ? AppColors.danger.withOpacity(0.4) : context.borderColor),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text('Q.${q.index}', style: AppTextStyles.h3.copyWith(fontWeight: FontWeight.w700)),
                                  const Spacer(),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: badgeColor.withOpacity(0.15),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      badgeText,
                                      style: AppTextStyles.label.copyWith(
                                        color: badgeColor,
                                        fontSize: 10,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(q.questionText, style: AppTextStyles.bodyMd),
                              const SizedBox(height: 12),
                              ...q.options.map((opt) {
                                MCQState state = MCQState.defaultState;
                                final isOptCorrect = opt.id == correctAns || opt.label == correctAns;
                                final isOptUserAns = userAns != null && (opt.id == userAns || opt.label == userAns);

                                if (isOptCorrect) {
                                  state = MCQState.correct;
                                } else if (isOptUserAns && !isCorrect) {
                                  state = MCQState.incorrect;
                                }

                                return MCQOptionTile(
                                  optionLabel: opt.label,
                                  text: opt.text,
                                  state: state,
                                  onTap: () {},
                                );
                              }),
                              const SizedBox(height: 8),
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: context.inputColor,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Icon(Icons.info_outline_rounded, color: AppColors.textMuted, size: 16),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'Explanation: ${q.explanation}',
                                        style: AppTextStyles.bodySm.copyWith(color: context.textSecondary),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      })
                    else
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 20),
                        child: Text(
                          'No detailed questions breakdown available for this attempt.',
                          style: AppTextStyles.bodySm.copyWith(color: AppColors.textMuted),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),

          // Confetti Overlay
          Align(
            alignment: Alignment.topCenter,
            child: ConfettiWidget(
              confettiController: _confettiController,
              blastDirectionality: BlastDirectionality.explosive,
              shouldLoop: false,
              colors: const [
                AppColors.primaryGreen,
                AppColors.accentYellow,
                Colors.blue,
                Colors.orange,
              ],
            ),
          ),
        ],
      ),
    ),
    );
  }

  Widget _buildScoreStatCard({
    required String label,
    required String value,
    required String subvalue,
    required Color valueColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label.toUpperCase(), style: AppTextStyles.label.copyWith(fontSize: 10)),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                value,
                style: AppTextStyles.numeric.copyWith(color: valueColor, fontSize: 20),
              ),
              if (subvalue.isNotEmpty)
                Text(
                  subvalue,
                  style: AppTextStyles.bodySm.copyWith(color: AppColors.textMuted),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

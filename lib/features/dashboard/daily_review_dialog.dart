import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/adaptive_box_holder.dart';
import '../../shared/providers/performance_provider.dart';

class DailyReviewDialog extends ConsumerStatefulWidget {
  const DailyReviewDialog({super.key});

  @override
  ConsumerState<DailyReviewDialog> createState() => _DailyReviewDialogState();
}

class _DailyReviewDialogState extends ConsumerState<DailyReviewDialog> {
  final _accomplishedController = TextEditingController();
  final _missedController = TextEditingController();
  final _improvementController = TextEditingController();
  double _satisfactionRating = 4.0;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final existing = ref.read(performanceProvider).todayReview;
    if (existing != null) {
      _accomplishedController.text = existing['accomplished']?.toString() ?? '';
      _missedController.text = existing['missed']?.toString() ?? '';
      _improvementController.text = existing['improvement']?.toString() ?? '';
      _satisfactionRating =
          ((existing['rating'] as num?)?.toDouble() ?? 4.0).clamp(1.0, 5.0);
    }
  }

  @override
  void dispose() {
    _accomplishedController.dispose();
    _missedController.dispose();
    _improvementController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _isSaving = true);
    try {
      await ref.read(performanceProvider.notifier).saveDailyReview(
            accomplished: _accomplishedController.text,
            missed: _missedController.text,
            improvement: _improvementController.text,
            rating: _satisfactionRating.toInt(),
          );
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Daily reflection saved!'),
          backgroundColor: AppColors.success,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to save reflection: $e'),
          backgroundColor: AppColors.danger,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: AppColors.cardBackground,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: AppColors.border),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                AdaptiveBoxHolder(
                  width: 44,
                  height: 44,
                  color: AppColors.primary.withValues(alpha: 0.15),
                  child: const Center(
                    child: Icon(
                      Icons.rate_review_outlined,
                      color: AppColors.primary,
                      size: 22,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Daily Performance Review',
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        'Reflect on your day & improve tomorrow',
                        style: TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            const Divider(),
            const SizedBox(height: 16),

            const Text(
              'What did you accomplish today?',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _accomplishedController,
              maxLines: 2,
              decoration: const InputDecoration(
                hintText: 'e.g. Completed 3 DSA problems & 2 focus sessions...',
              ),
            ),
            const SizedBox(height: 16),

            const Text(
              'What did you miss or delay?',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _missedController,
              maxLines: 2,
              decoration: const InputDecoration(
                hintText: 'e.g. Missed gym session due to late meeting...',
              ),
            ),
            const SizedBox(height: 16),

            const Text(
              'What will you improve tomorrow?',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _improvementController,
              maxLines: 2,
              decoration: const InputDecoration(
                hintText: 'e.g. Start focus timer right after morning coffee...',
              ),
            ),
            const SizedBox(height: 16),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Daily Effort Satisfaction',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
                Text(
                  '${_satisfactionRating.toInt()} / 5',
                  style: const TextStyle(
                    color: AppColors.warning,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            Slider(
              value: _satisfactionRating,
              min: 1,
              max: 5,
              divisions: 4,
              activeColor: AppColors.primary,
              onChanged: (val) {
                setState(() {
                  _satisfactionRating = val;
                });
              },
            ),
            const SizedBox(height: 20),

            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: _isSaving ? null : _save,
                  child: const Text('Save Reflection'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

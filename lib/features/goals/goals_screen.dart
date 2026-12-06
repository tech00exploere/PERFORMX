import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/adaptive_box_holder.dart';
import '../../shared/models/goal.dart';
import '../../shared/providers/performance_provider.dart';
import '../../shared/repositories/performx_repository.dart';

class GoalsScreen extends ConsumerStatefulWidget {
  const GoalsScreen({super.key});

  @override
  ConsumerState<GoalsScreen> createState() => _GoalsScreenState();
}

class _GoalsScreenState extends ConsumerState<GoalsScreen> {
  GoalTimeframe selectedTimeframe = GoalTimeframe.monthly;

  Future<void> _runAction(Future<void> Function() action) async {
    try {
      await action();
    } on PerformxApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message),
          backgroundColor: AppColors.danger,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to update goal: $e'),
          backgroundColor: AppColors.danger,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(performanceProvider);
    final notifier = ref.read(performanceProvider.notifier);

    final filteredGoals = state.goals
        .where((g) => g.timeframe == selectedTimeframe)
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Goals & Targets'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_circle_outline_rounded),
            color: AppColors.primary,
            onPressed: () {
              showDialog(
                context: context,
                builder: (context) => _AddGoalDialog(
                  timeframe: selectedTimeframe,
                  onCreate: (goal) => _runAction(() => notifier.addGoal(goal)),
                ),
              );
            },
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Timeframe Selector Tabs
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: GoalTimeframe.values.map((timeframe) {
                  final isSelected = timeframe == selectedTimeframe;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8.0),
                    child: ChoiceChip(
                      label: Text(
                        timeframe.name.toUpperCase(),
                        style: TextStyle(
                          color: isSelected
                              ? Colors.white
                              : AppColors.textSecondary,
                          fontWeight: isSelected
                              ? FontWeight.bold
                              : FontWeight.normal,
                          fontSize: 12,
                        ),
                      ),
                      selected: isSelected,
                      selectedColor: AppColors.primary,
                      backgroundColor: AppColors.cardBackground,
                      side: BorderSide(
                        color: isSelected
                            ? AppColors.primary
                            : AppColors.border,
                      ),
                      onSelected: (selected) {
                        if (selected) {
                          setState(() {
                            selectedTimeframe = timeframe;
                          });
                        }
                      },
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 20),

            // Goals List
            Expanded(
              child: RefreshIndicator(
                onRefresh: () => notifier.refresh(),
                child: filteredGoals.isEmpty
                    ? ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: [
                          SizedBox(
                            height: 280,
                            child: Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.flag_outlined,
                                    size: 48,
                                    color: AppColors.textMuted
                                        .withValues(alpha: 0.5),
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    'No ${selectedTimeframe.name} goals yet',
                                    style: const TextStyle(
                                      color: AppColors.textMuted,
                                      fontSize: 14,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      )
                    : ListView.builder(
                        physics: const AlwaysScrollableScrollPhysics(),
                        itemCount: filteredGoals.length,
                        itemBuilder: (context, index) {
                          final goal = filteredGoals[index];
                          final formattedDeadline =
                              DateFormat('d MMM').format(goal.deadline);

                          return AdaptiveBoxHolder(
                            margin: const EdgeInsets.only(bottom: 16),
                            padding: const EdgeInsets.all(18),
                            color: AppColors.cardBackground,
                            border: Border.all(color: AppColors.border),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    AdaptiveBoxHolder(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 10, vertical: 4),
                                      color: AppColors.goalsCyan
                                          .withValues(alpha: 0.15),
                                      child: Text(
                                        goal.category,
                                        style: const TextStyle(
                                          color: AppColors.goalsCyan,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    Row(
                                      children: [
                                        Text(
                                          'Deadline: $formattedDeadline',
                                          style: const TextStyle(
                                            color: AppColors.textMuted,
                                            fontSize: 12,
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        IconButton(
                                          tooltip: 'Delete Goal',
                                          padding: EdgeInsets.zero,
                                          constraints: const BoxConstraints(),
                                          icon: const Icon(
                                            Icons.delete_outline_rounded,
                                            size: 18,
                                            color: AppColors.textMuted,
                                          ),
                                          onPressed: () => _runAction(
                                            () => notifier.deleteGoal(goal.id),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  goal.title,
                                  style: const TextStyle(
                                    color: AppColors.textPrimary,
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 12),

                                // Progress bar
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      '${goal.completedUnits} / ${goal.totalUnits} ${goal.unitLabel}',
                                      style: const TextStyle(
                                        color: AppColors.textSecondary,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                    Text(
                                      '${(goal.progressPercentage * 100).toInt()}%',
                                      style: const TextStyle(
                                        color: AppColors.primary,
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(6),
                                  child: LinearProgressIndicator(
                                    value: goal.progressPercentage,
                                    backgroundColor: AppColors.cardSecondary,
                                    color: goal.isCompleted
                                        ? AppColors.success
                                        : AppColors.primary,
                                    minHeight: 8,
                                  ),
                                ),
                                const SizedBox(height: 14),

                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      goal.isCompleted
                                          ? 'Completed!'
                                          : '${goal.remainingUnits} ${goal.unitLabel} remaining',
                                      style: TextStyle(
                                        color: goal.isCompleted
                                            ? AppColors.success
                                            : AppColors.textMuted,
                                        fontSize: 12,
                                        fontWeight: goal.isCompleted
                                            ? FontWeight.w600
                                            : FontWeight.normal,
                                      ),
                                    ),
                                    ElevatedButton.icon(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor:
                                            AppColors.cardSecondary,
                                        foregroundColor: AppColors.primaryLight,
                                        elevation: 0,
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(10),
                                          side: const BorderSide(
                                              color: AppColors.border),
                                        ),
                                      ),
                                      onPressed: goal.isCompleted
                                          ? null
                                          : () => _runAction(
                                                () => notifier
                                                    .incrementGoalProgress(
                                                        goal.id),
                                              ),
                                      icon: const Icon(Icons.add, size: 16),
                                      label: const Text('Log Unit'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AddGoalDialog extends StatefulWidget {
  final GoalTimeframe timeframe;
  final Future<void> Function(Goal goal) onCreate;

  const _AddGoalDialog({
    required this.timeframe,
    required this.onCreate,
  });

  @override
  State<_AddGoalDialog> createState() => _AddGoalDialogState();
}

class _AddGoalDialogState extends State<_AddGoalDialog> {
  final _titleController = TextEditingController();
  final _categoryController = TextEditingController(text: 'General');
  final _totalController = TextEditingController(text: '10');
  final _unitController = TextEditingController(text: 'tasks');
  String? _errorText;

  @override
  void dispose() {
    _titleController.dispose();
    _categoryController.dispose();
    _totalController.dispose();
    _unitController.dispose();
    super.dispose();
  }

  void _submit() {
    final title = _titleController.text.trim();
    final total = int.tryParse(_totalController.text.trim());
    if (title.isEmpty) {
      setState(() => _errorText = 'Please enter a goal title');
      return;
    }
    if (total == null || total <= 0) {
      setState(() => _errorText = 'Target count must be > 0');
      return;
    }

    final newGoal = Goal(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      title: title,
      category: _categoryController.text.trim().isEmpty
          ? 'General'
          : _categoryController.text.trim(),
      completedUnits: 0,
      totalUnits: total,
      unitLabel: _unitController.text.trim().isEmpty
          ? 'tasks'
          : _unitController.text.trim(),
      deadline: DateTime.now().add(const Duration(days: 30)),
      timeframe: widget.timeframe,
    );

    Navigator.pop(context);
    widget.onCreate(newGoal);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.cardBackground,
      title: const Text('Add New Goal'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _titleController,
              decoration: const InputDecoration(labelText: 'Goal Title'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _categoryController,
              decoration: const InputDecoration(labelText: 'Category'),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _totalController,
                    keyboardType: TextInputType.number,
                    decoration:
                        const InputDecoration(labelText: 'Target Count'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _unitController,
                    decoration: const InputDecoration(labelText: 'Unit Label'),
                  ),
                ),
              ],
            ),
            if (_errorText != null) ...[
              const SizedBox(height: 10),
              Text(
                _errorText!,
                style: const TextStyle(color: AppColors.danger, fontSize: 12),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
          ),
          onPressed: _submit,
          child: const Text('Create Goal'),
        ),
      ],
    );
  }
}

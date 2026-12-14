import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../core/theme/app_colors.dart';
import '../../shared/models/goal.dart';
import '../../shared/providers/performance_provider.dart';

class GoalsScreen extends ConsumerStatefulWidget {
  const GoalsScreen({super.key});

  @override
  ConsumerState<GoalsScreen> createState() => _GoalsScreenState();
}

class _GoalsScreenState extends ConsumerState<GoalsScreen> {
  GoalTimeframe selectedTimeframe = GoalTimeframe.monthly;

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
                  onCreate: (goal) => notifier.addGoal(goal),
                ),
              );
            },
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 12.0),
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
                              ? AppColors.textOnPrimary
                              : AppColors.textSecondary,
                          fontWeight: isSelected
                              ? FontWeight.bold
                              : FontWeight.normal,
                          fontSize: 11,
                          letterSpacing: 0.8,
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
            const SizedBox(height: 16),

            // Compact Goals List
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
                                    size: 40,
                                    color: AppColors.textMuted
                                        .withValues(alpha: 0.5),
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    'No ${selectedTimeframe.name} goals set',
                                    style: const TextStyle(
                                      color: AppColors.textMuted,
                                      fontSize: 13,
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

                          return Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: AppColors.cardBackground,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: AppColors.border,
                                width: 1,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Top Header Row
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: AppColors.accentCyan
                                            .withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                          color: AppColors.accentCyan
                                              .withValues(alpha: 0.3),
                                        ),
                                      ),
                                      child: Text(
                                        goal.category.toUpperCase(),
                                        style: const TextStyle(
                                          color: AppColors.accentCyan,
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                          letterSpacing: 0.8,
                                        ),
                                      ),
                                    ),
                                    Row(
                                      children: [
                                        Text(
                                          'Due $formattedDeadline',
                                          style: const TextStyle(
                                            color: AppColors.textMuted,
                                            fontSize: 11,
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        InkWell(
                                          onTap: () => notifier.deleteGoal(goal.id),
                                          borderRadius: BorderRadius.circular(12),
                                          child: const Padding(
                                            padding: EdgeInsets.all(4.0),
                                            child: Icon(
                                              Icons.delete_outline_rounded,
                                              size: 16,
                                              color: AppColors.textMuted,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),

                                // Title
                                Text(
                                  goal.title,
                                  style: const TextStyle(
                                    color: AppColors.textPrimary,
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 10),

                                // Progress Ratio & Bar
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      '${goal.completedUnits} / ${goal.totalUnits} ${goal.unitLabel}',
                                      style: GoogleFonts.jetBrainsMono(
                                        color: AppColors.textSecondary,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures()
                                        ],
                                      ),
                                    ),
                                    Text(
                                      '${(goal.progressPercentage * 100).toInt()}%',
                                      style: GoogleFonts.jetBrainsMono(
                                        color: goal.isCompleted
                                            ? AppColors.accentSage
                                            : AppColors.primary,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.bold,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures()
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(4),
                                  child: LinearProgressIndicator(
                                    value: goal.progressPercentage,
                                    backgroundColor: AppColors.cardSecondary,
                                    color: goal.isCompleted
                                        ? AppColors.accentSage
                                        : AppColors.primary,
                                    minHeight: 6,
                                  ),
                                ),
                                const SizedBox(height: 12),

                                // Bottom Target Action Row
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      goal.isCompleted
                                          ? '✓ Completed'
                                          : '${goal.remainingUnits} ${goal.unitLabel} left',
                                      style: TextStyle(
                                        color: goal.isCompleted
                                            ? AppColors.accentSage
                                            : AppColors.textMuted,
                                        fontSize: 12,
                                        fontWeight: goal.isCompleted
                                            ? FontWeight.bold
                                            : FontWeight.w500,
                                      ),
                                    ),
                                    ElevatedButton.icon(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor:
                                            AppColors.cardSecondary,
                                        foregroundColor: AppColors.primary,
                                        elevation: 0,
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 12, vertical: 8),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(10),
                                          side: const BorderSide(
                                              color: AppColors.border),
                                        ),
                                      ),
                                      onPressed: goal.isCompleted
                                          ? null
                                          : () => notifier.incrementGoalProgress(
                                                goal.id,
                                              ),
                                      icon: const Icon(Icons.add_rounded,
                                          size: 15),
                                      label: const Text(
                                        'Log Unit',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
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
  final Function(Goal goal) onCreate;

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
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: AppColors.border),
      ),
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
            foregroundColor: AppColors.textOnPrimary,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          onPressed: _submit,
          child: const Text('Create Goal'),
        ),
      ],
    );
  }
}

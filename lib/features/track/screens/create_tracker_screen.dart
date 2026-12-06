import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/adaptive_box_holder.dart';
import '../models/tracker.dart';
import '../providers/track_provider.dart';

class CreateTrackerScreen extends ConsumerStatefulWidget {
  const CreateTrackerScreen({super.key});

  @override
  ConsumerState<CreateTrackerScreen> createState() =>
      _CreateTrackerScreenState();
}

class _CreateTrackerScreenState extends ConsumerState<CreateTrackerScreen> {
  final _nameController = TextEditingController();
  final _categoryController = TextEditingController(text: 'General');
  final _targetController = TextEditingController(text: '1');
  final _timeController = TextEditingController(text: '08:00');

  TrackerType _selectedType = TrackerType.attendance;
  HabitUnit _selectedUnit = HabitUnit.count;

  final Map<String, bool> _weekdays = {
    'mon': true,
    'tue': true,
    'wed': true,
    'thu': true,
    'fri': true,
    'sat': false,
    'sun': false,
  };

  @override
  Widget build(BuildContext context) {
    final notifier = ref.read(trackProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        title: const Text('New Activity / Tracker'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Tracker Type',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () {
                      setState(() {
                        _selectedType = TrackerType.attendance;
                      });
                    },
                    child: AdaptiveBoxHolder(
                      padding: const EdgeInsets.all(14),
                      color: _selectedType == TrackerType.attendance
                          ? AppColors.primary.withValues(alpha: 0.2)
                          : AppColors.cardBackground,
                      border: Border.all(
                        color: _selectedType == TrackerType.attendance
                            ? AppColors.primary
                            : AppColors.border,
                      ),
                      child: const Column(
                        children: [
                          Icon(Icons.event_available_rounded,
                              color: AppColors.primary),
                          SizedBox(height: 6),
                          Text(
                            'Attendance',
                            style: TextStyle(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: GestureDetector(
                    onTap: () {
                      setState(() {
                        _selectedType = TrackerType.habit;
                      });
                    },
                    child: AdaptiveBoxHolder(
                      padding: const EdgeInsets.all(14),
                      color: _selectedType == TrackerType.habit
                          ? AppColors.success.withValues(alpha: 0.2)
                          : AppColors.cardBackground,
                      border: Border.all(
                        color: _selectedType == TrackerType.habit
                            ? AppColors.success
                            : AppColors.border,
                      ),
                      child: const Column(
                        children: [
                          Icon(Icons.repeat_rounded, color: AppColors.success),
                          SizedBox(height: 6),
                          Text(
                            'Daily Habit',
                            style: TextStyle(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            const Text(
              'Activity Name',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _nameController,
              decoration: const InputDecoration(
                hintText: 'e.g. Software Engineering Class or Gym Workout',
              ),
            ),
            const SizedBox(height: 16),

            const Text(
              'Category',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _categoryController,
              decoration: const InputDecoration(
                hintText: 'e.g. Education, Health, Skill',
              ),
            ),
            const SizedBox(height: 16),

            if (_selectedType == TrackerType.habit) ...[
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Daily Target Quantity',
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          controller: _targetController,
                          keyboardType: TextInputType.number,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Unit',
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 6),
                        DropdownButtonFormField<HabitUnit>(
                          value: _selectedUnit,
                          dropdownColor: AppColors.cardBackground,
                          items: HabitUnit.values.map((u) {
                            return DropdownMenuItem(
                              value: u,
                              child: Text(
                                u.name.toUpperCase(),
                                style:
                                    const TextStyle(color: AppColors.textPrimary),
                              ),
                            );
                          }).toList(),
                          onChanged: (val) {
                            if (val != null) {
                              setState(() {
                                _selectedUnit = val;
                              });
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
            ],

            const Text(
              'Recurring Weekdays',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: _weekdays.keys.map((day) {
                final active = _weekdays[day] ?? false;
                return ChoiceChip(
                  label: Text(day.toUpperCase()),
                  selected: active,
                  selectedColor: AppColors.primary,
                  backgroundColor: AppColors.cardSecondary,
                  labelStyle: TextStyle(
                    color: active ? Colors.white : AppColors.textSecondary,
                    fontWeight: FontWeight.bold,
                    fontSize: 11,
                  ),
                  onSelected: (val) {
                    setState(() {
                      _weekdays[day] = val;
                    });
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 16),

            const Text(
              'Scheduled Time & Reminder',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _timeController,
              decoration: const InputDecoration(
                hintText: 'e.g. 08:00',
                suffixIcon: Icon(Icons.access_time_rounded),
              ),
            ),
            const SizedBox(height: 28),

            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: () {
                  if (_nameController.text.isNotEmpty) {
                    final selectedDaysList = _weekdays.entries
                        .where((e) => e.value)
                        .map((e) => e.key)
                        .toList();

                    final newTracker = Tracker(
                      id: DateTime.now().millisecondsSinceEpoch.toString(),
                      name: _nameController.text,
                      category: _categoryController.text,
                      type: _selectedType,
                      habitUnit: _selectedUnit,
                      targetQuantity:
                          double.tryParse(_targetController.text) ?? 1.0,
                    );

                    notifier.createTracker(
                      newTracker,
                      selectedDaysList.join(','),
                      _timeController.text,
                    );

                    context.pop();
                  }
                },
                child: const Text(
                  'CREATE TRACKER',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.0,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

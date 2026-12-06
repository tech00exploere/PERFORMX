import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/adaptive_box_holder.dart';
import '../models/tracker.dart';
import '../providers/track_provider.dart';
import '../repositories/track_repository.dart';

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
  final _startTimeController = TextEditingController(text: '08:00');
  final _endTimeController = TextEditingController(text: '09:00');

  TrackerType _selectedType = TrackerType.attendance;
  HabitUnit _selectedUnit = HabitUnit.count;
  bool _isSubmitting = false;
  String? _validationError;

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
  void dispose() {
    _nameController.dispose();
    _categoryController.dispose();
    _targetController.dispose();
    _startTimeController.dispose();
    _endTimeController.dispose();
    super.dispose();
  }

  Future<void> _pickTime(TextEditingController controller) async {
    final parts = controller.text.split(':');
    final initial = TimeOfDay(
      hour: (parts.length == 2 ? int.tryParse(parts[0]) : null) ?? 8,
      minute: (parts.length == 2 ? int.tryParse(parts[1]) : null) ?? 0,
    );
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked != null) {
      final hh = picked.hour.toString().padLeft(2, '0');
      final mm = picked.minute.toString().padLeft(2, '0');
      controller.text = '$hh:$mm';
    }
  }

  bool _isValidTime(String value) {
    final match = RegExp(r'^([01]\d|2[0-3]):([0-5]\d)$').hasMatch(value);
    return match;
  }

  Future<void> _submit() async {
    final name = _nameController.text.trim();
    final category = _categoryController.text.trim();
    final startTime = _startTimeController.text.trim();
    final endTime = _endTimeController.text.trim();
    final selectedDays = _weekdays.entries
        .where((e) => e.value)
        .map((e) => e.key)
        .toList();

    if (name.isEmpty) {
      setState(() => _validationError = 'Please enter an activity name');
      return;
    }
    if (selectedDays.isEmpty) {
      setState(() => _validationError = 'Select at least one weekday');
      return;
    }
    if (!_isValidTime(startTime)) {
      setState(() => _validationError = 'Start time must use HH:MM (24h) format');
      return;
    }
    if (endTime.isNotEmpty && !_isValidTime(endTime)) {
      setState(() => _validationError = 'End time must use HH:MM (24h) format');
      return;
    }

    double targetQty = 1.0;
    if (_selectedType == TrackerType.habit) {
      final parsed = double.tryParse(_targetController.text.trim());
      if (parsed == null || parsed <= 0) {
        setState(() => _validationError = 'Target quantity must be greater than 0');
        return;
      }
      targetQty = parsed;
    }

    setState(() {
      _validationError = null;
      _isSubmitting = true;
    });

    final notifier = ref.read(trackProvider.notifier);
    final newTracker = Tracker(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      name: name,
      category: category.isEmpty ? 'General' : category,
      type: _selectedType,
      habitUnit: _selectedUnit,
      targetQuantity: targetQty,
    );

    try {
      await notifier.createTracker(
        newTracker,
        selectedDays.join(','),
        startTime,
        endTimeStr: endTime,
      );
      if (!mounted) return;
      context.pop();
    } on TrackApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _validationError = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _validationError = 'Failed to create tracker: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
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
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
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
                          initialValue: _selectedUnit,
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
              runSpacing: 8,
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

            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Start & Reminder',
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _startTimeController,
                        decoration: InputDecoration(
                          hintText: '08:00',
                          suffixIcon: IconButton(
                            icon: const Icon(Icons.access_time_rounded),
                            onPressed: () => _pickTime(_startTimeController),
                          ),
                        ),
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
                        'End Time',
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _endTimeController,
                        decoration: InputDecoration(
                          hintText: '09:00',
                          suffixIcon: IconButton(
                            icon: const Icon(Icons.access_time_rounded),
                            onPressed: () => _pickTime(_endTimeController),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            if (_validationError != null) ...[
              const SizedBox(height: 16),
              Text(
                _validationError!,
                style: const TextStyle(
                  color: AppColors.danger,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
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
                onPressed: _isSubmitting ? null : _submit,
                child: _isSubmitting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text(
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

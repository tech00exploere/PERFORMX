import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/adaptive_box_holder.dart';
import '../models/tracker_entry.dart';

class CheckInOutDialog extends StatefulWidget {
  final DailyOccurrence occurrence;
  final Function(String action, String notes, TrackAttendanceStatus status)
      onSave;

  const CheckInOutDialog({
    super.key,
    required this.occurrence,
    required this.onSave,
  });

  @override
  State<CheckInOutDialog> createState() => _CheckInOutDialogState();
}

class _CheckInOutDialogState extends State<CheckInOutDialog> {
  final _notesController = TextEditingController();
  late TrackAttendanceStatus _selectedStatus;

  @override
  void initState() {
    super.initState();
    _selectedStatus = widget.occurrence.status == TrackAttendanceStatus.pending
        ? TrackAttendanceStatus.present
        : widget.occurrence.status;
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isCheckedIn = widget.occurrence.hasOpenCheckIn;
    final checkAction = isCheckedIn ? 'check_out' : 'check_in';
    final checkLabel = isCheckedIn ? 'Check Out Now' : 'Check In Now';

    return Dialog(
      backgroundColor: AppColors.cardBackground,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: AppColors.border),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(22.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                AdaptiveBoxHolder(
                  width: 42,
                  height: 42,
                  color: AppColors.primary.withValues(alpha: 0.15),
                  child: const Center(
                    child: Icon(
                      Icons.event_available_rounded,
                      color: AppColors.primary,
                      size: 22,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Record Activity Attendance',
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        'Timestamped check-in/out or manual status',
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
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor:
                      isCheckedIn ? AppColors.warning : AppColors.success,
                  side: BorderSide(
                    color: isCheckedIn ? AppColors.warning : AppColors.success,
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                onPressed: () {
                  widget.onSave(
                    checkAction,
                    _notesController.text.trim(),
                    _selectedStatus,
                  );
                  Navigator.pop(context);
                },
                icon: Icon(
                  isCheckedIn ? Icons.logout_rounded : Icons.login_rounded,
                  size: 18,
                ),
                label: Text(
                  checkLabel,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'Or Update Status Manually',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: TrackAttendanceStatus.values.map((s) {
                final isSelected = _selectedStatus == s;
                return ChoiceChip(
                  label: Text(s.name.toUpperCase()),
                  selected: isSelected,
                  selectedColor: AppColors.primary,
                  backgroundColor: AppColors.cardSecondary,
                  labelStyle: TextStyle(
                    color: isSelected ? Colors.white : AppColors.textSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                  onSelected: (val) {
                    if (val) {
                      setState(() {
                        _selectedStatus = s;
                      });
                    }
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 16),
            const Text(
              'Session Notes (Optional)',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _notesController,
              decoration: const InputDecoration(
                hintText: 'e.g. Arrived 5 mins early...',
              ),
            ),
            const SizedBox(height: 22),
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
                  ),
                  onPressed: () {
                    widget.onSave(
                      'status',
                      _notesController.text.trim(),
                      _selectedStatus,
                    );
                    Navigator.pop(context);
                  },
                  child: const Text('Save Status'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/adaptive_box_holder.dart';
import '../models/tracker.dart';

class HabitProgressDialog extends StatefulWidget {
  final Tracker tracker;
  final Function(double value, String notes) onSave;

  const HabitProgressDialog({
    super.key,
    required this.tracker,
    required this.onSave,
  });

  @override
  State<HabitProgressDialog> createState() => _HabitProgressDialogState();
}

class _HabitProgressDialogState extends State<HabitProgressDialog> {
  final _valueController = TextEditingController(text: '1');
  final _notesController = TextEditingController();
  String? _errorText;

  @override
  void dispose() {
    _valueController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _submit() {
    final val = double.tryParse(_valueController.text.trim());
    if (val == null || val <= 0) {
      setState(() {
        _errorText = 'Enter a positive number';
      });
      return;
    }
    widget.onSave(val, _notesController.text.trim());
    Navigator.pop(context);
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
                  color: AppColors.success.withValues(alpha: 0.15),
                  child: const Center(
                    child: Icon(
                      Icons.repeat_rounded,
                      color: AppColors.success,
                      size: 22,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Log ${widget.tracker.name}',
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        'Target: ${widget.tracker.targetQuantity.toInt()} ${widget.tracker.habitUnit.name}',
                        style: const TextStyle(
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
            Text(
              'Add Amount (${widget.tracker.habitUnit.name})',
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _valueController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              onChanged: (_) {
                if (_errorText != null) {
                  setState(() => _errorText = null);
                }
              },
              decoration: InputDecoration(
                suffixText: widget.tracker.habitUnit.name,
                errorText: _errorText,
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Notes (Optional)',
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
                hintText: 'e.g. Completed during lunch break...',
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
                    backgroundColor: AppColors.success,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: _submit,
                  child: const Text('Add Progress'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/repositories/performance_repository.dart';

class UserProfileDialog extends ConsumerStatefulWidget {
  const UserProfileDialog({super.key});

  @override
  ConsumerState<UserProfileDialog> createState() => _UserProfileDialogState();
}

class _UserProfileDialogState extends ConsumerState<UserProfileDialog> {
  late TextEditingController _nameController;
  late TextEditingController _emailController;
  late TextEditingController _bioController;
  late TextEditingController _roleController;
  late String _selectedAvatar;

  final List<String> _presetAvatars = [
    'preset_1',
    'preset_2',
    'preset_3',
    'preset_4',
    'preset_5',
  ];

  @override
  void initState() {
    super.initState();
    final profile = ref.read(userProfileProvider);
    _nameController = TextEditingController(text: profile.name);
    _emailController = TextEditingController(text: profile.email);
    _bioController = TextEditingController(text: profile.bio);
    _roleController = TextEditingController(text: profile.targetRole);
    _selectedAvatar = profile.avatarUrl;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _bioController.dispose();
    _roleController.dispose();
    super.dispose();
  }

  void _save() {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;

    ref.read(userProfileProvider.notifier).updateProfile(
          name: name,
          email: _emailController.text.trim(),
          bio: _bioController.text.trim(),
          targetRole: _roleController.text.trim(),
          avatarUrl: _selectedAvatar,
        );

    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Profile updated successfully!'),
        backgroundColor: AppColors.accentSage,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.cardBackground,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: const BorderSide(color: AppColors.border),
      ),
      title: const Row(
        children: [
          Icon(Icons.person_outline_rounded, color: AppColors.primary),
          SizedBox(width: 10),
          Text(
            'Edit Profile & Avatar',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Choose Avatar Preset Icon
            const Text(
              'CHOOSE AVATAR STYLE',
              style: TextStyle(
                color: AppColors.textMuted,
                fontSize: 10,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.0,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: _presetAvatars.map((avatarKey) {
                final isSelected = avatarKey == _selectedAvatar;
                IconData icon;
                Color color;
                switch (avatarKey) {
                  case 'preset_2':
                    icon = Icons.terminal_rounded;
                    color = AppColors.accentIris;
                    break;
                  case 'preset_3':
                    icon = Icons.psychology_rounded;
                    color = AppColors.accentCyan;
                    break;
                  case 'preset_4':
                    icon = Icons.fitness_center_rounded;
                    color = AppColors.accentSage;
                    break;
                  case 'preset_5':
                    icon = Icons.bolt_rounded;
                    color = AppColors.primaryLight;
                    break;
                  default:
                    icon = Icons.person_rounded;
                    color = AppColors.primary;
                }

                return GestureDetector(
                  onTap: () {
                    setState(() {
                      _selectedAvatar = avatarKey;
                    });
                  },
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? color.withValues(alpha: 0.2)
                          : AppColors.background,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isSelected ? color : AppColors.borderSubtle,
                        width: isSelected ? 2 : 1,
                      ),
                    ),
                    child: Icon(
                      icon,
                      color: isSelected ? color : AppColors.textMuted,
                      size: 22,
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 20),

            // Form Inputs
            TextField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: 'Full Name',
                prefixIcon: Icon(Icons.badge_outlined, size: 20),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'Email Address',
                prefixIcon: Icon(Icons.email_outlined, size: 20),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _roleController,
              decoration: const InputDecoration(
                labelText: 'Role / Focus Area (e.g. Engineer)',
                prefixIcon: Icon(Icons.work_outline_rounded, size: 20),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _bioController,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Core Objective & Bio',
                prefixIcon: Icon(Icons.notes_rounded, size: 20),
              ),
            ),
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
          onPressed: _save,
          child: const Text('Save Details'),
        ),
      ],
    );
  }
}

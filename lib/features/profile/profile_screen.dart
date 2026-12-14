import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';
import '../../data/repositories/performance_repository.dart';
import '../../shared/models/user_profile.dart';
import '../../shared/providers/performance_provider.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  late TextEditingController _nameController;
  late TextEditingController _emailController;
  late TextEditingController _roleController;
  late TextEditingController _bioController;
  late String _selectedAvatar;
  bool _isEditing = false;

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
    _initControllers(profile);
  }

  void _initControllers(UserProfile profile) {
    _nameController = TextEditingController(text: profile.name);
    _emailController = TextEditingController(text: profile.email);
    _roleController = TextEditingController(text: profile.targetRole);
    _bioController = TextEditingController(text: profile.bio);
    _selectedAvatar = profile.avatarUrl;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _roleController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  void _saveProfile() {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter a valid name'),
          backgroundColor: AppColors.danger,
        ),
      );
      return;
    }

    ref.read(userProfileProvider.notifier).updateProfile(
          name: name,
          email: _emailController.text.trim(),
          targetRole: _roleController.text.trim(),
          bio: _bioController.text.trim(),
          avatarUrl: _selectedAvatar,
        );

    setState(() {
      _isEditing = false;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('✓ Profile details saved successfully!'),
        backgroundColor: AppColors.accentSage,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(userProfileProvider);
    final perfState = ref.watch(performanceProvider);
    final repo = ref.watch(performanceRepositoryProvider);

    IconData avatarIcon;
    Color avatarColor;
    switch (profile.avatarUrl) {
      case 'preset_2':
        avatarIcon = Icons.terminal_rounded;
        avatarColor = AppColors.accentIris;
        break;
      case 'preset_3':
        avatarIcon = Icons.psychology_rounded;
        avatarColor = AppColors.accentCyan;
        break;
      case 'preset_4':
        avatarIcon = Icons.fitness_center_rounded;
        avatarColor = AppColors.accentSage;
        break;
      case 'preset_5':
        avatarIcon = Icons.bolt_rounded;
        avatarColor = AppColors.primaryLight;
        break;
      default:
        avatarIcon = Icons.person_rounded;
        avatarColor = AppColors.primary;
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Personalized Profile & Store'),
        actions: [
          IconButton(
            icon: Icon(_isEditing ? Icons.check_rounded : Icons.edit_outlined),
            color: AppColors.primary,
            tooltip: _isEditing ? 'Save Profile' : 'Edit Profile',
            onPressed: () {
              if (_isEditing) {
                _saveProfile();
              } else {
                setState(() {
                  _isEditing = true;
                });
              }
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          children: [
            // Personalized User Profile Card / Form
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: AppColors.cardBackground,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: AppColors.border),
                gradient: LinearGradient(
                  colors: [
                    AppColors.cardBackground,
                    AppColors.cardSecondary.withValues(alpha: 0.4),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Avatar Header & Selection
                  Center(
                    child: Column(
                      children: [
                        Stack(
                          alignment: Alignment.center,
                          children: [
                            Container(
                              width: 88,
                              height: 88,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: avatarColor.withValues(alpha: 0.18),
                                border: Border.all(
                                  color: avatarColor,
                                  width: 2,
                                ),
                              ),
                              child: Icon(
                                avatarIcon,
                                color: avatarColor,
                                size: 48,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          profile.name,
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: avatarColor.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: avatarColor.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Text(
                            profile.targetRole.toUpperCase(),
                            style: TextStyle(
                              color: avatarColor,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.8,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Divider(),
                  const SizedBox(height: 16),

                  // Avatar Style Picker (When editing)
                  if (_isEditing) ...[
                    const Text(
                      'AVATAR PHOTO STYLE',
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
                            padding: const EdgeInsets.all(10),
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
                              size: 20,
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 18),
                  ],

                  // Editable Form Fields
                  const Text(
                    'PERSONALIZED DETAILS',
                    style: TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.0,
                    ),
                  ),
                  const SizedBox(height: 12),

                  TextField(
                    controller: _nameController,
                    enabled: _isEditing,
                    style: const TextStyle(color: AppColors.textPrimary),
                    decoration: const InputDecoration(
                      labelText: 'Full Name',
                      prefixIcon: Icon(Icons.badge_outlined, size: 20),
                    ),
                  ),
                  const SizedBox(height: 12),

                  TextField(
                    controller: _emailController,
                    enabled: _isEditing,
                    keyboardType: TextInputType.emailAddress,
                    style: const TextStyle(color: AppColors.textPrimary),
                    decoration: const InputDecoration(
                      labelText: 'Email Address',
                      prefixIcon: Icon(Icons.email_outlined, size: 20),
                    ),
                  ),
                  const SizedBox(height: 12),

                  TextField(
                    controller: _roleController,
                    enabled: _isEditing,
                    style: const TextStyle(color: AppColors.textPrimary),
                    decoration: const InputDecoration(
                      labelText: 'Role / Target Focus Area',
                      prefixIcon: Icon(Icons.work_outline_rounded, size: 20),
                    ),
                  ),
                  const SizedBox(height: 12),

                  TextField(
                    controller: _bioController,
                    enabled: _isEditing,
                    maxLines: 2,
                    style: const TextStyle(color: AppColors.textPrimary),
                    decoration: const InputDecoration(
                      labelText: 'Core Objective & Bio',
                      prefixIcon: Icon(Icons.notes_rounded, size: 20),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Action Buttons
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (_isEditing) ...[
                        TextButton(
                          onPressed: () {
                            setState(() {
                              _initControllers(profile);
                              _isEditing = false;
                            });
                          },
                          child: const Text('Cancel'),
                        ),
                        const SizedBox(width: 10),
                      ],
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: AppColors.textOnPrimary,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 10),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: () {
                          if (_isEditing) {
                            _saveProfile();
                          } else {
                            setState(() {
                              _isEditing = true;
                            });
                          }
                        },
                        icon: Icon(
                            _isEditing ? Icons.save_rounded : Icons.edit_outlined,
                            size: 16),
                        label: Text(
                          _isEditing ? 'Save Details' : 'Edit Details',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Clean Local Preferences Section (Drift Text Removed!)
            _buildSettingsGroup('Fast Local Persistence', [
              _buildListTile(
                icon: Icons.storage_rounded,
                title: 'PERFORMX Fast Local Store',
                subtitle:
                    'Zero-Auth Storage • ${perfState.goals.length} Goals • ${perfState.focusSessions.length} Focus Logs',
                onTap: () {},
              ),
              _buildListTile(
                icon: Icons.security_rounded,
                title: 'Privacy & Single-Owner Device',
                subtitle: 'All productivity logs remain 100% local on your device',
                onTap: () {},
              ),
            ]),
            const SizedBox(height: 16),

            _buildSettingsGroup('Developer & Data Tools', [
              _buildListTile(
                icon: Icons.science_rounded,
                title: 'Seed Sample Data',
                subtitle:
                    'Populate sample goals, focus sessions & activity logs',
                onTap: () async {
                  await repo.seedSampleData();
                  await ref.read(performanceProvider.notifier).refresh();
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content:
                          Text('⚡ Sample data seeded into local storage!'),
                      backgroundColor: AppColors.accentSage,
                    ),
                  );
                },
              ),
            ]),
          ],
        ),
      ),
    );
  }

  Widget _buildSettingsGroup(String title, List<Widget> children) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: Text(
            title,
            style: const TextStyle(
              color: AppColors.textMuted,
              fontSize: 12,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.0,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: AppColors.cardBackground,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(children: children),
        ),
      ],
    );
  }

  Widget _buildListTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return ListTile(
      leading: Icon(icon, color: AppColors.primary),
      title: Text(
        title,
        style: const TextStyle(
          color: AppColors.textPrimary,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: const TextStyle(
          color: AppColors.textMuted,
          fontSize: 12,
        ),
      ),
      trailing:
          const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
      onTap: onTap,
    );
  }
}

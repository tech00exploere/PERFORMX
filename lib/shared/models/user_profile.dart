import 'dart:convert';

class UserProfile {
  final String name;
  final String email;
  final String bio;
  final String avatarUrl; // Custom avatar URL or preset avatar icon key
  final String targetRole; // e.g. 'Software Engineer', 'Student', 'Professional'

  UserProfile({
    required this.name,
    required this.email,
    required this.bio,
    required this.avatarUrl,
    required this.targetRole,
  });

  factory UserProfile.defaultProfile() {
    return UserProfile(
      name: 'Alex Developer',
      email: 'alex.dev@performx.app',
      bio: 'Own your goals. Measure your effort. Improve every day.',
      avatarUrl: 'preset_1',
      targetRole: 'Software Engineer',
    );
  }

  UserProfile copyWith({
    String? name,
    String? email,
    String? bio,
    String? avatarUrl,
    String? targetRole,
  }) {
    return UserProfile(
      name: name ?? this.name,
      email: email ?? this.email,
      bio: bio ?? this.bio,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      targetRole: targetRole ?? this.targetRole,
    );
  }

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      name: json['name']?.toString() ?? 'Alex Developer',
      email: json['email']?.toString() ?? 'alex.dev@performx.app',
      bio: json['bio']?.toString() ?? 'Personal Performance & Self-Improvement',
      avatarUrl: json['avatarUrl']?.toString() ?? 'preset_1',
      targetRole: json['targetRole']?.toString() ?? 'Software Engineer',
    );
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'email': email,
        'bio': bio,
        'avatarUrl': avatarUrl,
        'targetRole': targetRole,
      };

  String toRawJson() => jsonEncode(toJson());

  factory UserProfile.fromRawJson(String str) =>
      UserProfile.fromJson(jsonDecode(str) as Map<String, dynamic>);
}

class AppUser {
  final String id;
  final String email;
  final String username;
  final String? token;

  AppUser({
    required this.id,
    required this.email,
    required this.username,
    this.token,
  });

  factory AppUser.fromJson(Map<String, dynamic> json, {String? token}) {
    return AppUser(
      id: json['id']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      username: json['username']?.toString() ?? '',
      token: token ?? json['token']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'email': email,
      'username': username,
      'token': token,
    };
  }

  AppUser copyWith({
    String? id,
    String? email,
    String? username,
    String? token,
  }) {
    return AppUser(
      id: id ?? this.id,
      email: email ?? this.email,
      username: username ?? this.username,
      token: token ?? this.token,
    );
  }
}

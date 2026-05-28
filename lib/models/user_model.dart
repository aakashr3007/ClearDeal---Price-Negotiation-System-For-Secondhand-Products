class User {
  final String id;
  final String name;
  final String email;
  final String phone;
  final String profileImage;
  final String location;
  final DateTime joinedDate;
  final double rating;
  final int totalSales;
  final bool isVerified;

  User({
    required this.id,
    required this.name,
    required this.email,
    required this.phone,
    required this.profileImage,
    required this.location,
    required this.joinedDate,
    this.rating = 0.0,
    this.totalSales = 0,
    this.isVerified = false,
  });

  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: json['id'] ?? '',
      name: json['name'] ?? '',
      email: json['email'] ?? '',
      phone: json['phone'] ?? '',
      profileImage: json['profileImage'] ?? '',
      location: json['location'] ?? '',
      joinedDate: DateTime.parse(
        json['joinedDate'] ?? DateTime.now().toIso8601String(),
      ),
      rating: (json['rating'] ?? 0).toDouble(),
      totalSales: json['totalSales'] ?? 0,
      isVerified: json['isVerified'] ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'email': email,
      'phone': phone,
      'profileImage': profileImage,
      'location': location,
      'joinedDate': joinedDate.toIso8601String(),
      'rating': rating,
      'totalSales': totalSales,
      'isVerified': isVerified,
    };
  }

  // Get initials for avatar
  String get initials {
    if (name.isEmpty) return '?';
    final nameParts = name.split(' ');
    if (nameParts.length > 1) {
      return '${nameParts[0][0]}${nameParts[1][0]}'.toUpperCase();
    }
    return name[0].toUpperCase();
  }

  // Get formatted join date
  String get formattedJoinDate {
    final month = joinedDate.month.toString().padLeft(2, '0');
    final year = joinedDate.year;
    return 'Joined $month/$year';
  }

  // Check if user is a top seller
  bool get isTopSeller => rating >= 4.5 && totalSales >= 20;

  // Get user level based on sales
  String get level {
    if (totalSales >= 50) return 'Expert Seller';
    if (totalSales >= 20) return 'Advanced Seller';
    if (totalSales >= 5) return 'Intermediate Seller';
    return 'New Seller';
  }
}

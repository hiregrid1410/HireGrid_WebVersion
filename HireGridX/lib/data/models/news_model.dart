class NewsPostModel {
  final String id;
  final String title;
  final String body;
  final String? imageUrl;
  final String status;
  final String platform;
  final DateTime? publishedAt;
  final DateTime? createdAt;

  const NewsPostModel({
    required this.id,
    required this.title,
    required this.body,
    this.imageUrl,
    this.status = 'published',
    this.platform = 'app',
    this.publishedAt,
    this.createdAt,
  });

  factory NewsPostModel.fromJson(Map<String, dynamic> json) {
    return NewsPostModel(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      body: json['body']?.toString() ?? '',
      imageUrl: json['imageUrl']?.toString() ?? json['image_url']?.toString(),
      status: json['status']?.toString() ?? 'published',
      platform: json['platform']?.toString() ?? 'app',
      publishedAt: json['publishedAt'] != null || json['published_at'] != null
          ? DateTime.tryParse(json['publishedAt']?.toString() ?? json['published_at']?.toString() ?? '')
          : null,
      createdAt: json['createdAt'] != null || json['created_at'] != null
          ? DateTime.tryParse(json['createdAt']?.toString() ?? json['created_at']?.toString() ?? '')
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'body': body,
      'imageUrl': imageUrl,
      'status': status,
      'platform': platform,
      'publishedAt': publishedAt?.toIso8601String(),
      'createdAt': createdAt?.toIso8601String(),
    };
  }
}


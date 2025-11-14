class Recipe {
  final String id;
  final String userId;
  final String title;
  final String? description;
  final String ingredients;
  final String instructions;
  final int? cookingTime;
  final String? difficulty;
  final String? imageUrl;
  final DateTime createdAt;
  final DateTime updatedAt;

  Recipe({
    required this.id,
    required this.userId,
    required this.title,
    this.description,
    required this.ingredients,
    required this.instructions,
    this.cookingTime,
    this.difficulty,
    this.imageUrl,
    required this.createdAt,
    required this.updatedAt,
  });

  factory Recipe.fromJson(Map<String, dynamic> json) {
    return Recipe(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      title: json['title'] as String,
      description: json['description'] as String?,
      ingredients: json['ingredients'] as String,
      instructions: json['instructions'] as String,
      cookingTime: json['cooking_time'] as int?,
      difficulty: json['difficulty'] as String?,
      imageUrl: json['image_url'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user_id': userId,
      'title': title,
      'description': description,
      'ingredients': ingredients,
      'instructions': instructions,
      'cooking_time': cookingTime,
      'difficulty': difficulty,
      'image_url': imageUrl,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }
}
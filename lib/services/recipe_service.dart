import 'dart:io';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/recipe.dart';

class RecipeService {
  static final SupabaseClient _supabase = Supabase.instance.client;

  // Получение потока всех рецептов
  static Stream<List<Recipe>> getRecipesStream() {
    return _supabase
        .from('recipes')
        .stream(primaryKey: ['id'])
        .order('created_at', ascending: false)
        .map((maps) => maps.map((map) => Recipe.fromJson(map)).toList());
  }

  // Получение рецептов текущего пользователя
  static Stream<List<Recipe>> getUserRecipesStream() {
    final userId = _supabase.auth.currentUser!.id;
    return _supabase
        .from('recipes')
        .stream(primaryKey: ['id'])
        .eq('user_id', userId)
        .order('created_at', ascending: false)
        .map((maps) => maps.map((map) => Recipe.fromJson(map)).toList());
  }

  // Создание рецепта
  static Future<Recipe> createRecipe(Recipe recipe) async {
    final json = recipe.toJson();
    // Удаляем ID если он пустой, чтобы Supabase сгенерировал его автоматически
    if (json['id'] == null || json['id'] == '') {
      json.remove('id');
    }
    final response = await _supabase
        .from('recipes')
        .insert(json)
        .select()
        .single();
    return Recipe.fromJson(response);
  }

  // Обновление рецепта
  static Future<void> updateRecipe(Recipe recipe) async {
    await _supabase
        .from('recipes')
        .update(recipe.toJson())
        .eq('id', recipe.id);
  }

  // Удаление рецепта
  static Future<void> deleteRecipe(String recipeId) async {
    await _supabase.from('recipes').delete().eq('id', recipeId);
  }

  // Загрузка изображения
  static Future<String?> uploadImage(String recipeId, String filePath) async {
    try {
      final fileExtension = filePath.split('.').last;
      final fileName = '$recipeId.${DateTime.now().millisecondsSinceEpoch}.$fileExtension';
      final file = File(filePath);
      
      await _supabase.storage
          .from('recipe-images')
          .upload(fileName, file, fileOptions: FileOptions(
            upsert: true,
            contentType: 'image/$fileExtension',
          ));

      // Получаем signed URL (работает для публичных и приватных bucket'ов)
      final signedUrl = await _supabase.storage
          .from('recipe-images')
          .createSignedUrl(fileName, 60 * 60 * 24 * 365); // 1 год
      return signedUrl;
    } catch (e) {
      print('Error uploading image: $e');
      return null;
    }
  }

  // Получение URL изображения (конвертирует публичный URL в signed URL если нужно)
  static Future<String?> getImageUrl(String? imageUrl) async {
    if (imageUrl == null || imageUrl.isEmpty) return null;
    
    // Если это signed URL (содержит токен), возвращаем как есть
    if (imageUrl.contains('token=') || imageUrl.contains('/sign/')) {
      return imageUrl;
    }
    
    // Извлекаем имя файла из URL
    String fileName;
    try {
      if (imageUrl.contains('/object/public/recipe-images/')) {
        // Извлекаем имя файла из публичного URL
        fileName = imageUrl.split('/object/public/recipe-images/').last.split('?').first;
      } else if (imageUrl.contains('/recipe-images/')) {
        // Извлекаем имя файла из другого формата URL
        fileName = imageUrl.split('/recipe-images/').last.split('?').first;
      } else if (imageUrl.startsWith('http://') || imageUrl.startsWith('https://')) {
        // Если это полный URL, пытаемся извлечь имя файла из пути
        final uri = Uri.parse(imageUrl);
        // Ищем сегмент после recipe-images
        final pathSegments = uri.pathSegments;
        final recipeImagesIndex = pathSegments.indexOf('recipe-images');
        if (recipeImagesIndex != -1 && recipeImagesIndex < pathSegments.length - 1) {
          fileName = pathSegments.sublist(recipeImagesIndex + 1).join('/');
        } else {
          fileName = pathSegments.last;
        }
        // Убираем query параметры если есть
        fileName = fileName.split('?').first;
      } else {
        // Если это просто имя файла
        fileName = imageUrl.split('?').first;
      }
    } catch (e) {
      print('Error parsing image URL: $e');
      // Если не удалось распарсить, пытаемся использовать последний сегмент пути
      final uri = Uri.tryParse(imageUrl);
      if (uri != null && uri.pathSegments.isNotEmpty) {
        fileName = uri.pathSegments.last.split('?').first;
      } else {
        fileName = imageUrl.split('/').last.split('?').first;
      }
    }
    
    // Всегда используем signed URL для надежности
    try {
      print('Getting signed URL for fileName: $fileName');
      final signedUrl = await _supabase.storage
          .from('recipe-images')
          .createSignedUrl(fileName, 60 * 60 * 24 * 365); // 1 год
      print('Got signed URL: $signedUrl');
      return signedUrl;
    } catch (e) {
      print('Error getting signed URL for fileName "$fileName": $e');
      print('Original imageUrl was: $imageUrl');
      // Если не получилось получить signed URL, возвращаем оригинальный URL
      return imageUrl;
    }
  }

  // Удаление изображения
  static Future<void> deleteImage(String imageUrl) async {
    try {
      final fileName = imageUrl.split('/').last;
      await _supabase.storage
          .from('recipe-images')
          .remove([fileName]);
    } catch (e) {
      print('Error deleting image: $e');
    }
  }
}
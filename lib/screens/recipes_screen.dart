import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../services/recipe_service.dart';
import '../models/recipe.dart';
import '../widgets/recipe_image.dart';
import 'recipe_edit_screen.dart';

class RecipesScreen extends StatefulWidget {
  const RecipesScreen({super.key});

  @override
  State<RecipesScreen> createState() => _RecipesScreenState();
}

class _RecipesScreenState extends State<RecipesScreen> {
  final SupabaseClient _supabase = Supabase.instance.client;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Книга рецептов'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () => _supabase.auth.signOut(),
          ),
        ],
      ),
      body: _buildRecipesList(),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _openRecipeEditor(null),
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _buildRecipesList() {
    return StreamBuilder<List<Recipe>>(
      stream: RecipeService.getRecipesStream(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(child: Text('Ошибка: ${snapshot.error}'));
        }

        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final recipes = snapshot.data!;
        final currentUserId = _supabase.auth.currentUser?.id;

        if (recipes.isEmpty) {
          return const Center(child: Text('Пока нет рецептов'));
        }

        return ListView.builder(
          padding: const EdgeInsets.all(8),
          itemCount: recipes.length,
          itemBuilder: (context, index) {
            final recipe = recipes[index];
            final isOwner = recipe.userId == currentUserId;
            return _buildRecipeCard(recipe, isOwner: isOwner);
          },
        );
      },
    );
  }

  Widget _buildRecipeCard(Recipe recipe, {bool isOwner = false}) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
      child: ListTile(
        leading: recipe.imageUrl != null
            ? FutureBuilder<String?>(
                future: RecipeService.getImageUrl(recipe.imageUrl),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const CircleAvatar(
                      radius: 25,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    );
                  }
                  
                  if (snapshot.hasError || !snapshot.hasData) {
                    return const CircleAvatar(
                      radius: 25,
                      child: Icon(Icons.error),
                    );
                  }
                  
                  return CircleAvatar(
                    radius: 25,
                    backgroundImage: CachedNetworkImageProvider(snapshot.data!),
                    onBackgroundImageError: (exception, stackTrace) {
                      debugPrint('Ошибка загрузки изображения: $exception');
                    },
                  );
                },
              )
            : const CircleAvatar(
                child: Icon(Icons.restaurant),
                radius: 25,
              ),
        title: Text(recipe.title),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (recipe.description != null) 
              Text(
                recipe.description!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            const SizedBox(height: 4),
            Row(
              children: [
                if (recipe.cookingTime != null) 
                  Row(
                    children: [
                      const Icon(Icons.timer, size: 14),
                      const SizedBox(width: 4),
                      Text('${recipe.cookingTime} мин'),
                    ],
                  ),
                if (recipe.cookingTime != null && recipe.difficulty != null)
                  const Text(' • '),
                if (recipe.difficulty != null)
                  Text(_getDifficultyText(recipe.difficulty!)),
              ],
            ),
          ],
        ),
        trailing: isOwner
            ? PopupMenuButton<String>(
                onSelected: (value) {
                  if (value == 'edit') {
                    _openRecipeEditor(recipe);
                  } else if (value == 'delete') {
                    _deleteRecipe(recipe);
                  }
                },
                itemBuilder: (context) => [
                  const PopupMenuItem(
                    value: 'edit',
                    child: Row(
                      children: [
                        Icon(Icons.edit, size: 20),
                        SizedBox(width: 8),
                        Text('Редактировать'),
                      ],
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'delete',
                    child: Row(
                      children: [
                        Icon(Icons.delete, size: 20, color: Colors.red),
                        SizedBox(width: 8),
                        Text('Удалить', style: TextStyle(color: Colors.red)),
                      ],
                    ),
                  ),
                ],
              )
            : null,
        onTap: () => _showRecipeDetails(recipe, isOwner: isOwner),
      ),
    );
  }

  String _getDifficultyText(String difficulty) {
    switch (difficulty) {
      case 'easy': return 'Легко';
      case 'medium': return 'Средне';
      case 'hard': return 'Сложно';
      default: return difficulty;
    }
  }

  void _openRecipeEditor(Recipe? recipe) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => RecipeEditScreen(recipe: recipe),
      ),
    );
    
    // Если рецепт был удален, показываем сообщение
    if (result == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Рецепт удален')),
      );
    }
  }

  Future<void> _deleteRecipe(Recipe recipe) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Удалить рецепт?'),
        content: Text('Вы уверены, что хотите удалить рецепт "${recipe.title}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Отмена'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Удалить'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        // Удаляем изображение если есть
        if (recipe.imageUrl != null) {
          await RecipeService.deleteImage(recipe.imageUrl!);
        }
        // Удаляем рецепт
        await RecipeService.deleteRecipe(recipe.id);
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Рецепт удален')),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Ошибка удаления: $e')),
          );
        }
      }
    }
  }

  void _showRecipeDetails(Recipe recipe, {bool isOwner = false}) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Expanded(child: Text(recipe.title)),
            if (isOwner)
              IconButton(
                icon: const Icon(Icons.edit),
                onPressed: () {
                  Navigator.pop(context);
                  _openRecipeEditor(recipe);
                },
              ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (recipe.imageUrl != null)
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: RecipeImage(
                    imageUrl: recipe.imageUrl,
                    height: 200,
                    fit: BoxFit.cover,
                  ),
                ),
              if (recipe.description != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    recipe.description!,
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                ),
              if (recipe.cookingTime != null || recipe.difficulty != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Row(
                    children: [
                      if (recipe.cookingTime != null)
                        Row(
                          children: [
                            const Icon(Icons.timer, size: 18),
                            const SizedBox(width: 4),
                            Text('${recipe.cookingTime} мин'),
                          ],
                        ),
                      if (recipe.cookingTime != null && recipe.difficulty != null)
                        const SizedBox(width: 16),
                      if (recipe.difficulty != null)
                        Text('Сложность: ${_getDifficultyText(recipe.difficulty!)}'),
                    ],
                  ),
                ),
              const Padding(
                padding: EdgeInsets.only(top: 16, bottom: 8),
                child: Text(
                  'Ингредиенты:',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
              ),
              Text(recipe.ingredients),
              const Padding(
                padding: EdgeInsets.only(top: 16, bottom: 8),
                child: Text(
                  'Инструкции:',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
              ),
              Text(recipe.instructions),
            ],
          ),
        ),
        actions: [
          if (isOwner)
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                _deleteRecipe(recipe);
              },
              style: TextButton.styleFrom(foregroundColor: Colors.red),
              child: const Text('Удалить'),
            ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Закрыть'),
          ),
        ],
      ),
    );
  }
}
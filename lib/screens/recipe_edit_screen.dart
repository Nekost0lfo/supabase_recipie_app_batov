import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/recipe.dart';
import '../services/recipe_service.dart';
import '../widgets/recipe_image.dart';

class RecipeEditScreen extends StatefulWidget {
  final Recipe? recipe;
  
  const RecipeEditScreen({super.key, this.recipe});

  @override
  State<RecipeEditScreen> createState() => _RecipeEditScreenState();
}

class _RecipeEditScreenState extends State<RecipeEditScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _ingredientsController = TextEditingController();
  final _instructionsController = TextEditingController();
  final _cookingTimeController = TextEditingController();
  
  String? _difficulty;
  File? _imageFile;
  bool _isLoading = false;
  bool _imageRemoved = false; // Флаг для отслеживания удаления изображения

  @override
  void initState() {
    super.initState();
    if (widget.recipe != null) {
      _titleController.text = widget.recipe!.title;
      _descriptionController.text = widget.recipe!.description ?? '';
      _ingredientsController.text = widget.recipe!.ingredients;
      _instructionsController.text = widget.recipe!.instructions;
      _cookingTimeController.text = widget.recipe!.cookingTime?.toString() ?? '';
      _difficulty = widget.recipe!.difficulty;
    }
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );
    
    if (pickedFile != null) {
      setState(() {
        _imageFile = File(pickedFile.path);
        _imageRemoved = false; // Сбрасываем флаг при выборе нового изображения
      });
    }
  }

  Future<void> _removeImage() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Удалить изображение?'),
        content: const Text('Вы уверены, что хотите удалить изображение рецепта?'),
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
      setState(() {
        _imageFile = null;
        _imageRemoved = true;
      });
      
      // Если редактируем существующий рецепт, удаляем изображение из storage
      if (widget.recipe != null && widget.recipe!.imageUrl != null) {
        try {
          await RecipeService.deleteImage(widget.recipe!.imageUrl!);
        } catch (e) {
          debugPrint('Ошибка удаления изображения: $e');
        }
      }
    }
  }

  Future<void> _saveRecipe() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final userId = Supabase.instance.client.auth.currentUser!.id;
      final now = DateTime.now();
      
      String? imageUrl;
      String recipeId;
      
      if (widget.recipe == null) {
        // Для нового рецепта: создаем сначала без изображения, получаем ID из ответа, затем загружаем изображение
        final recipe = Recipe(
          id: '', // Будет сгенерирован Supabase
          userId: userId,
          title: _titleController.text.trim(),
          description: _descriptionController.text.trim().isEmpty 
              ? null 
              : _descriptionController.text.trim(),
          ingredients: _ingredientsController.text.trim(),
          instructions: _instructionsController.text.trim(),
          cookingTime: _cookingTimeController.text.trim().isEmpty
              ? null
              : int.tryParse(_cookingTimeController.text.trim()),
          difficulty: _difficulty,
          imageUrl: null,
          createdAt: now,
          updatedAt: now,
        );
        
        final createdRecipe = await RecipeService.createRecipe(recipe);
        recipeId = createdRecipe.id;
        
        // Загружаем изображение после создания рецепта
        if (_imageFile != null) {
          imageUrl = await RecipeService.uploadImage(recipeId, _imageFile!.path);
          // Обновляем рецепт с URL изображения
          final updatedRecipe = Recipe(
            id: recipeId,
            userId: userId,
            title: _titleController.text.trim(),
            description: _descriptionController.text.trim().isEmpty 
                ? null 
                : _descriptionController.text.trim(),
            ingredients: _ingredientsController.text.trim(),
            instructions: _instructionsController.text.trim(),
            cookingTime: _cookingTimeController.text.trim().isEmpty
                ? null
                : int.tryParse(_cookingTimeController.text.trim()),
            difficulty: _difficulty,
            imageUrl: imageUrl,
            createdAt: createdRecipe.createdAt,
            updatedAt: DateTime.now(),
          );
          await RecipeService.updateRecipe(updatedRecipe);
        }
      } else {
        // Для существующего рецепта
        recipeId = widget.recipe!.id;
        
        // Загружаем изображение если есть новое
        if (_imageFile != null) {
          imageUrl = await RecipeService.uploadImage(recipeId, _imageFile!.path);
        } else if (_imageRemoved) {
          // Изображение было удалено пользователем
          imageUrl = null;
        } else {
          // Сохраняем существующее изображение
          imageUrl = widget.recipe!.imageUrl;
        }

        final recipe = Recipe(
          id: recipeId,
          userId: userId,
          title: _titleController.text.trim(),
          description: _descriptionController.text.trim().isEmpty 
              ? null 
              : _descriptionController.text.trim(),
          ingredients: _ingredientsController.text.trim(),
          instructions: _instructionsController.text.trim(),
          cookingTime: _cookingTimeController.text.trim().isEmpty
              ? null
              : int.tryParse(_cookingTimeController.text.trim()),
          difficulty: _difficulty,
          imageUrl: imageUrl,
          createdAt: widget.recipe!.createdAt,
          updatedAt: now,
        );

        await RecipeService.updateRecipe(recipe);
      }

      if (mounted) {
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Ошибка сохранения: $e')),
        );
      }
    }

    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _deleteRecipe() async {
    if (widget.recipe == null) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Удалить рецепт?'),
        content: Text('Вы уверены, что хотите удалить рецепт "${widget.recipe!.title}"?'),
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

    if (confirm == true && mounted) {
      setState(() => _isLoading = true);

      try {
        // Удаляем изображение если есть
        if (widget.recipe!.imageUrl != null) {
          await RecipeService.deleteImage(widget.recipe!.imageUrl!);
        }
        // Удаляем рецепт
        await RecipeService.deleteRecipe(widget.recipe!.id);
        
        if (mounted) {
          Navigator.pop(context, true); // Возвращаем true чтобы показать сообщение
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Ошибка удаления: $e')),
          );
          setState(() => _isLoading = false);
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.recipe == null ? 'Новый рецепт' : 'Редактировать рецепт'),
        actions: [
          if (widget.recipe != null)
            IconButton(
              onPressed: _isLoading ? null : _deleteRecipe,
              icon: const Icon(Icons.delete),
              color: Colors.red,
            ),
          IconButton(
            onPressed: _isLoading ? null : _saveRecipe,
            icon: _isLoading 
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.save),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: ListView(
            children: [
              // Превью изображения
              Stack(
                children: [
                  GestureDetector(
                    onTap: _pickImage,
                    child: Container(
                      height: 200,
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: _imageFile != null
                          ? ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Image.file(_imageFile!, fit: BoxFit.cover),
                            )
                          : widget.recipe?.imageUrl != null
                              ? ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: RecipeImage(
                                    imageUrl: widget.recipe!.imageUrl,
                                    fit: BoxFit.cover,
                                  ),
                                )
                              : const Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.add_photo_alternate, size: 50),
                                    Text('Нажмите, чтобы добавить фото'),
                                  ],
                                ),
                    ),
                  ),
                  if ((_imageFile != null || (widget.recipe?.imageUrl != null && !_imageRemoved)))
                    Positioned(
                      top: 8,
                      right: 8,
                      child: Material(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(20),
                        child: IconButton(
                          icon: const Icon(Icons.close, color: Colors.white),
                          onPressed: _removeImage,
                          tooltip: 'Удалить изображение',
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              
              // Название
              TextFormField(
                controller: _titleController,
                decoration: const InputDecoration(
                  labelText: 'Название рецепта*',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Введите название рецепта';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              
              // Описание
              TextFormField(
                controller: _descriptionController,
                decoration: const InputDecoration(
                  labelText: 'Описание',
                  border: OutlineInputBorder(),
                ),
                maxLines: 2,
              ),
              const SizedBox(height: 16),
              
              // Ингредиенты
              TextFormField(
                controller: _ingredientsController,
                decoration: const InputDecoration(
                  labelText: 'Ингредиенты*',
                  border: OutlineInputBorder(),
                  hintText: 'Каждый ингредиент с новой строки',
                ),
                maxLines: 4,
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Введите ингредиенты';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              
              // Инструкции
              TextFormField(
                controller: _instructionsController,
                decoration: const InputDecoration(
                  labelText: 'Инструкции приготовления*',
                  border: OutlineInputBorder(),
                  hintText: 'Пошаговое описание приготовления',
                ),
                maxLines: 6,
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Введите инструкции приготовления';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              
              // Время приготовления и сложность в строке
              Row(
                children: [
                  // Время приготовления
                  Expanded(
                    child: TextFormField(
                      controller: _cookingTimeController,
                      decoration: const InputDecoration(
                        labelText: 'Время (мин)',
                        border: OutlineInputBorder(),
                      ),
                      keyboardType: TextInputType.number,
                    ),
                  ),
                  const SizedBox(width: 16),
                  
                  // Сложность
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      value: _difficulty,
                      decoration: const InputDecoration(
                        labelText: 'Сложность',
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'easy', child: Text('Легко')),
                        DropdownMenuItem(value: 'medium', child: Text('Средне')),
                        DropdownMenuItem(value: 'hard', child: Text('Сложно')),
                      ],
                      onChanged: (value) {
                        setState(() {
                          _difficulty = value;
                        });
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
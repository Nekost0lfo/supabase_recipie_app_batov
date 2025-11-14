import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../services/recipe_service.dart';

/// Виджет для отображения изображения рецепта с автоматическим получением signed URL
class RecipeImage extends StatelessWidget {
  final String? imageUrl;
  final double? width;
  final double? height;
  final BoxFit fit;
  final Widget? placeholder;
  final Widget? errorWidget;

  const RecipeImage({
    super.key,
    required this.imageUrl,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.placeholder,
    this.errorWidget,
  });

  @override
  Widget build(BuildContext context) {
    if (imageUrl == null || imageUrl!.isEmpty) {
      return SizedBox(
        width: width,
        height: height,
        child: errorWidget ?? 
          Container(
            color: Colors.grey[300],
            child: const Icon(Icons.image_not_supported),
          ),
      );
    }

    return FutureBuilder<String?>(
      future: RecipeService.getImageUrl(imageUrl),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return SizedBox(
            width: width,
            height: height,
            child: placeholder ?? const Center(child: CircularProgressIndicator()),
          );
        }

        if (snapshot.hasError || !snapshot.hasData || snapshot.data == null) {
          return SizedBox(
            width: width,
            height: height,
            child: errorWidget ?? 
              Container(
                color: Colors.grey[300],
                child: const Icon(Icons.error, size: 50),
              ),
          );
        }

        final url = snapshot.data!;
        return CachedNetworkImage(
          imageUrl: url,
          width: width,
          height: height,
          fit: fit,
          placeholder: (context, url) => SizedBox(
            width: width,
            height: height,
            child: placeholder ?? const Center(child: CircularProgressIndicator()),
          ),
          errorWidget: (context, url, error) => SizedBox(
            width: width,
            height: height,
            child: errorWidget ?? 
              Container(
                color: Colors.grey[300],
                child: const Icon(Icons.error, size: 50),
              ),
          ),
        );
      },
    );
  }
}


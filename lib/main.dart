import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'app.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  try {
    await Supabase.initialize(
      url: 'https://dvrxspqyqdeprxtdgylj.supabase.co',
      anonKey: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImR2cnhzcHF5cWRlcHJ4dGRneWxqIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NjMwNjEzNjMsImV4cCI6MjA3ODYzNzM2M30.QdwGdpdAeHNSnpTYEfaF83FZZ_1RVkLRnUVd_JpM9Qs',
    );
  } catch (e) {
    // Обработка ошибок инициализации
    debugPrint('Ошибка инициализации Supabase: $e');
  }
  
  runApp(const RecipeApp());
}
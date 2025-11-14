# Книга рецептов на Flutter с Supabase
## Батов Даниил Артемович, ЭФБО-10-23

Мобильное приложение для создания, просмотра, редактирования и удаления рецептов с использованием Flutter и Supabase в качестве backend-решения.

## Настройка Supabase

### 1. Создание проекта

1. Перейдите на [supabase.com](https://supabase.com)
2. Создайте новый проект
3. Дождитесь завершения инициализации

### 2. Получение ключей доступа

После создания проекта перейдите в **Settings → API**:

- **Project URL**: `https://[your-project-ref].supabase.co`
- **anon/public key**: JWT токен для клиентского доступа

**Пример конфигурации:**
```dart
await Supabase.initialize(
  url: 'https://dvrxspqyqdeprxtdgylj.supabase.co',
  anonKey: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...',
);
```
### 3. Настройка Authentication

1. Перейдите в **Authentication → Providers**
2. Включите **Email** провайдер
3. Настройте email templates (опционально)
4. Включите **Email confirmations** для продакшена

### 4. Создание таблицы `recipes`

Перейдите в **SQL Editor** и выполните следующий SQL:

```sql
CREATE TABLE recipes (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  title TEXT NOT NULL,
  description TEXT,
  ingredients TEXT NOT NULL,
  instructions TEXT NOT NULL,
  cooking_time INTEGER,
  difficulty TEXT CHECK (difficulty IN ('easy', 'medium', 'hard')),
  image_url TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_recipes_user_id ON recipes(user_id);
CREATE INDEX idx_recipes_created_at ON recipes(created_at DESC);

CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER update_recipes_updated_at
  BEFORE UPDATE ON recipes
  FOR EACH ROW
  EXECUTE FUNCTION update_updated_at_column();
```

### 5. Настройка Storage для изображений

1. Перейдите в **Storage**
2. Создайте новый bucket `recipe-images`
3. Настройте политики доступа

---

## Зависимости и инициализация

### Зависимости проекта

Файл `pubspec.yaml`:

```yaml
dependencies:
  flutter:
    sdk: flutter
  supabase_flutter: ^2.1.1 
  image_picker: ^1.0.4     
  cached_network_image: ^3.3.0 
```

### Инициализация Supabase

Файл `lib/main.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'app.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  try {
    await Supabase.initialize(
      url: 'https://[your-project-ref].supabase.co',
      anonKey: 'your-anon-key',
    );
  } catch (e) {
    debugPrint('Ошибка инициализации Supabase: $e');
  }
  
  runApp(const RecipeApp());
}
```

### Структура проекта

```
lib/
├── main.dart                 
├── app.dart           
├── models/
│   └── recipe.dart         
├── services/
│   └── recipe_service.dart  
├── screens/
│   ├── auth_screen.dart    
│   ├── recipes_screen.dart  
│   └── recipe_edit_screen.dart 
└── widgets/
    └── recipe_image.dart   
```

---

## Структура таблицы и RLS-политики

### Структура таблицы `recipes`

| Поле | Тип | Описание | Ограничения |
|------|-----|----------|-------------|
| `id` | UUID | Первичный ключ | PRIMARY KEY, DEFAULT gen_random_uuid() |
| `user_id` | UUID | ID пользователя | NOT NULL, FK → auth.users(id) |
| `title` | TEXT | Название рецепта | NOT NULL |
| `description` | TEXT | Описание | NULL |
| `ingredients` | TEXT | Ингредиенты | NOT NULL |
| `instructions` | TEXT | Инструкции приготовления | NOT NULL |
| `cooking_time` | INTEGER | Время приготовления (мин) | NULL |
| `difficulty` | TEXT | Сложность | CHECK IN ('easy', 'medium', 'hard') |
| `image_url` | TEXT | URL изображения | NULL |
| `created_at` | TIMESTAMPTZ | Дата создания | NOT NULL, DEFAULT NOW() |
| `updated_at` | TIMESTAMPTZ | Дата обновления | NOT NULL, DEFAULT NOW() |

### RLS политики
#### 1. Включение RLS

```sql
ALTER TABLE recipes ENABLE ROW LEVEL SECURITY;
```

#### 2. Политика SELECT

**Все пользователи могут читать все рецепты:**
```sql
CREATE POLICY "Anyone can view recipes"
ON recipes
FOR SELECT
USING (true);
```

**Альтернатива для продакшена:**
```sql
CREATE POLICY "Authenticated users can view recipes"
ON recipes
FOR SELECT
TO authenticated
USING (true);
```

#### 3. Политика INSERT

**Только аутентифицированные пользователи могут создавать рецепты:**
```sql
CREATE POLICY "Users can insert their own recipes"
ON recipes
FOR INSERT
TO authenticated
WITH CHECK (auth.uid() = user_id);
```

#### 4. Политика UPDATE

**Пользователи могут обновлять только свои рецепты:**
```sql
CREATE POLICY "Users can update their own recipes"
ON recipes
FOR UPDATE
TO authenticated
USING (auth.uid() = user_id)
WITH CHECK (auth.uid() = user_id);
```

#### 5. Политика DELETE

**Пользователи могут удалять только свои рецепты:**
```sql
CREATE POLICY "Users can delete their own recipes"
ON recipes
FOR DELETE
TO authenticated
USING (auth.uid() = user_id);
```

### Политики Storage для изображений

```sql
-- Политика для загрузки изображений
CREATE POLICY "Users can upload their own images"
ON storage.objects
FOR INSERT
TO authenticated
WITH CHECK (
  bucket_id = 'recipe-images' AND
  (storage.foldername(name))[1] = auth.uid()::text
);

-- Политика для чтения изображений
CREATE POLICY "Anyone can view images"
ON storage.objects
FOR SELECT
USING (bucket_id = 'recipe-images');

-- Политика для удаления изображений
CREATE POLICY "Users can delete their own images"
ON storage.objects
FOR DELETE
TO authenticated
USING (
  bucket_id = 'recipe-images' AND
  (storage.foldername(name))[1] = auth.uid()::text
);
```

---

## Безопасность: RLS в продакшене

### Текущая реализация (для разработки)

В текущей версии приложения используются упрощенные политики для удобства разработки:

```sql
-- Разрешаем всем читать рецепты
CREATE POLICY "Anyone can view recipes"
ON recipes FOR SELECT USING (true);
```

### Рекомендации для продакшена

#### 1. Ограничение доступа только для аутентифицированных пользователей

```sql
-- Удалить старую политику
DROP POLICY IF EXISTS "Anyone can view recipes" ON recipes;

-- Создать новую политику
CREATE POLICY "Authenticated users can view recipes"
ON recipes
FOR SELECT
TO authenticated  -- Только для аутентифицированных
USING (true);
```

#### 2. Строгие политики с проверкой auth.uid()

Все политики должны проверять соответствие `user_id` и `auth.uid()`:

```sql
-- SELECT: пользователи видят все рецепты, но могут редактировать только свои
CREATE POLICY "Authenticated users can view all recipes"
ON recipes
FOR SELECT
TO authenticated
USING (true);

-- INSERT: только свои рецепты
CREATE POLICY "Users can insert their own recipes"
ON recipes
FOR INSERT
TO authenticated
WITH CHECK (auth.uid() = user_id);

-- UPDATE: только свои рецепты
CREATE POLICY "Users can update their own recipes"
ON recipes
FOR UPDATE
TO authenticated
USING (auth.uid() = user_id)
WITH CHECK (auth.uid() = user_id);

-- DELETE: только свои рецепты
CREATE POLICY "Users can delete their own recipes"
ON recipes
FOR DELETE
TO authenticated
USING (auth.uid() = user_id);
```

#### 3. Валидация входных данных

**На уровне базы данных:**
```sql
-- Добавить CHECK ограничения
ALTER TABLE recipes
ADD CONSTRAINT check_title_length CHECK (char_length(title) >= 3 AND char_length(title) <= 200),
ADD CONSTRAINT check_ingredients_not_empty CHECK (char_length(trim(ingredients)) > 0),
ADD CONSTRAINT check_instructions_not_empty CHECK (char_length(trim(instructions)) > 0),
ADD CONSTRAINT check_cooking_time_positive CHECK (cooking_time IS NULL OR cooking_time > 0);
```

**На уровне приложения:**
```dart
// Валидация в форме
validator: (value) {
  if (value == null || value.isEmpty) {
    return 'Поле обязательно для заполнения';
  }
  if (value.length < 3) {
    return 'Минимум 3 символа';
  }
  return null;
}
```

#### 4. Защита Storage

```sql
-- Строгие политики для Storage
CREATE POLICY "Users can upload only to their folder"
ON storage.objects
FOR INSERT
TO authenticated
WITH CHECK (
  bucket_id = 'recipe-images' AND
  (storage.foldername(name))[1] = auth.uid()::text
);
```

#### 5. Использование переменных окружения

**Не храните ключи в коде!**

```dart
// Используйте flutter_dotenv или secure storage
import 'package:flutter_dotenv/flutter_dotenv.dart';

await Supabase.initialize(
  url: dotenv.env['SUPABASE_URL']!,
  anonKey: dotenv.env['SUPABASE_ANON_KEY']!,
);
```

---

1. **Настройки Supabase:**
<img width="1445" height="887" alt="image" src="https://github.com/user-attachments/assets/c5d64804-bb5d-4adc-98c9-dbdc7823b01e" />

<img width="1557" height="797" alt="image" src="https://github.com/user-attachments/assets/94914b4c-8eb3-4e3e-91c5-c9c5072c9bdd" />

<img width="1805" height="878" alt="image" src="https://github.com/user-attachments/assets/e7b7d090-aafc-452c-86aa-d39b70d2dc4e" />


2. **Экран входа:**
<img width="576" height="1280" alt="image" src="https://github.com/user-attachments/assets/33363863-2862-4612-a880-924cdb9217ba" />

<img width="576" height="1280" alt="image" src="https://github.com/user-attachments/assets/b7cbccbb-2c6f-4b6b-b707-176f25c15627" />


<img width="1592" height="386" alt="image" src="https://github.com/user-attachments/assets/69bbcf7a-515c-422e-a56f-fca2d1c390b6" />


3. **Экран со списком рецептов:**
<img width="576" height="1280" alt="image" src="https://github.com/user-attachments/assets/c2ec12b1-660a-4e93-a175-2673ff471462" />


4. **Добавление рецепта:**
<img width="576" height="1280" alt="image" src="https://github.com/user-attachments/assets/67c3b654-83c0-4efd-b967-aa3e50ef962e" />

<img width="576" height="1280" alt="image" src="https://github.com/user-attachments/assets/ce057dc6-b750-45ff-86d4-f7ae37c1b395" />

<img width="576" height="1280" alt="image" src="https://github.com/user-attachments/assets/9e8362ce-aeba-48fb-b1bd-bce15ddc47e2" />


5. **Редактирование:**
<img width="576" height="1280" alt="image" src="https://github.com/user-attachments/assets/6b1ccf3b-2a54-4ce0-a7a4-b428bf2fc447" />

<img width="576" height="1280" alt="image" src="https://github.com/user-attachments/assets/092aa41b-d63a-47c0-b00c-d9aef6c1e46a" />


6. **Удаление:**
<img width="576" height="1280" alt="image" src="https://github.com/user-attachments/assets/66b9f7b4-637e-45e7-b718-21a17f13a575" />

<img width="576" height="1280" alt="image" src="https://github.com/user-attachments/assets/74f40f02-0a00-49f2-a1a1-bc3ce6ec1265" />

<img width="576" height="1280" alt="image" src="https://github.com/user-attachments/assets/94a3a5df-1dbe-4cc0-8929-dd2777d1b021" />


---

## Запуск проекта

1. Клонируйте репозиторий
2. Установите зависимости: `flutter pub get`
3. Настройте Supabase
4. Обновите ключи в `lib/main.dart`
5. Запустите приложение: `flutter run`


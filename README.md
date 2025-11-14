# Книга рецептов на Flutter с Supabase

Мобильное приложение для создания, просмотра, редактирования и удаления рецептов с использованием Flutter и Supabase в качестве backend-решения.

## 📋 Содержание

1. [Описание проекта](#описание-проекта)
2. [Настройка Supabase](#настройка-supabase)
3. [Зависимости и инициализация](#зависимости-и-инициализация)
4. [Структура таблицы и RLS-политики](#структура-таблицы-и-rls-политики)
5. [Ошибки и их решения](#ошибки-и-их-решения)
6. [Безопасность: RLS в продакшене](#безопасность-rls-в-продакшене)
7. [Контрольные вопросы](#контрольные-вопросы)

---

## Описание проекта

Приложение "Книга рецептов" позволяет пользователям:
- Регистрироваться и входить в систему
- Создавать рецепты с изображениями, ингредиентами и инструкциями
- Просматривать все рецепты в едином списке
- Редактировать и удалять свои рецепты
- Загружать изображения в Supabase Storage

### Технологический стек
- **Frontend**: Flutter (Dart)
- **Backend**: Supabase (PostgreSQL, Auth, Storage, Realtime)
- **State Management**: StreamBuilder с Realtime подписками

---

## Настройка Supabase

### 1. Создание проекта

1. Перейдите на [supabase.com](https://supabase.com)
2. Создайте новый проект
3. Дождитесь завершения инициализации (обычно 2-3 минуты)

### 2. Получение ключей доступа

После создания проекта перейдите в **Settings → API**:

- **Project URL**: `https://[your-project-ref].supabase.co`
- **anon/public key**: JWT токен для клиентского доступа
- **service_role key**: ⚠️ **НЕ ИСПОЛЬЗУЙТЕ на клиенте!** Только для серверных операций

**Пример конфигурации:**
```dart
await Supabase.initialize(
  url: 'https://dvrxspqyqdeprxtdgylj.supabase.co',
  anonKey: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...',
);
```

⚠️ **Важно**: В продакшене используйте переменные окружения или secure storage для хранения ключей.

### 3. Настройка Authentication

1. Перейдите в **Authentication → Providers**
2. Включите **Email** провайдер
3. Настройте email templates (опционально)
4. Включите **Email confirmations** для продакшена

### 4. Создание таблицы `recipes`

Перейдите в **SQL Editor** и выполните следующий SQL:

```sql
-- Создание таблицы recipes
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

-- Создание индексов для оптимизации запросов
CREATE INDEX idx_recipes_user_id ON recipes(user_id);
CREATE INDEX idx_recipes_created_at ON recipes(created_at DESC);

-- Функция для автоматического обновления updated_at
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Триггер для автоматического обновления updated_at
CREATE TRIGGER update_recipes_updated_at
  BEFORE UPDATE ON recipes
  FOR EACH ROW
  EXECUTE FUNCTION update_updated_at_column();
```

### 5. Настройка Storage для изображений

1. Перейдите в **Storage**
2. Создайте новый bucket `recipe-images`
3. Настройте политики доступа (см. раздел RLS)

---

## Зависимости и инициализация

### Зависимости проекта

Файл `pubspec.yaml`:

```yaml
dependencies:
  flutter:
    sdk: flutter
  supabase_flutter: ^2.1.1  # Основной пакет для работы с Supabase
  image_picker: ^1.0.4      # Выбор изображений из галереи
  cached_network_image: ^3.3.0  # Кэширование загруженных изображений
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
├── main.dart                 # Точка входа, инициализация Supabase
├── app.dart                  # Корневой виджет приложения, AuthGate
├── models/
│   └── recipe.dart           # Модель данных рецепта
├── services/
│   └── recipe_service.dart   # Сервис для работы с API (CRUD, Storage)
├── screens/
│   ├── auth_screen.dart      # Экран входа/регистрации
│   ├── recipes_screen.dart   # Список всех рецептов
│   └── recipe_edit_screen.dart  # Создание/редактирование рецепта
└── widgets/
    └── recipe_image.dart     # Виджет для отображения изображений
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

### RLS (Row Level Security) политики

⚠️ **Важно**: RLS должен быть включен для всех таблиц, к которым есть клиентский доступ!

#### 1. Включение RLS

```sql
ALTER TABLE recipes ENABLE ROW LEVEL SECURITY;
```

#### 2. Политика SELECT (чтение)

**Все пользователи могут читать все рецепты:**
```sql
CREATE POLICY "Anyone can view recipes"
ON recipes
FOR SELECT
USING (true);
```

**Альтернатива для продакшена (только аутентифицированные):**
```sql
CREATE POLICY "Authenticated users can view recipes"
ON recipes
FOR SELECT
TO authenticated
USING (true);
```

#### 3. Политика INSERT (создание)

**Только аутентифицированные пользователи могут создавать рецепты:**
```sql
CREATE POLICY "Users can insert their own recipes"
ON recipes
FOR INSERT
TO authenticated
WITH CHECK (auth.uid() = user_id);
```

#### 4. Политика UPDATE (обновление)

**Пользователи могут обновлять только свои рецепты:**
```sql
CREATE POLICY "Users can update their own recipes"
ON recipes
FOR UPDATE
TO authenticated
USING (auth.uid() = user_id)
WITH CHECK (auth.uid() = user_id);
```

#### 5. Политика DELETE (удаление)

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

## Ошибки и их решения

### 1. Ошибка инициализации: неправильный URL

**Проблема:**
```dart
// ❌ Неправильно - используется PostgreSQL connection string
url: 'postgresql://postgres:password@db.xxx.supabase.co:5432/postgres'
```

**Решение:**
```dart
// ✅ Правильно - используется HTTPS API URL
url: 'https://xxx.supabase.co'
```

### 2. Ошибка 400 при загрузке изображений

**Проблема:**
```
HTTP request failed, statusCode: 400
/storage/v1/object/public/recipe-images/...
```

**Причина:** Bucket не публичный или используется неправильный метод получения URL.

**Решение:**
- Использовать `createSignedUrl()` вместо `getPublicUrl()` для приватных bucket'ов
- Или настроить bucket как публичный в настройках Storage

```dart
// Получение signed URL (работает для всех bucket'ов)
final signedUrl = await _supabase.storage
    .from('recipe-images')
    .createSignedUrl(fileName, 60 * 60 * 24 * 365); // 1 год
```

### 3. Ошибка при использовании stream() без primaryKey

**Проблема:**
```dart
// ❌ Может вызвать ошибки
.stream()
```

**Решение:**
```dart
// ✅ Всегда указывайте primaryKey
.stream(primaryKey: ['id'])
```

**Объяснение:** `primaryKey` необходим для отслеживания изменений в Realtime. Без него Supabase не может определить, какие строки изменились.

### 4. Ошибка "Undefined name 'Supabase'"

**Проблема:** Отсутствует импорт.

**Решение:**
```dart
import 'package:supabase_flutter/supabase_flutter.dart';
```

### 5. Ошибка при создании рецепта с пустым ID

**Проблема:** Передача пустой строки как ID вызывает ошибку.

**Решение:**
```dart
final json = recipe.toJson();
if (json['id'] == null || json['id'] == '') {
  json.remove('id'); // Удаляем, чтобы Supabase сгенерировал UUID
}
```

### 6. Приложение зависает на черном экране

**Причины:**
- Неправильный URL Supabase
- Ошибка инициализации не обрабатывается
- Проблемы с проверкой состояния аутентификации

**Решение:**
- Добавить try-catch при инициализации
- Добавить индикатор загрузки при проверке auth состояния
- Проверить разрешения в AndroidManifest.xml (INTERNET, ACCESS_NETWORK_STATE)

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

## Контрольные вопросы

### 1. Зачем в stream() указывать primaryKey и что произойдёт, если его не задать?

**Ответ:**

`primaryKey` в методе `stream()` необходим для работы Realtime подписки Supabase. Он указывает, какое поле (или набор полей) является уникальным идентификатором строки.

**Что произойдет без primaryKey:**
- Supabase не сможет отслеживать изменения отдельных строк
- Realtime события могут работать некорректно
- При обновлении данных может произойти дублирование или потеря записей в потоке
- Производительность может снизиться из-за неоптимальной синхронизации

**Пример:**
```dart
// ✅ Правильно
.stream(primaryKey: ['id'])

// ❌ Неправильно - может вызвать ошибки
.stream()
```

**Техническое объяснение:** Supabase использует `primaryKey` для создания уникального идентификатора каждой строки в Realtime канале. При изменении данных Supabase отправляет событие с информацией об измененной строке, используя primaryKey для идентификации.

---

### 2. Чем stream() (Realtime) отличается от обычного select()? Когда использовать каждый из подходов?

**Ответ:**

| Аспект | `select()` | `stream()` (Realtime) |
|--------|-----------|----------------------|
| **Тип запроса** | Одноразовый запрос | Подписка на изменения |
| **Обновление данных** | Требует ручного обновления | Автоматическое обновление |
| **Производительность** | Низкое потребление ресурсов | Постоянное соединение |
| **Использование** | Статические данные | Динамические данные |
| **Сетевой трафик** | Минимальный | Постоянный |

**Когда использовать `select()`:**
- Одноразовая загрузка данных
- Данные редко изменяются
- Нет необходимости в реальном времени
- Профили пользователей, настройки
- Статистика, отчеты

**Когда использовать `stream()`:**
- Необходимость отображения актуальных данных в реальном времени
- Совместная работа нескольких пользователей
- Чат, комментарии, лайки
- Список элементов, которые могут изменяться другими пользователями
- Дашборды с живыми данными

**Пример использования stream():**
```dart
// Автоматическое обновление списка рецептов
StreamBuilder<List<Recipe>>(
  stream: RecipeService.getRecipesStream(),
  builder: (context, snapshot) {
    // Автоматически обновляется при изменении данных в БД
  },
)
```

**Пример использования select():**
```dart
// Одноразовая загрузка данных
final recipes = await _supabase
    .from('recipes')
    .select()
    .order('created_at', ascending: false);
```

---

### 3. Что такое RLS и почему в Supabase она обязательна для клиентского доступа к БД?

**Ответ:**

**RLS (Row Level Security)** — это механизм безопасности на уровне строк в PostgreSQL, который позволяет контролировать доступ к данным на основе политик безопасности.

**Почему RLS обязателен в Supabase:**

1. **Безопасность по умолчанию**: Supabase предоставляет прямой доступ к базе данных через REST API. Без RLS любой пользователь с anon key мог бы читать/изменять все данные.

2. **Защита от SQL-инъекций**: RLS работает на уровне базы данных, защищая от ошибок в клиентском коде.

3. **Гранулярный контроль доступа**: Можно настроить доступ на уровне отдельных строк, а не всей таблицы.

4. **Соответствие best practices**: RLS следует принципу "least privilege" — пользователи получают доступ только к необходимым данным.

**Что происходит без RLS:**
```sql
-- ❌ Без RLS - доступ ко всем данным
SELECT * FROM recipes; -- Любой может видеть все рецепты
DELETE FROM recipes; -- Любой может удалить все рецепты
```

**С RLS:**
```sql
-- ✅ С RLS - доступ только согласно политикам
-- Пользователь видит только свои рецепты или все (в зависимости от политики)
-- Пользователь может удалять только свои рецепты
```

**Пример политики:**
```sql
CREATE POLICY "Users can only see their recipes"
ON recipes
FOR SELECT
TO authenticated
USING (auth.uid() = user_id);
```

---

### 4. Как связаны auth.uid() и поле user_id в таблице? Зачем политики WITH CHECK?

**Ответ:**

**Связь auth.uid() и user_id:**

- `auth.uid()` — это функция Supabase, которая возвращает UUID текущего аутентифицированного пользователя из таблицы `auth.users`
- `user_id` — это поле в таблице `recipes`, которое хранит UUID пользователя-владельца рецепта
- Связь устанавливается через внешний ключ: `user_id UUID REFERENCES auth.users(id)`

**Пример:**
```sql
-- При создании рецепта
INSERT INTO recipes (user_id, title, ...)
VALUES (auth.uid(), 'Борщ', ...);
-- auth.uid() автоматически подставит ID текущего пользователя
```

**Политики USING vs WITH CHECK:**

| Тип | Когда проверяется | Для чего используется |
|-----|------------------|----------------------|
| **USING** | При чтении данных (SELECT) | Определяет, какие строки пользователь может видеть |
| **WITH CHECK** | При записи данных (INSERT/UPDATE) | Определяет, какие данные пользователь может создавать/изменять |

**Пример политики с USING и WITH CHECK:**
```sql
CREATE POLICY "Users can manage their own recipes"
ON recipes
FOR ALL  -- Для всех операций
TO authenticated
USING (auth.uid() = user_id)  -- Может видеть только свои рецепты
WITH CHECK (auth.uid() = user_id);  -- Может создавать/изменять только свои рецепты
```

**Зачем нужен WITH CHECK:**

1. **Защита от подмены user_id**: Без WITH CHECK пользователь мог бы создать рецепт с user_id другого пользователя:
   ```sql
   -- ❌ Без WITH CHECK - пользователь может указать чужой user_id
   INSERT INTO recipes (user_id, title) 
   VALUES ('чужой-uuid', 'Мой рецепт');
   ```

2. **Валидация при UPDATE**: WITH CHECK проверяет, что после обновления данные все еще соответствуют политике:
   ```sql
   -- ❌ Без WITH CHECK - пользователь может изменить user_id на чужой
   UPDATE recipes SET user_id = 'чужой-uuid' WHERE id = 'мой-рецепт';
   ```

3. **Целостность данных**: Гарантирует, что user_id всегда соответствует текущему пользователю.

**Практический пример:**
```sql
-- Политика для UPDATE
CREATE POLICY "Users can update their own recipes"
ON recipes
FOR UPDATE
TO authenticated
USING (auth.uid() = user_id)  -- Может обновлять только свои рецепты
WITH CHECK (auth.uid() = user_id);  -- После обновления user_id должен остаться тем же
```

---

### 5. Как бы вы реализовали пагинацию и поиск по заголовку без перегрузки Realtime-канала?

**Ответ:**

**Проблема:** Realtime подписки не поддерживают пагинацию и фильтрацию напрямую. При большом количестве данных это может перегрузить канал.

**Решение 1: Гибридный подход (рекомендуется)**

Использовать `select()` для начальной загрузки и поиска, `stream()` только для обновлений конкретных записей:

```dart
class RecipeService {
  // Поиск и пагинация через select()
  static Future<List<Recipe>> searchRecipes({
    String? query,
    int limit = 20,
    int offset = 0,
  }) async {
    var request = _supabase
        .from('recipes')
        .select()
        .order('created_at', ascending: false)
        .range(offset, offset + limit - 1);
    
    if (query != null && query.isNotEmpty) {
      request = request.ilike('title', '%$query%');
    }
    
    final response = await request;
    return response.map((map) => Recipe.fromJson(map)).toList();
  }
  
  // Realtime только для отслеживания изменений конкретных записей
  static Stream<Recipe?> watchRecipe(String recipeId) {
    return _supabase
        .from('recipes')
        .stream(primaryKey: ['id'])
        .eq('id', recipeId)
        .map((maps) => maps.isEmpty ? null : Recipe.fromJson(maps.first));
  }
}
```

**Решение 2: Виртуальный список с кэшированием**

```dart
class RecipesScreen extends StatefulWidget {
  @override
  _RecipesScreenState createState() => _RecipesScreenState();
}

class _RecipesScreenState extends State<RecipesScreen> {
  final ScrollController _scrollController = ScrollController();
  List<Recipe> _recipes = [];
  bool _isLoading = false;
  bool _hasMore = true;
  int _offset = 0;
  String? _searchQuery;

  @override
  void initState() {
    super.initState();
    _loadRecipes();
    _scrollController.addListener(_onScroll);
  }

  Future<void> _loadRecipes({bool refresh = false}) async {
    if (_isLoading) return;
    
    setState(() => _isLoading = true);
    
    if (refresh) {
      _offset = 0;
      _recipes.clear();
    }
    
    try {
      final newRecipes = await RecipeService.searchRecipes(
        query: _searchQuery,
        limit: 20,
        offset: _offset,
      );
      
      setState(() {
        _recipes.addAll(newRecipes);
        _offset += newRecipes.length;
        _hasMore = newRecipes.length == 20;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
    }
  }

  void _onScroll() {
    if (_scrollController.position.pixels >= 
        _scrollController.position.maxScrollExtent * 0.9) {
      if (_hasMore && !_isLoading) {
        _loadRecipes();
      }
    }
  }

  void _onSearch(String query) {
    setState(() => _searchQuery = query.isEmpty ? null : query);
    _loadRecipes(refresh: true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          onChanged: _onSearch,
          decoration: InputDecoration(
            hintText: 'Поиск рецептов...',
            border: InputBorder.none,
          ),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: () => _loadRecipes(refresh: true),
        child: ListView.builder(
          controller: _scrollController,
          itemCount: _recipes.length + (_hasMore ? 1 : 0),
          itemBuilder: (context, index) {
            if (index == _recipes.length) {
              return Center(child: CircularProgressIndicator());
            }
            return RecipeCard(recipe: _recipes[index]);
          },
        ),
      ),
    );
  }
}
```

**Решение 3: Debounce для поиска**

```dart
import 'dart:async';

class _RecipesScreenState extends State<RecipesScreen> {
  Timer? _debounceTimer;
  
  void _onSearchChanged(String query) {
    if (_debounceTimer?.isActive ?? false) _debounceTimer!.cancel();
    
    _debounceTimer = Timer(const Duration(milliseconds: 500), () {
      _searchQuery = query.isEmpty ? null : query;
      _loadRecipes(refresh: true);
    });
  }
}
```

**Решение 4: Индексы для оптимизации поиска**

```sql
-- Создание индекса для быстрого поиска по title
CREATE INDEX idx_recipes_title_search ON recipes 
USING gin(to_tsvector('russian', title));

-- Или простой индекс для ILIKE
CREATE INDEX idx_recipes_title_ilike ON recipes (title text_pattern_ops);
```

**Итоговые рекомендации:**

1. ✅ Используйте `select()` с пагинацией для начальной загрузки и поиска
2. ✅ Используйте `stream()` только для отслеживания изменений конкретных записей
3. ✅ Реализуйте debounce для поиска (500-1000ms)
4. ✅ Кэшируйте результаты на клиенте
5. ✅ Используйте индексы в БД для оптимизации поиска
6. ✅ Ограничивайте размер страницы (20-50 записей)
7. ✅ Используйте виртуальную прокрутку для больших списков

---

## 📸 Скриншоты (требуется добавить)

Для завершения отчета необходимо добавить следующие скриншоты:

1. **Настройки Supabase:**
   - Dashboard → Database → таблица `recipes`
   - Список Policies с включенным RLS
   - Storage → bucket `recipe-images`

2. **Экран входа:**
   - Пустая форма входа
   - Форма регистрации

3. **Экран со списком рецептов:**
   - Пустой список (нет рецептов)
   - Список с данными (несколько рецептов)

4. **Добавление рецепта:**
   - Форма создания
   - Рецепт появился в списке

5. **Редактирование:**
   - Форма редактирования
   - Изменения сохранены

6. **Удаление:**
   - Диалог подтверждения
   - Рецепт удален из списка

---

## 🚀 Запуск проекта

1. Клонируйте репозиторий
2. Установите зависимости: `flutter pub get`
3. Настройте Supabase (см. раздел "Настройка Supabase")
4. Обновите ключи в `lib/main.dart`
5. Запустите приложение: `flutter run`

---

## 📝 Лицензия

Этот проект создан в образовательных целях.

---

## 👤 Автор

Проект выполнен в рамках изучения Flutter и Supabase.

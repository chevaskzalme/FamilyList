import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';
import 'package:share_plus/share_plus.dart';

const String baseUrl = 'http://10.0.2.2:8000';

void main() {
  runApp(const FamilyListApp());
}

class FamilyListApp extends StatelessWidget {
  const FamilyListApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'FamilyList',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.green),
        useMaterial3: true,
      ),
      home: const LoginPage(),
    );
  }
}

class Api {
  static Map<String, String> headers(String token) => {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      };
}


// ---------------- ЛОКАЛЬНЫЙ КЭШ ----------------

class SnapshotDatabase {
  static Database? _database;

  static Future<Database> get database async {
    if (_database != null) return _database!;

    final dbPath = await getDatabasesPath();
    _database = await openDatabase(
      path.join(dbPath, 'family_list_cache.db'),
      version: 1,
      onCreate: (db, version) async {
        await db.execute(
          'CREATE TABLE snapshots ('
          'username TEXT NOT NULL, '
          'list_id INTEGER NOT NULL, '
          'list_title TEXT NOT NULL, '
          'products_json TEXT NOT NULL, '
          'updated_at TEXT NOT NULL, '
          'PRIMARY KEY (username, list_id))',
        );
      },
    );
    return _database!;
  }

  static Future<void> save({
    required String username,
    required int listId,
    required String listTitle,
    required List<dynamic> products,
  }) async {
    final db = await database;
    await db.insert(
      'snapshots',
      {
        'username': username,
        'list_id': listId,
        'list_title': listTitle,
        'products_json': jsonEncode(products),
        'updated_at': DateTime.now().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  static Future<Map<String, dynamic>?> read({
    required String username,
    required int listId,
  }) async {
    final db = await database;
    final rows = await db.query(
      'snapshots',
      where: 'username = ? AND list_id = ?',
      whereArgs: [username, listId],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first;
  }

  static Future<void> clearUser(String username) async {
    final db = await database;
    await db.delete(
      'snapshots',
      where: 'username = ?',
      whereArgs: [username],
    );
  }
}

// ---------------- ВСПОМОГАТЕЛЬНЫЕ ДИАЛОГИ ----------------

class TextFormDialog extends StatefulWidget {
  final String title;
  final String label;
  final String initialValue;
  final String secondLabel;
  final String secondInitialValue;

  const TextFormDialog({
    super.key,
    required this.title,
    required this.label,
    this.initialValue = '',
    this.secondLabel = '',
    this.secondInitialValue = '',
  });

  @override
  State<TextFormDialog> createState() => _TextFormDialogState();
}

class _TextFormDialogState extends State<TextFormDialog> {
  late final TextEditingController firstController;
  late final TextEditingController secondController;

  @override
  void initState() {
    super.initState();
    firstController = TextEditingController(text: widget.initialValue);
    secondController =
        TextEditingController(text: widget.secondInitialValue);
  }

  @override
  void dispose() {
    firstController.dispose();
    secondController.dispose();
    super.dispose();
  }

  void submit() {
    final first = firstController.text.trim();
    final second = secondController.text.trim();

    if (first.isEmpty) return;

    Navigator.of(context).pop({
      'first': first,
      'second': second,
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: firstController,
              autofocus: true,
              textInputAction: widget.secondLabel.isEmpty
                  ? TextInputAction.done
                  : TextInputAction.next,
              onSubmitted: (_) {
                if (widget.secondLabel.isEmpty) submit();
              },
              decoration: InputDecoration(
                labelText: widget.label,
                border: const OutlineInputBorder(),
              ),
            ),
            if (widget.secondLabel.isNotEmpty) ...[
              const SizedBox(height: 12),
              TextField(
                controller: secondController,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => submit(),
                decoration: InputDecoration(
                  labelText: widget.secondLabel,
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Отмена'),
        ),
        ElevatedButton(
          onPressed: submit,
          child: const Text('Сохранить'),
        ),
      ],
    );
  }
}

// ---------------- ВХОД ----------------

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final usernameController = TextEditingController();
  final passwordController = TextEditingController();

  bool isLoading = false;
  String errorMessage = '';

  Future<void> login() async {
    if (isLoading) return;

    setState(() {
      isLoading = true;
      errorMessage = '';
    });

    try {
      final response = await http.post(
        Uri.parse('$baseUrl/login'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'username': usernameController.text.trim(),
          'password': passwordController.text,
        }),
      );

      if (!mounted) return;

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => HomePage(
              token: data['access_token'],
              username: data['username'],
            ),
          ),
        );
      } else {
        setState(() {
          errorMessage = 'Неверный логин или пароль';
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        errorMessage = 'Не удалось подключиться к серверу';
      });
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  @override
  void dispose() {
    usernameController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              const Icon(
                Icons.shopping_cart,
                size: 80,
                color: Colors.green,
              ),
              const SizedBox(height: 16),
              const Text(
                'FamilyList',
                style: TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              const Text('Семейный список покупок'),
              const SizedBox(height: 40),
              TextField(
                controller: usernameController,
                decoration: const InputDecoration(
                  labelText: 'Логин',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.person),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: passwordController,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Пароль',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.lock),
                ),
              ),
              const SizedBox(height: 16),
              if (errorMessage.isNotEmpty)
                Text(
                  errorMessage,
                  style: const TextStyle(color: Colors.red),
                ),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: isLoading ? null : login,
                  child: isLoading
                      ? const CircularProgressIndicator()
                      : const Text('Войти'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------- ГЛАВНЫЙ ЭКРАН ----------------
int calculateTotalPages(int totalLists, int pageSize) {
  return totalLists == 0 ? 1 : (totalLists / pageSize).ceil();
}
class HomePage extends StatefulWidget {
  final String token;
  final String username;

  const HomePage({
    super.key,
    required this.token,
    required this.username,
  });

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  List<dynamic> lists = [];
  bool isLoading = true;
  String errorMessage = '';

  final searchController = TextEditingController();
  String currentSearch = '';
  int currentPage = 0;
  final int pageSize = 10;
  int totalLists = 0;

  int get totalPages => calculateTotalPages(totalLists, pageSize);

  @override
  void initState() {
    super.initState();
    loadLists();
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  Future<void> loadLists() async {
    if (!mounted) return;

    setState(() {
      isLoading = true;
      errorMessage = '';
    });

    try {
      final queryParameters = <String, String>{
        'skip': (currentPage * pageSize).toString(),
        'limit': pageSize.toString(),
      };

      if (currentSearch.isNotEmpty) {
        queryParameters['search'] = currentSearch;
      }

      final uri = Uri.parse('$baseUrl/lists')
          .replace(queryParameters: queryParameters);

      final response = await http.get(
        uri,
        headers: Api.headers(widget.token),
      );

      if (!mounted) return;

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        setState(() {
          lists = data['items'] as List<dynamic>;
          totalLists = (data['total'] as num?)?.toInt() ?? lists.length;
          isLoading = false;
        });
      } else {
        setState(() {
          errorMessage = 'Не удалось загрузить списки';
          isLoading = false;
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        errorMessage = 'Ошибка подключения к серверу';
        isLoading = false;
      });
    }
  }

  void searchLists() {
    final newSearch = searchController.text.trim();
    setState(() {
      currentSearch = newSearch;
      currentPage = 0;
    });
    loadLists();
  }

  Future<void> changePage(int newPage) async {
    if (newPage < 0 || newPage >= totalPages || isLoading) return;

    setState(() {
      currentPage = newPage;
    });
    await loadLists();
  }

  Future<void> showListDialog({int? listId, String? oldTitle}) async {
    final result = await showDialog<Map<String, String>>(
      context: context,
      builder: (_) => TextFormDialog(
        title: listId == null ? 'Новый список' : 'Изменить список',
        label: 'Название списка',
        initialValue: oldTitle ?? '',
      ),
    );

    if (result == null || !mounted) return;

    try {
      final response = listId == null
          ? await http.post(
              Uri.parse('$baseUrl/lists'),
              headers: Api.headers(widget.token),
              body: jsonEncode({'title': result['first']}),
            )
          : await http.put(
              Uri.parse('$baseUrl/lists/$listId'),
              headers: Api.headers(widget.token),
              body: jsonEncode({'title': result['first']}),
            );

      if (!mounted) return;

      if (response.statusCode == 200 || response.statusCode == 201) {
        if (listId == null) {
          setState(() {
            currentPage = 0;
            currentSearch = '';
            searchController.clear();
          });
        }
        await loadLists();
      } else {
        showMessage('Не удалось сохранить список');
      }
    } catch (_) {
      if (mounted) showMessage('Ошибка подключения к серверу');
    }
  }

  Future<bool> confirmDeletion(String title) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Подтверждение удаления'),
        content: Text('Вы действительно хотите удалить $title?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Отмена'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Удалить'),
          ),
        ],
      ),
    );
    return result == true;
  }

  Future<void> deleteList(int id) async {
    final confirmed = await confirmDeletion('этот список покупок');
    if (!confirmed || !mounted) return;

    try {
      final response = await http.delete(
        Uri.parse('$baseUrl/lists/$id'),
        headers: Api.headers(widget.token),
      );

      if (!mounted) return;

      if (response.statusCode == 200) {
        await loadLists();
        if (mounted && lists.isEmpty && currentPage > 0) {
          await changePage(currentPage - 1);
        }
      } else {
        showMessage('Не удалось удалить список');
      }
    } catch (_) {
      if (mounted) showMessage('Ошибка подключения к серверу');
    }
  }

  Future<void> logout() async {
    try {
      await http.post(
        Uri.parse('$baseUrl/logout'),
        headers: Api.headers(widget.token),
      );
    } catch (_) {}

    await SnapshotDatabase.clearUser(widget.username);
    if (!mounted) return;

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginPage()),
      (route) => false,
    );
  }

  void showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> shareList(String title) async {
    await SharePlus.instance.share(
      ShareParams(
        text: 'Список покупок: $title',
        subject: 'Список покупок',
      ),
    );
  }

  Widget buildPagination() {
    final firstItem = totalLists == 0 ? 0 : currentPage * pageSize + 1;
    final lastItem = (currentPage * pageSize + lists.length);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            tooltip: 'Предыдущая страница',
            onPressed:
                currentPage > 0 && !isLoading
                    ? () => changePage(currentPage - 1)
                    : null,
            icon: const Icon(Icons.chevron_left),
          ),
          Expanded(
            child: Text(
              '$firstItem–$lastItem из $totalLists  •  Страница ${currentPage + 1} из $totalPages',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12),
            ),
          ),
          IconButton(
            tooltip: 'Следующая страница',
            onPressed:
                currentPage + 1 < totalPages && !isLoading
                    ? () => changePage(currentPage + 1)
                    : null,
            icon: const Icon(Icons.chevron_right),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Мои покупки'),
        backgroundColor: Colors.green.shade100,
        actions: [
          IconButton(
            onPressed: logout,
            icon: const Icon(Icons.logout),
            tooltip: 'Выйти',
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
            child: TextField(
              controller: searchController,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => searchLists(),
              decoration: InputDecoration(
                hintText: 'Поиск по названию списка',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(
                  tooltip: 'Очистить поиск',
                  onPressed: () {
                    searchController.clear();
                    setState(() {
                      currentSearch = '';
                      currentPage = 0;
                    });
                    loadLists();
                  },
                  icon: const Icon(Icons.clear),
                ),
                border: const OutlineInputBorder(),
              ),
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: loadLists,
              child: isLoading
                  ? ListView(
                      children: const [
                        SizedBox(height: 180),
                        Center(child: CircularProgressIndicator()),
                      ],
                    )
                  : errorMessage.isNotEmpty
                      ? ListView(
                          children: [
                            const SizedBox(height: 100),
                            Center(child: Text(errorMessage)),
                            TextButton(
                              onPressed: loadLists,
                              child: const Text('Повторить'),
                            ),
                          ],
                        )
                      : lists.isEmpty
                          ? ListView(
                              children: [
                                const SizedBox(height: 100),
                                const Icon(
                                  Icons.shopping_basket_outlined,
                                  size: 70,
                                  color: Colors.grey,
                                ),
                                const SizedBox(height: 16),
                                Center(
                                  child: Text(
                                    currentSearch.isEmpty
                                        ? 'У вас пока нет списков покупок'
                                        : 'Ничего не найдено',
                                  ),
                                ),
                              ],
                            )
                          : ListView.builder(
                              padding: const EdgeInsets.all(12),
                              itemCount: lists.length,
                              itemBuilder: (context, index) {
                                final item = lists[index];

                                return Card(
                                  child: ListTile(
                                    leading: const CircleAvatar(
                                      child: Icon(Icons.shopping_cart),
                                    ),
                                    title: Text(item['title'].toString()),
                                    onTap: () async {
                                      await Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) => ProductsPage(
                                            token: widget.token,
                                            username: widget.username,
                                            listId: item['id'] as int,
                                            listTitle:
                                                item['title'].toString(),
                                          ),
                                        ),
                                      );
                                      if (mounted) loadLists();
                                    },
                                    trailing: PopupMenuButton<String>(
                                      onSelected: (value) {
                                        if (value == 'edit') {
                                          showListDialog(
                                            listId: item['id'] as int,
                                            oldTitle:
                                                item['title'].toString(),
                                          );
                                        } else if (value == 'delete') {
                                          deleteList(item['id'] as int);
                                        } else if (value == 'share') {
                                          shareList(item['title'].toString());
                                        }
                                      },
                                      itemBuilder: (_) => const [
                                        PopupMenuItem(
                                          value: 'share',
                                          child: Row(
                                            children: [
                                              Icon(Icons.share, size: 20),
                                              SizedBox(width: 8),
                                              Text('Поделиться'),
                                            ],
                                          ),
                                        ),
                                        PopupMenuItem(
                                          value: 'edit',
                                          child: Text('Изменить'),
                                        ),
                                        PopupMenuItem(
                                          value: 'delete',
                                          child: Text('Удалить'),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
            ),
          ),
          if (!isLoading && errorMessage.isEmpty) buildPagination(),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => showListDialog(),
        child: const Icon(Icons.add),
      ),
    );
  }
}

// ---------------- ТОВАРЫ В СПИСКЕ ----------------

class ProductsPage extends StatefulWidget {
  final String token;
  final String username;
  final int listId;
  final String listTitle;

  const ProductsPage({
    super.key,
    required this.token,
    required this.username,
    required this.listId,
    required this.listTitle,
  });

  @override
  State<ProductsPage> createState() => _ProductsPageState();
}

class _ProductsPageState extends State<ProductsPage> {
  List<dynamic> products = [];
  bool isLoading = true;
  String errorMessage = '';
  bool isOffline = false;
  DateTime? lastUpdated;
  final Set<int> busyProductIds = {};

  @override
  void initState() {
    super.initState();
    loadProducts();
  }

  Future<void> loadProducts() async {
    if (!mounted) return;

    setState(() {
      isLoading = true;
      errorMessage = '';
    });

    try {
      final response = await http.get(
        Uri.parse('$baseUrl/lists/${widget.listId}/products'),
        headers: Api.headers(widget.token),
      );

      if (!mounted) return;

      if (response.statusCode == 200) {
        final loadedProducts = jsonDecode(response.body) as List<dynamic>;
        final updated = DateTime.now();

        await SnapshotDatabase.save(
          username: widget.username,
          listId: widget.listId,
          listTitle: widget.listTitle,
          products: loadedProducts,
        );

        if (!mounted) return;
        setState(() {
          products = loadedProducts;
          isOffline = false;
          lastUpdated = updated;
          isLoading = false;
        });
      } else {
        setState(() {
          errorMessage = 'Не удалось загрузить товары';
          isLoading = false;
        });
      }
    } catch (_) {
      try {
        final snapshot = await SnapshotDatabase.read(
          username: widget.username,
          listId: widget.listId,
        );

        if (!mounted) return;

        if (snapshot != null) {
          setState(() {
            products = jsonDecode(snapshot['products_json'] as String)
                as List<dynamic>;
            isOffline = true;
            lastUpdated = DateTime.tryParse(snapshot['updated_at'] as String);
            errorMessage = '';
            isLoading = false;
          });
        } else {
          setState(() {
            isOffline = true;
            errorMessage =
                'Нет подключения к серверу. Для этого списка ещё нет сохранённых данных.';
            isLoading = false;
          });
        }
      } catch (_) {
        if (!mounted) return;
        setState(() {
          errorMessage = 'Не удалось загрузить сохранённые данные';
          isLoading = false;
        });
      }
    }
  }

  Future<void> showProductDialog({int? productId, dynamic oldProduct}) async {
    if (isOffline) return;
    final result = await showDialog<Map<String, String>>(
      context: context,
      builder: (_) => TextFormDialog(
        title: productId == null ? 'Новый товар' : 'Изменить товар',
        label: 'Название товара',
        initialValue: oldProduct?['name']?.toString() ?? '',
        secondLabel: 'Количество',
        secondInitialValue: oldProduct?['quantity']?.toString() ?? '1',
      ),
    );

    if (result == null || !mounted) return;

    try {
      final response = productId == null
          ? await http.post(
              Uri.parse('$baseUrl/lists/${widget.listId}/products'),
              headers: Api.headers(widget.token),
              body: jsonEncode({
                'name': result['first'],
                'quantity': result['second'],
              }),
            )
          : await http.put(
              Uri.parse('$baseUrl/products/$productId'),
              headers: Api.headers(widget.token),
              body: jsonEncode({
                'name': result['first'],
                'quantity': result['second'],
                'purchased': oldProduct['purchased'] == true,
              }),
            );

      if (!mounted) return;

      if (response.statusCode == 200 || response.statusCode == 201) {
        await loadProducts();
      } else {
        showMessage('Не удалось сохранить товар');
      }
    } catch (_) {
      if (mounted) showMessage('Ошибка подключения к серверу');
    }
  }

  Future<void> togglePurchased(dynamic product) async {
    if (isOffline) return;
    final id = product['id'] as int;
    if (busyProductIds.contains(id)) return;

    setState(() => busyProductIds.add(id));

    try {
      final response = await http.put(
        Uri.parse('$baseUrl/products/$id'),
        headers: Api.headers(widget.token),
        body: jsonEncode({
          'name': product['name'],
          'quantity': product['quantity'],
          'purchased': product['purchased'] != true,
        }),
      );

      if (!mounted) return;

      if (response.statusCode == 200) {
        await loadProducts();
      } else {
        showMessage('Не удалось изменить статус товара');
      }
    } catch (_) {
      if (mounted) showMessage('Ошибка подключения к серверу');
    } finally {
      if (mounted) {
        setState(() => busyProductIds.remove(id));
      }
    }
  }

  Future<bool> confirmProductDeletion() async {
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Подтверждение удаления'),
        content: const Text('Вы действительно хотите удалить этот товар?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Отмена'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Удалить'),
          ),
        ],
      ),
    );
    return result == true;
  }

  Future<void> deleteProduct(int id) async {
    if (isOffline) return;
    final confirmed = await confirmProductDeletion();
    if (!confirmed || !mounted) return;

    try {
      final response = await http.delete(
        Uri.parse('$baseUrl/products/$id'),
        headers: Api.headers(widget.token),
      );

      if (!mounted) return;

      if (response.statusCode == 200) {
        await loadProducts();
      } else {
        showMessage('Не удалось удалить товар');
      }
    } catch (_) {
      if (mounted) showMessage('Ошибка подключения к серверу');
    }
  }

  void showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.listTitle),
        backgroundColor: Colors.green.shade100,
      ),
      body: Column(
        children: [
          if (isOffline)
            Container(
              width: double.infinity,
              color: Colors.orange.shade100,
              padding: const EdgeInsets.all(10),
              child: Text(
                'Офлайн-режим • Последнее обновление: '
                '${lastUpdated == null ? 'неизвестно' : lastUpdated!.toLocal().toString().substring(0, 16)}. '
                'Изменения недоступны.',
                textAlign: TextAlign.center,
              ),
            )
          else if (lastUpdated != null)
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text(
                'Последнее обновление: '
                '${lastUpdated!.toLocal().toString().substring(0, 16)}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: loadProducts,
        child: isLoading
            ? ListView(
                children: const [
                  SizedBox(height: 250),
                  Center(child: CircularProgressIndicator()),
                ],
              )
            : errorMessage.isNotEmpty
                ? ListView(
                    children: [
                      const SizedBox(height: 100),
                      Center(child: Text(errorMessage)),
                      TextButton(
                        onPressed: loadProducts,
                        child: const Text('Повторить'),
                      ),
                    ],
                  )
                : products.isEmpty
                    ? ListView(
                        children: const [
                          SizedBox(height: 120),
                          Icon(
                            Icons.shopping_basket_outlined,
                            size: 70,
                            color: Colors.grey,
                          ),
                          SizedBox(height: 16),
                          Center(
                            child: Text('В этом списке пока нет товаров'),
                          ),
                        ],
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(12),
                        itemCount: products.length,
                        itemBuilder: (context, index) {
                          final product = products[index];
                          final id = product['id'] as int;
                          final purchased = product['purchased'] == true;

                          return Card(
                            child: ListTile(
                              leading: Checkbox(
                                value: purchased,
                                onChanged: isOffline || busyProductIds.contains(id)
                                    ? null
                                    : (_) => togglePurchased(product),
                              ),
                              title: Text(
                                product['name'].toString(),
                                style: TextStyle(
                                  decoration: purchased
                                      ? TextDecoration.lineThrough
                                      : null,
                                ),
                              ),
                              subtitle: Text(
                                'Количество: ${product['quantity']}',
                              ),
                              trailing: PopupMenuButton<String>(
                                enabled: !isOffline,
                                onSelected: (value) {
                                  if (value == 'edit') {
                                    showProductDialog(
                                      productId: id,
                                      oldProduct: product,
                                    );
                                  } else if (value == 'delete') {
                                    deleteProduct(id);
                                  }
                                },
                                itemBuilder: (_) => const [
                                  PopupMenuItem(
                                    value: 'edit',
                                    child: Text('Изменить'),
                                  ),
                                  PopupMenuItem(
                                    value: 'delete',
                                    child: Text('Удалить'),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
            ),
          ),
        ],
      ),
      floatingActionButton: isOffline
          ? null
          : FloatingActionButton(
              onPressed: () => showProductDialog(),
              child: const Icon(Icons.add),
            ),
    );
  }
}

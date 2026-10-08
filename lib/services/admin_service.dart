import '../core/api_client.dart';

/// Panggilan API untuk menu administrasi yang ada di web: pengeluaran,
/// promo, kategori, supplier, karyawan, langganan/deposit, dan log aktivitas.
/// Sama seperti [FnbService], data dikembalikan apa adanya dari server.
class AdminService {
  AdminService._();

  static List<Map<String, dynamic>> _list(dynamic data) =>
      (data as List? ?? const [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();

  // ---------------- Pengeluaran ----------------
  static Future<(List<Map<String, dynamic>>, double)> expenses({
    String? from,
    String? to,
  }) async {
    final r = await ApiClient.dio.get('/expenses', queryParameters: {
      if (from != null) 'from': from,
      if (to != null) 'to': to,
      'limit': 200,
    });
    final total = (r.data['meta']?['total'] as num?)?.toDouble() ?? 0;
    return (_list(r.data['data']), total);
  }

  static Future<void> addExpense({
    required double amount,
    String? category,
    String? notes,
    bool fromDrawer = true,
  }) =>
      ApiClient.dio.post('/expenses', data: {
        'amount': amount,
        if (category != null && category.isNotEmpty) 'category': category,
        if (notes != null && notes.isNotEmpty) 'notes': notes,
        'from_drawer': fromDrawer,
      });

  static Future<void> deleteExpense(int id) => ApiClient.dio.delete('/expenses/$id');

  // ---------------- Promo ----------------
  static Future<List<Map<String, dynamic>>> promos() async {
    final r = await ApiClient.dio.get('/fnb/promos');
    return _list(r.data['data']);
  }

  static Future<void> addPromo(String name, String type, int value) =>
      ApiClient.dio.post('/fnb/promos', data: {
        'name': name,
        'discount_type': type,
        'discount_value': value,
      });

  static Future<void> togglePromo(int id) => ApiClient.dio.post('/fnb/promos/$id/toggle');

  static Future<void> deletePromo(int id) => ApiClient.dio.delete('/fnb/promos/$id');

  // ---------------- Kategori ----------------
  static Future<List<Map<String, dynamic>>> categories() async {
    final r = await ApiClient.dio.get('/fnb/categories');
    return _list(r.data['data']);
  }

  static Future<void> addCategory(String name) =>
      ApiClient.dio.post('/fnb/categories', data: {'name': name});

  static Future<void> deleteCategory(int id) => ApiClient.dio.delete('/fnb/categories/$id');

  // ---------------- Supplier ----------------
  static Future<List<Map<String, dynamic>>> suppliers() async {
    final r = await ApiClient.dio.get('/fnb/suppliers');
    return _list(r.data['data']);
  }

  static Future<void> addSupplier(String name, {String? phone, String? address}) =>
      ApiClient.dio.post('/fnb/suppliers', data: {
        'name': name,
        if (phone != null && phone.isNotEmpty) 'phone': phone,
        if (address != null && address.isNotEmpty) 'address': address,
      });

  static Future<void> deleteSupplier(int id) => ApiClient.dio.delete('/fnb/suppliers/$id');

  // ---------------- Karyawan ----------------
  static Future<List<Map<String, dynamic>>> users() async {
    final r = await ApiClient.dio.get('/users');
    return _list(r.data['data']);
  }

  static Future<void> addUser({
    required String name,
    required String email,
    required String password,
    required String role,
    String? phone,
  }) =>
      ApiClient.dio.post('/users', data: {
        'name': name,
        'email': email,
        'password': password,
        'role': role,
        if (phone != null && phone.isNotEmpty) 'phone': phone,
      });

  /// Blokir (kirim alasan & durasi) atau buka blokir (tanpa data) — toggle di server.
  static Future<void> toggleBan(String id, {String? reason, String? duration}) =>
      ApiClient.dio.post('/users/$id/ban', data: {
        if (reason != null && reason.isNotEmpty) 'reason': reason,
        if (duration != null) 'duration': duration,
      });

  static Future<void> deleteUser(String id) => ApiClient.dio.delete('/users/$id');

  // ---------------- Akun ----------------
  static Future<Map<String, dynamic>> plan() async {
    final r = await ApiClient.dio.get('/account/plan');
    return Map<String, dynamic>.from(r.data['data'] as Map);
  }

  static Future<Map<String, dynamic>> deposit() async {
    final r = await ApiClient.dio.get('/account/deposit');
    return Map<String, dynamic>.from(r.data['data'] as Map);
  }

  static Future<List<Map<String, dynamic>>> activity() async {
    final r = await ApiClient.dio.get('/account/activity', queryParameters: {'limit': 100});
    return _list(r.data['data']);
  }

  // ---------------- Menu ----------------
  static Future<Map<String, dynamic>> menu(int id) async {
    final r = await ApiClient.dio.get('/fnb/menus/$id');
    return Map<String, dynamic>.from(r.data['data'] as Map);
  }

  /// Tambah (id null) atau ubah menu.
  static Future<void> saveMenu(int? id, Map<String, dynamic> payload) => id == null
      ? ApiClient.dio.post('/fnb/menus', data: payload)
      : ApiClient.dio.put('/fnb/menus/$id', data: payload);

  static Future<void> deleteMenu(int id) => ApiClient.dio.delete('/fnb/menus/$id');

  static Future<void> setAvailability(int id, bool available) =>
      ApiClient.dio.post('/fnb/menus/$id/availability', data: {'is_available': available});

  /// Ganti seluruh resep menu: [{ingredient_id, quantity}].
  static Future<void> saveRecipe(int menuId, List<Map<String, dynamic>> lines) =>
      ApiClient.dio.post('/fnb/recipes/$menuId', data: {'ingredients': lines});

  // ---------------- Meja ----------------
  static Future<void> updateTable(int id, Map<String, dynamic> payload) =>
      ApiClient.dio.put('/fnb/tables/$id', data: payload);

  static Future<void> deleteTable(int id) => ApiClient.dio.delete('/fnb/tables/$id');

  // ---------------- Bahan ----------------
  static Future<void> updateIngredient(int id, Map<String, dynamic> payload) =>
      ApiClient.dio.put('/fnb/inventory/ingredients/$id', data: payload);

  static Future<void> deleteIngredient(int id) =>
      ApiClient.dio.delete('/fnb/inventory/ingredients/$id');

  static Future<void> purchase({
    required int ingredientId,
    required double quantity,
    required double buyPriceTotal,
    int? supplierId,
    String? expiryDate,
    String? reference,
  }) =>
      ApiClient.dio.post('/fnb/inventory/purchase', data: {
        'ingredient_id': ingredientId,
        'quantity': quantity,
        'buy_price_total': buyPriceTotal,
        if (supplierId != null) 'supplier_id': supplierId,
        if (expiryDate != null) 'expiry_date': expiryDate,
        if (reference != null && reference.isNotEmpty) 'reference': reference,
      });

  /// Stok opname: [{ingredient_id, physical_qty}] -> jumlah bahan yang dikoreksi.
  static Future<int> opname(List<Map<String, dynamic>> items, {String? notes}) async {
    final r = await ApiClient.dio.post('/fnb/inventory/opname', data: {
      'items': items,
      if (notes != null && notes.isNotEmpty) 'notes': notes,
    });
    return ((r.data['data']?['adjusted']) as num?)?.toInt() ?? 0;
  }

  // ---------------- Shift & target ----------------
  static Future<void> reopenShift(int id, String alasan) =>
      ApiClient.dio.post('/shifts/$id/reopen', data: {'alasan': alasan});

  static Future<void> updateModal(int id, double startingCash, String alasan) =>
      ApiClient.dio.patch('/shifts/$id/modal',
          data: {'starting_cash': startingCash, 'alasan': alasan});

  static Future<Map<String, dynamic>> target() async {
    final r = await ApiClient.dio.get('/sales/target');
    return Map<String, dynamic>.from(r.data['data'] as Map);
  }

  static Future<void> setTarget(double amount) =>
      ApiClient.dio.post('/sales/target', data: {'amount': amount});

  // ---------------- Laporan ----------------
  static Future<(List<Map<String, dynamic>>, Map<String, dynamic>)> reportItems({
    String? from,
    String? to,
  }) async {
    final r = await ApiClient.dio.get('/fnb/reports/items', queryParameters: {
      if (from != null) 'from': from,
      if (to != null) 'to': to,
    });
    return (_list(r.data['data']), Map<String, dynamic>.from(r.data['meta'] as Map? ?? {}));
  }

  static Future<List<Map<String, dynamic>>> salesOrders({String? from, String? to}) async {
    final r = await ApiClient.dio.get('/fnb/reports/sales/orders', queryParameters: {
      if (from != null) 'from': from,
      if (to != null) 'to': to,
      'limit': 300,
    });
    return _list(r.data['data']);
  }

  static Future<Map<String, dynamic>> hppBreakdown(int menuId, {String? from, String? to}) async {
    final r = await ApiClient.dio.get('/fnb/reports/hpp/$menuId/breakdown', queryParameters: {
      if (from != null) 'from': from,
      if (to != null) 'to': to,
    });
    return Map<String, dynamic>.from(r.data['data'] as Map);
  }

  // ---------------- Akun saya ----------------
  static Future<Map<String, dynamic>> profile() async {
    final r = await ApiClient.dio.get('/me/profile');
    return Map<String, dynamic>.from(r.data['data'] as Map);
  }

  static Future<void> updateProfile(String name, String email, String noWa) =>
      ApiClient.dio.put('/me/profile', data: {
        'name': name,
        'email': email,
        if (noWa.isNotEmpty) 'no_wa': noWa,
      });

  static Future<void> changePassword(String current, String next, String confirm) =>
      ApiClient.dio.post('/me/password', data: {
        'current_password': current,
        'new_password': next,
        'new_password_confirmation': confirm,
      });

  static Future<Map<String, dynamic>> sessions() async {
    final r = await ApiClient.dio.get('/me/sessions');
    return Map<String, dynamic>.from(r.data['data'] as Map);
  }

  static Future<void> revokeToken(int id) => ApiClient.dio.delete('/me/tokens/$id');

  static Future<void> revokeOtherTokens() => ApiClient.dio.delete('/me/tokens');
}

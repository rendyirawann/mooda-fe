import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/api_client.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../services/admin_service.dart';
import '../services/fnb_service.dart';
import '../widgets/clay.dart';
import '../widgets/clay_dialog.dart';
import '../widgets/feedback.dart';
import '../widgets/list_module.dart';
import '../widgets/module_scaffold.dart';

double _num(String text) => double.tryParse(text.trim().replaceAll(',', '.')) ?? 0;

String _qty(num v) => v == v.roundToDouble() ? '${v.toInt()}' : '$v';

/// Daftar aksi bergaya clay (pengganti menu konteks). Mengembalikan indeks pilihan.
Future<int?> showActionDialog(
  BuildContext context, {
  required String title,
  String? subtitle,
  required List<(IconData, String, Color)> actions,
}) {
  return showClayDialog<int>(
    context: context,
    title: title,
    subtitle: subtitle,
    content: Column(
      children: [
        for (var i = 0; i < actions.length; i++)
          Builder(
            builder: (ctx) => InkWell(
              onTap: () => Navigator.of(ctx).pop(i),
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                child: Row(
                  children: [
                    ClayIconBadge(icon: actions[i].$1, color: actions[i].$3, size: 34),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(actions[i].$2,
                          style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: MoodaTheme.ink)),
                    ),
                    const Icon(LucideIcons.chevronRight, size: 16, color: MoodaTheme.muted),
                  ],
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

// =========================== Menu ===========================

/// Form tambah/ubah menu. [menu] null = tambah baru. true bila tersimpan.
Future<bool> showMenuForm(BuildContext context, {Json? menu}) async {
  List<Json> categories = const [];
  try {
    categories = await AdminService.categories();
  } catch (_) {}
  if (!context.mounted) return false;

  final name = TextEditingController(text: menu?['name']?.toString() ?? '');
  final price = TextEditingController(
      text: menu == null ? '' : RupiahInputFormatter.group('${(menu['price'] as num? ?? 0).toInt()}'));
  final discount =
      TextEditingController(text: '${menu?['discount_percent'] ?? ''}'.replaceAll('null', ''));
  final desc = TextEditingController(text: menu?['description']?.toString() ?? '');
  int? categoryId = (menu?['category_id'] as num?)?.toInt();
  if (!categories.any((c) => c['id'] == categoryId)) categoryId = null;

  final ok = await showClayFormDialog(
    context: context,
    title: menu == null ? 'Tambah menu' : 'Ubah menu',
    fields: [
      TextField(controller: name, decoration: const InputDecoration(labelText: 'Nama menu')),
      TextField(
        controller: price,
        keyboardType: TextInputType.number,
        inputFormatters: const [RupiahInputFormatter()],
        decoration: const InputDecoration(labelText: 'Harga jual (Rp)'),
      ),
      StatefulBuilder(
        builder: (_, set) => DropdownButtonFormField<int?>(
          initialValue: categoryId,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Kategori'),
          items: [
            const DropdownMenuItem<int?>(value: null, child: Text('Tanpa kategori')),
            for (final c in categories)
              DropdownMenuItem<int?>(
                  value: (c['id'] as num).toInt(), child: Text('${c['name']}')),
          ],
          onChanged: (v) => set(() => categoryId = v),
        ),
      ),
      TextField(
        controller: discount,
        keyboardType: TextInputType.number,
        decoration: const InputDecoration(labelText: 'Diskon % (opsional)'),
      ),
      TextField(
        controller: desc,
        maxLines: 2,
        decoration: const InputDecoration(labelText: 'Deskripsi (opsional)'),
      ),
    ],
  );

  if (ok != true || name.text.trim().isEmpty || !context.mounted) return false;

  final payload = <String, dynamic>{
    'name': name.text.trim(),
    'price': RupiahInputFormatter.digits(price.text),
    'category_id': categoryId,
    'discount_percent': int.tryParse(discount.text.trim()) ?? 0,
    if (desc.text.trim().isNotEmpty) 'description': desc.text.trim(),
  };

  return runAction(
    context,
    () => AdminService.saveMenu((menu?['id'] as num?)?.toInt(), payload),
    success: menu == null ? 'Menu ditambahkan.' : 'Menu tersimpan.',
  );
}

/// Aksi untuk satu menu. [openRecipe] menampilkan resep + estimasi HPP.
Future<void> showMenuActions(
  BuildContext context,
  Json m, {
  required Future<void> Function() reload,
  required VoidCallback openRecipe,
}) async {
  final id = (m['id'] as num).toInt();
  final available = m['available'] == true;

  final pick = await showActionDialog(
    context,
    title: '${m['name']}',
    subtitle: Rupiah.format(((m['final_price'] ?? m['price'] ?? 0) as num).toDouble()),
    actions: [
      (LucideIcons.calculator, 'Lihat resep & HPP', const Color(0xFFA855F7)),
      (LucideIcons.pencil, 'Ubah menu', MoodaTheme.primary),
      (LucideIcons.flaskConical, 'Atur resep (bahan)', const Color(0xFF06B6D4)),
      available
          ? (LucideIcons.circleSlash, 'Tandai habis', MoodaTheme.warning)
          : (LucideIcons.circleCheck, 'Tandai tersedia', MoodaTheme.success),
      (LucideIcons.trash2, 'Hapus menu', MoodaTheme.danger),
    ],
  );
  if (pick == null || !context.mounted) return;

  switch (pick) {
    case 0:
      openRecipe();
    case 1:
      Json detail = m;
      try {
        detail = {...m, ...await AdminService.menu(id)};
      } catch (_) {}
      if (!context.mounted) return;
      if (await showMenuForm(context, menu: detail)) await reload();
    case 2:
      final saved = await Navigator.of(context).push<bool>(
        MaterialPageRoute(builder: (_) => RecipeEditScreen(menuId: id, menuName: '${m['name']}')),
      );
      if (saved == true) await reload();
    case 3:
      await runAction(context, () => AdminService.setAvailability(id, !available),
          reload: reload, success: available ? 'Menu ditandai habis.' : 'Menu tersedia lagi.');
    case 4:
      await confirmDelete(context,
          what: 'menu', action: () => AdminService.deleteMenu(id), reload: reload);
  }
}

/// Editor resep: daftar bahan + takaran per porsi, disimpan sekaligus.
class RecipeEditScreen extends StatefulWidget {
  const RecipeEditScreen({super.key, required this.menuId, required this.menuName});

  final int menuId;
  final String menuName;

  @override
  State<RecipeEditScreen> createState() => _RecipeEditScreenState();
}

class _RecipeEditScreenState extends State<RecipeEditScreen> {
  List<Json> _ingredients = [];
  final List<(int, TextEditingController)> _lines = [];
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await Future.wait([FnbService.ingredients(), FnbService.recipe(widget.menuId)]);
      final recipe = res[1] as Json;
      _ingredients = res[0] as List<Json>;
      _lines
        ..clear()
        ..addAll([
          for (final l in (recipe['ingredients'] as List? ?? const []).whereType<Map>())
            ((l['ingredient_id'] as num).toInt(),
                TextEditingController(text: _qty((l['quantity'] as num?) ?? 0))),
        ]);
    } catch (e) {
      _error = ApiClient.errorMessage(e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Json? _ing(int id) => _ingredients.where((e) => e['id'] == id).firstOrNull;

  Future<void> _addLine() async {
    final used = _lines.map((l) => l.$1).toSet();
    final options = _ingredients.where((e) => !used.contains(e['id'])).toList();
    if (options.isEmpty) {
      Notify.toast(context, 'Semua bahan sudah dipakai / belum ada bahan.', success: false);
      return;
    }
    final pick = await showClayDialog<int>(
      context: context,
      title: 'Pilih bahan',
      content: Column(
        children: [
          for (final o in options)
            Builder(
              builder: (ctx) => ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text('${o['name']}',
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
                subtitle: Text('Satuan ${o['unit']}', style: const TextStyle(fontSize: 11.5)),
                onTap: () => Navigator.of(ctx).pop((o['id'] as num).toInt()),
              ),
            ),
        ],
      ),
    );
    if (pick != null) setState(() => _lines.add((pick, TextEditingController())));
  }

  Future<void> _save() async {
    final lines = [
      for (final l in _lines)
        if (_num(l.$2.text) > 0) {'ingredient_id': l.$1, 'quantity': _num(l.$2.text)},
    ];
    setState(() => _saving = true);
    final ok = await runAction(context, () => AdminService.saveRecipe(widget.menuId, lines),
        success: 'Resep tersimpan.');
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return ModuleScaffold(
      title: 'Resep · ${widget.menuName}',
      actions: [
        ClayTappable(
          onTap: _loading ? null : _addLine,
          radius: 100,
          padding: const EdgeInsets.all(10),
          child: const Icon(LucideIcons.plus, size: 18, color: MoodaTheme.ink),
        ),
      ],
      child: _loading || _error != null
          ? ModuleState(loading: _loading, error: _error, onRetry: _load)
          : Column(
              children: [
                Expanded(
                  child: _lines.isEmpty
                      ? const ModuleState(
                          emptyText: 'Belum ada bahan. Tambah dengan tombol +')
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                          itemCount: _lines.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 10),
                          itemBuilder: (_, i) {
                            final (id, ctrl) = _lines[i];
                            final ing = _ing(id);
                            return ClayBox(
                              padding: const EdgeInsets.fromLTRB(14, 8, 6, 8),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text('${ing?['name'] ?? 'Bahan #$id'}',
                                        style: const TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w700,
                                            color: MoodaTheme.ink)),
                                  ),
                                  SizedBox(
                                    width: 110,
                                    child: TextField(
                                      controller: ctrl,
                                      keyboardType: const TextInputType.numberWithOptions(
                                          decimal: true),
                                      decoration: InputDecoration(
                                        isDense: true,
                                        suffixText: '${ing?['unit'] ?? ''}',
                                        hintText: 'Takaran',
                                      ),
                                    ),
                                  ),
                                  RowAction(
                                    icon: LucideIcons.x,
                                    color: MoodaTheme.danger,
                                    onTap: () => setState(() => _lines.removeAt(i)),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: ClayButton(
                    label: 'Simpan resep',
                    icon: LucideIcons.check,
                    loading: _saving,
                    onPressed: _save,
                  ),
                ),
              ],
            ),
    );
  }
}

// =========================== Meja ===========================

Future<void> showTableActions(BuildContext context, Json t, Future<void> Function() reload) async {
  final id = (t['id'] as num).toInt();
  final pick = await showActionDialog(
    context,
    title: 'Meja ${t['name']}',
    subtitle: [t['area'], if (t['capacity'] != null) '${t['capacity']} kursi']
        .where((v) => v != null && '$v'.isNotEmpty)
        .join(' · '),
    actions: const [
      (LucideIcons.pencil, 'Ubah meja', MoodaTheme.primary),
      (LucideIcons.trash2, 'Hapus meja', MoodaTheme.danger),
    ],
  );
  if (pick == null || !context.mounted) return;

  if (pick == 1) {
    await confirmDelete(context,
        what: 'meja', action: () => AdminService.deleteTable(id), reload: reload);
    return;
  }

  final name = TextEditingController(text: '${t['name'] ?? ''}');
  final area = TextEditingController(text: '${t['area'] ?? ''}');
  final cap = TextEditingController(text: '${t['capacity'] ?? ''}');
  final ok = await showClayFormDialog(
    context: context,
    title: 'Ubah meja',
    fields: [
      TextField(controller: name, decoration: const InputDecoration(labelText: 'Nama meja')),
      TextField(controller: area, decoration: const InputDecoration(labelText: 'Area')),
      TextField(
        controller: cap,
        keyboardType: TextInputType.number,
        decoration: const InputDecoration(labelText: 'Kapasitas'),
      ),
    ],
  );
  if (ok != true || !context.mounted) return;
  await runAction(
    context,
    () => AdminService.updateTable(id, {
      if (name.text.trim().isNotEmpty) 'name': name.text.trim(),
      'area': area.text.trim(),
      if (int.tryParse(cap.text) != null) 'capacity': int.parse(cap.text),
    }),
    reload: reload,
    success: 'Meja tersimpan.',
  );
}

// =========================== Bahan ===========================

/// Form tambah/ubah bahan. true bila tersimpan.
Future<bool> showIngredientForm(BuildContext context, {Json? ing}) async {
  final name = TextEditingController(text: '${ing?['name'] ?? ''}');
  final unit = TextEditingController(text: '${ing?['unit'] ?? ''}');
  final min = TextEditingController(
      text: ing == null ? '' : _qty((ing['minimum_stock'] as num?) ?? 0));

  final ok = await showClayFormDialog(
    context: context,
    title: ing == null ? 'Tambah bahan' : 'Ubah bahan',
    fields: [
      TextField(controller: name, decoration: const InputDecoration(labelText: 'Nama bahan')),
      TextField(
        controller: unit,
        decoration: const InputDecoration(labelText: 'Satuan (gram, ml, pcs)'),
      ),
      TextField(
        controller: min,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: const InputDecoration(labelText: 'Stok minimum'),
      ),
    ],
  );
  if (ok != true || name.text.trim().isEmpty || !context.mounted) return false;

  return runAction(
    context,
    () => ing == null
        ? FnbService.addIngredient(name.text.trim(), unit.text.trim(), _num(min.text))
        : AdminService.updateIngredient((ing['id'] as num).toInt(), {
            'name': name.text.trim(),
            if (unit.text.trim().isNotEmpty) 'unit': unit.text.trim(),
            'minimum_stock': _num(min.text),
          }),
    success: ing == null ? 'Bahan ditambahkan.' : 'Bahan tersimpan.',
  );
}

/// Pembelian bahan (lot baru) lengkap dengan supplier & tanggal kedaluwarsa.
Future<bool> showPurchaseForm(BuildContext context, Json ing) async {
  List<Json> suppliers = const [];
  try {
    suppliers = await AdminService.suppliers();
  } catch (_) {}
  if (!context.mounted) return false;

  final qty = TextEditingController();
  final total = TextEditingController();
  final ref = TextEditingController();
  int? supplierId;
  DateTime? expiry;

  final ok = await showClayFormDialog(
    context: context,
    title: 'Pembelian · ${ing['name']}',
    fields: [
      TextField(
        controller: qty,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(labelText: 'Jumlah (${ing['unit']})'),
      ),
      TextField(
        controller: total,
        keyboardType: TextInputType.number,
        inputFormatters: const [RupiahInputFormatter()],
        decoration: const InputDecoration(labelText: 'Total harga beli (Rp)'),
      ),
      if (suppliers.isNotEmpty)
        StatefulBuilder(
          builder: (_, set) => DropdownButtonFormField<int?>(
            initialValue: supplierId,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Supplier (opsional)'),
            items: [
              const DropdownMenuItem<int?>(value: null, child: Text('-')),
              for (final s in suppliers)
                DropdownMenuItem<int?>(
                    value: (s['id'] as num).toInt(), child: Text('${s['name']}')),
            ],
            onChanged: (v) => set(() => supplierId = v),
          ),
        ),
      StatefulBuilder(
        builder: (ctx, set) => OutlinedButton.icon(
          icon: const Icon(LucideIcons.calendar, size: 16),
          label: Text(expiry == null
              ? 'Tanggal kedaluwarsa (opsional)'
              : 'Kedaluwarsa: ${expiry!.day}/${expiry!.month}/${expiry!.year}'),
          onPressed: () async {
            final d = await showDatePicker(
              context: ctx,
              firstDate: DateTime.now(),
              lastDate: DateTime.now().add(const Duration(days: 365 * 3)),
            );
            if (d != null) set(() => expiry = d);
          },
        ),
      ),
      TextField(
        controller: ref,
        decoration: const InputDecoration(labelText: 'No. nota (opsional)'),
      ),
    ],
  );

  final q = _num(qty.text);
  if (ok != true || q <= 0 || !context.mounted) return false;

  return runAction(
    context,
    () => AdminService.purchase(
      ingredientId: (ing['id'] as num).toInt(),
      quantity: q,
      buyPriceTotal: RupiahInputFormatter.digits(total.text),
      supplierId: supplierId,
      expiryDate: expiry?.toIso8601String().substring(0, 10),
      reference: ref.text.trim(),
    ),
    success: 'Pembelian dicatat.',
  );
}

Future<void> showIngredientActions(
  BuildContext context,
  Json ing, {
  required Future<void> Function() reload,
  required VoidCallback openCard,
}) async {
  final id = (ing['id'] as num).toInt();
  final pick = await showActionDialog(
    context,
    title: '${ing['name']}',
    subtitle: 'Sisa ${ing['stock']} ${ing['unit']}',
    actions: const [
      (LucideIcons.fileText, 'Kartu stok', Color(0xFF06B6D4)),
      (LucideIcons.shoppingBag, 'Pembelian (dengan supplier)', MoodaTheme.success),
      (LucideIcons.pencil, 'Ubah bahan', MoodaTheme.primary),
      (LucideIcons.trash2, 'Hapus bahan', MoodaTheme.danger),
    ],
  );
  if (pick == null || !context.mounted) return;

  switch (pick) {
    case 0:
      openCard();
    case 1:
      if (await showPurchaseForm(context, ing)) await reload();
    case 2:
      if (await showIngredientForm(context, ing: ing)) await reload();
    case 3:
      await confirmDelete(context,
          what: 'bahan', action: () => AdminService.deleteIngredient(id), reload: reload);
  }
}

/// Stok opname: isi jumlah fisik tiap bahan; server menghitung selisih & koreksi.
class OpnameScreen extends StatefulWidget {
  const OpnameScreen({super.key});

  @override
  State<OpnameScreen> createState() => _OpnameScreenState();
}

class _OpnameScreenState extends State<OpnameScreen> {
  List<Json> _items = [];
  final Map<int, TextEditingController> _qty = {};
  final _notes = TextEditingController();
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      _items = await FnbService.ingredients();
      _qty.clear();
    } catch (e) {
      _error = ApiClient.errorMessage(e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    final rows = [
      for (final e in _qty.entries)
        if (e.value.text.trim().isNotEmpty)
          {'ingredient_id': e.key, 'physical_qty': _num(e.value.text)},
    ];
    if (rows.isEmpty) {
      Notify.toast(context, 'Isi jumlah fisik minimal satu bahan.', success: false);
      return;
    }
    setState(() => _saving = true);
    var adjusted = 0;
    final ok = await runAction(context, () async {
      adjusted = await AdminService.opname(rows, notes: _notes.text.trim());
    });
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) {
      Notify.toast(context, 'Opname tersimpan, $adjusted bahan dikoreksi.');
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ModuleScaffold(
      title: 'Stok Opname',
      child: _loading || _error != null || _items.isEmpty
          ? ModuleState(
              loading: _loading,
              error: _error,
              emptyText: 'Belum ada bahan.',
              onRetry: _load,
            )
          : Column(
              children: [
                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                    itemCount: _items.length + 1,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (_, i) {
                      if (i == 0) {
                        return const Text(
                          'Isi jumlah fisik hasil hitung. Bahan yang dikosongkan tidak diubah.',
                          style: TextStyle(fontSize: 12, color: MoodaTheme.muted),
                        );
                      }
                      final it = _items[i - 1];
                      final id = (it['id'] as num).toInt();
                      final ctrl = _qty.putIfAbsent(id, TextEditingController.new);
                      return ClayBox(
                        padding: const EdgeInsets.fromLTRB(14, 8, 10, 8),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('${it['name']}',
                                      style: const TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                          color: MoodaTheme.ink)),
                                  Text('Sistem: ${it['stock']} ${it['unit']}',
                                      style: const TextStyle(
                                          fontSize: 11.5, color: MoodaTheme.muted)),
                                ],
                              ),
                            ),
                            SizedBox(
                              width: 110,
                              child: TextField(
                                controller: ctrl,
                                keyboardType:
                                    const TextInputType.numberWithOptions(decimal: true),
                                decoration: InputDecoration(
                                  isDense: true,
                                  hintText: 'Fisik',
                                  suffixText: '${it['unit']}',
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: Column(
                    children: [
                      TextField(
                        controller: _notes,
                        decoration: const InputDecoration(
                            isDense: true, labelText: 'Catatan opname (opsional)'),
                      ),
                      const SizedBox(height: 10),
                      ClayButton(
                        label: 'Simpan opname',
                        icon: LucideIcons.clipboardCheck,
                        loading: _saving,
                        onPressed: _save,
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}

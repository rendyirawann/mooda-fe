import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/api_client.dart';
import '../core/theme.dart';
import 'clay.dart';
import 'feedback.dart';
import 'module_scaffold.dart';

/// Baris JSON dari API.
typedef Json = Map<String, dynamic>;

/// Kerangka layar daftar sederhana (muat -> tampilkan -> tambah/hapus) yang
/// dipakai menu administrasi: Pengeluaran, Promo, Kategori, Supplier, dsb.
class ListModule<T> extends StatefulWidget {
  const ListModule({
    super.key,
    required this.title,
    required this.load,
    required this.itemBuilder,
    this.header,
    this.onAdd,
    this.emptyText = 'Belum ada data.',
  });

  final String title;
  final Future<List<T>> Function() load;

  /// [reload] dipanggil tile setelah aksi (hapus/toggle) agar daftar segar.
  final Widget Function(BuildContext context, T item, Future<void> Function() reload)
      itemBuilder;

  /// Ringkasan di atas daftar (mis. total pengeluaran).
  final Widget Function(List<T> items)? header;

  /// Kembalikan true bila data bertambah -> daftar dimuat ulang.
  final Future<bool> Function(BuildContext context)? onAdd;
  final String emptyText;

  @override
  State<ListModule<T>> createState() => _ListModuleState<T>();
}

class _ListModuleState<T> extends State<ListModule<T>> {
  List<T> _items = [];
  bool _loading = true;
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
      final data = await widget.load();
      if (mounted) setState(() => _items = data);
    } catch (e) {
      if (mounted) setState(() => _error = ApiClient.errorMessage(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _add() async {
    final changed = await widget.onAdd!(context);
    if (changed) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final empty = _loading || _error != null || _items.isEmpty;

    return ModuleScaffold(
      title: widget.title,
      onRefresh: _load,
      actions: [
        if (widget.onAdd != null)
          ClayTappable(
            onTap: _add,
            radius: 100,
            padding: const EdgeInsets.all(10),
            child: const Icon(LucideIcons.plus, size: 18, color: MoodaTheme.ink),
          ),
      ],
      child: empty
          ? ModuleState(
              loading: _loading,
              error: _error,
              emptyText: widget.emptyText,
              onRetry: _load,
            )
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                itemCount: _items.length + (widget.header != null ? 1 : 0),
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (ctx, i) {
                  if (widget.header != null) {
                    if (i == 0) return widget.header!(_items);
                    i--;
                  }
                  return widget.itemBuilder(ctx, _items[i], _load);
                },
              ),
            ),
    );
  }
}

/// Baris data bergaya clay: ikon kecil, judul, keterangan, dan aksi di kanan.
class ListTileCard extends StatelessWidget {
  const ListTileCard({
    super.key,
    required this.icon,
    required this.color,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final body = Row(
      children: [
        ClayIconBadge(icon: icon, color: color, size: 36),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 13.5, fontWeight: FontWeight.w700, color: MoodaTheme.ink),
              ),
              if (subtitle != null && subtitle!.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11.5, color: MoodaTheme.muted),
                ),
              ],
            ],
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 8), trailing!],
      ],
    );

    return onTap == null
        ? ClayBox(padding: const EdgeInsets.all(12), child: body)
        : ClayTappable(onTap: onTap, padding: const EdgeInsets.all(12), child: body);
  }
}

/// Tombol ikon kecil untuk aksi di dalam baris (hapus, blokir, dsb).
class RowAction extends StatelessWidget {
  const RowAction({super.key, required this.icon, required this.onTap, this.color});

  final IconData icon;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return InkResponse(
      onTap: onTap,
      radius: 22,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Icon(icon, size: 18, color: color ?? MoodaTheme.muted),
      ),
    );
  }
}

/// Konfirmasi hapus + panggil API + muat ulang; pesan error tampil sebagai toast.
Future<void> confirmDelete(
  BuildContext context, {
  required String what,
  required Future<void> Function() action,
  required Future<void> Function() reload,
}) async {
  final yes = await Notify.confirm(
    context,
    title: 'Hapus $what?',
    message: 'Data yang dihapus tidak bisa dikembalikan.',
    confirmLabel: 'Ya, hapus',
    icon: LucideIcons.trash2,
    color: MoodaTheme.danger,
  );
  if (!yes || !context.mounted) return;
  await runAction(context, action, reload: reload, success: '${what[0].toUpperCase()}${what.substring(1)} dihapus.');
}

/// Jalankan aksi API dengan toast sukses/gagal lalu muat ulang daftar.
Future<bool> runAction(
  BuildContext context,
  Future<void> Function() action, {
  Future<void> Function()? reload,
  String? success,
}) async {
  try {
    await action();
    if (context.mounted && success != null) Notify.toast(context, success);
    if (reload != null) await reload();
    return true;
  } catch (e) {
    if (context.mounted) Notify.toast(context, ApiClient.errorMessage(e), success: false);
    return false;
  }
}

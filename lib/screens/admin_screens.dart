import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../services/admin_service.dart';
import '../services/auth_service.dart';
import '../widgets/clay.dart';
import '../widgets/clay_dialog.dart';
import '../widgets/feedback.dart';
import '../widgets/list_module.dart';


String _date(dynamic v) {
  final d = DateTime.tryParse('${v ?? ''}');
  return d == null ? '-' : DateFormat('d MMM yyyy', 'id').format(d.toLocal());
}

String _dateTime(dynamic v) {
  final d = DateTime.tryParse('${v ?? ''}');
  return d == null ? '-' : DateFormat('d MMM yyyy, HH:mm', 'id').format(d.toLocal());
}

/// Ringkasan satu baris di atas daftar.
class _Summary extends StatelessWidget {
  const _Summary({required this.label, required this.value, required this.icon});

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return ClayBox(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(fontSize: 12, color: MoodaTheme.muted)),
                const SizedBox(height: 2),
                Text(value, style: MoodaTheme.number(size: 18)),
              ],
            ),
          ),
          Icon(icon, size: 20, color: MoodaTheme.primary),
        ],
      ),
    );
  }
}

// ======================= Pengeluaran =======================
class PengeluaranScreen extends StatelessWidget {
  const PengeluaranScreen({super.key});

  Future<bool> _add(BuildContext context) async {
    final amount = TextEditingController();
    final category = TextEditingController();
    final notes = TextEditingController();
    var fromDrawer = true;

    final ok = await showClayFormDialog(
      context: context,
      title: 'Catat pengeluaran',
      fields: [
        TextField(
          controller: amount,
          keyboardType: TextInputType.number,
          inputFormatters: const [RupiahInputFormatter()],
          decoration: const InputDecoration(labelText: 'Jumlah (Rp)'),
        ),
        TextField(
          controller: category,
          decoration: const InputDecoration(labelText: 'Kategori (mis. Belanja dapur)'),
        ),
        TextField(
          controller: notes,
          decoration: const InputDecoration(labelText: 'Catatan (opsional)'),
        ),
        StatefulBuilder(
          builder: (_, set) => SwitchListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            value: fromDrawer,
            onChanged: (v) => set(() => fromDrawer = v),
            title: const Text('Ambil dari laci kas shift',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          ),
        ),
      ],
    );

    final value = RupiahInputFormatter.digits(amount.text);
    if (ok != true || value <= 0 || !context.mounted) return false;

    return runAction(
      context,
      () => AdminService.addExpense(
        amount: value,
        category: category.text.trim(),
        notes: notes.text.trim(),
        fromDrawer: fromDrawer,
      ),
      success: 'Pengeluaran dicatat.',
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListModule<Json>(
      title: 'Pengeluaran',
      load: () async => (await AdminService.expenses()).$1,
      onAdd: _add,
      emptyText: 'Belum ada pengeluaran. Catat dengan tombol +',
      header: (items) => _Summary(
        label: 'Total ${items.length} pengeluaran terakhir',
        value: Rupiah.format(items.fold<num>(0, (s, e) => s + ((e['amount'] as num?) ?? 0))),
        icon: LucideIcons.wallet,
      ),
      itemBuilder: (ctx, e, reload) => ListTileCard(
        icon: LucideIcons.receipt,
        color: MoodaTheme.danger,
        title: '${e['category'] ?? 'Lain-lain'} · ${Rupiah.format((e['amount'] as num?) ?? 0)}',
        subtitle: [
          _date(e['date']),
          if (e['from_drawer'] == true) 'dari laci kas',
          if ((e['notes'] ?? '').toString().isNotEmpty) '${e['notes']}',
        ].join(' · '),
        trailing: RowAction(
          icon: LucideIcons.trash2,
          color: MoodaTheme.danger,
          onTap: () => confirmDelete(ctx,
              what: 'pengeluaran',
              action: () => AdminService.deleteExpense(e['id'] as int),
              reload: reload),
        ),
      ),
    );
  }
}

// ======================= Promo & Diskon =======================
class PromoScreen extends StatelessWidget {
  const PromoScreen({super.key});

  Future<bool> _add(BuildContext context) async {
    final name = TextEditingController();
    final value = TextEditingController();
    var type = 'percentage';

    final ok = await showClayFormDialog(
      context: context,
      title: 'Tambah promo',
      fields: [
        TextField(
          controller: name,
          decoration: const InputDecoration(labelText: 'Nama promo'),
        ),
        StatefulBuilder(
          builder: (_, set) => SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'percentage', label: Text('Persen %')),
              ButtonSegment(value: 'fixed', label: Text('Nominal Rp')),
            ],
            selected: {type},
            showSelectedIcon: false,
            onSelectionChanged: (s) => set(() => type = s.first),
          ),
        ),
        TextField(
          controller: value,
          keyboardType: TextInputType.number,
          inputFormatters: const [RupiahInputFormatter()],
          decoration: const InputDecoration(labelText: 'Nilai diskon'),
        ),
      ],
    );

    final v = RupiahInputFormatter.digits(value.text).toInt();
    if (ok != true || name.text.trim().isEmpty || !context.mounted) return false;

    return runAction(
      context,
      () => AdminService.addPromo(name.text.trim(), type, v),
      success: 'Promo ditambahkan.',
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListModule<Json>(
      title: 'Promo & Diskon',
      load: AdminService.promos,
      onAdd: _add,
      emptyText: 'Belum ada promo.',
      itemBuilder: (ctx, p, reload) {
        final active = p['is_active'] == true;
        final value = (p['discount_value'] as num?) ?? 0;
        return ListTileCard(
          icon: LucideIcons.badgePercent,
          color: active ? MoodaTheme.success : MoodaTheme.muted,
          title: '${p['name']}',
          subtitle: p['discount_type'] == 'percentage'
              ? 'Diskon ${value.toInt()}%'
              : 'Potongan ${Rupiah.format(value)}',
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Transform.scale(
                scale: 0.8,
                child: Switch(
                  value: active,
                  onChanged: (_) => runAction(ctx, () => AdminService.togglePromo(p['id'] as int),
                      reload: reload),
                ),
              ),
              RowAction(
                icon: LucideIcons.trash2,
                color: MoodaTheme.danger,
                onTap: () => confirmDelete(ctx,
                    what: 'promo',
                    action: () => AdminService.deletePromo(p['id'] as int),
                    reload: reload),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ======================= Kategori =======================
class KategoriScreen extends StatelessWidget {
  const KategoriScreen({super.key});

  Future<bool> _add(BuildContext context) async {
    final name = TextEditingController();
    final ok = await showClayFormDialog(
      context: context,
      title: 'Tambah kategori',
      fields: [
        TextField(
          controller: name,
          decoration: const InputDecoration(labelText: 'Nama kategori (mis. Minuman)'),
        ),
      ],
    );
    if (ok != true || name.text.trim().isEmpty || !context.mounted) return false;
    return runAction(context, () => AdminService.addCategory(name.text.trim()),
        success: 'Kategori ditambahkan.');
  }

  @override
  Widget build(BuildContext context) {
    return ListModule<Json>(
      title: 'Kategori Menu',
      load: AdminService.categories,
      onAdd: _add,
      emptyText: 'Belum ada kategori.',
      itemBuilder: (ctx, c, reload) => ListTileCard(
        icon: LucideIcons.tag,
        color: const Color(0xFF8B5CF6),
        title: '${c['name']}',
        trailing: RowAction(
          icon: LucideIcons.trash2,
          color: MoodaTheme.danger,
          onTap: () => confirmDelete(ctx,
              what: 'kategori',
              action: () => AdminService.deleteCategory(c['id'] as int),
              reload: reload),
        ),
      ),
    );
  }
}

// ======================= Supplier =======================
class SupplierScreen extends StatelessWidget {
  const SupplierScreen({super.key});

  Future<bool> _add(BuildContext context) async {
    final name = TextEditingController();
    final phone = TextEditingController();
    final address = TextEditingController();
    final ok = await showClayFormDialog(
      context: context,
      title: 'Tambah supplier',
      fields: [
        TextField(controller: name, decoration: const InputDecoration(labelText: 'Nama')),
        TextField(
          controller: phone,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(labelText: 'No. HP (opsional)'),
        ),
        TextField(
          controller: address,
          decoration: const InputDecoration(labelText: 'Alamat (opsional)'),
        ),
      ],
    );
    if (ok != true || name.text.trim().isEmpty || !context.mounted) return false;
    return runAction(
      context,
      () => AdminService.addSupplier(name.text.trim(),
          phone: phone.text.trim(), address: address.text.trim()),
      success: 'Supplier ditambahkan.',
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListModule<Json>(
      title: 'Supplier',
      load: AdminService.suppliers,
      onAdd: _add,
      emptyText: 'Belum ada supplier.',
      itemBuilder: (ctx, s, reload) => ListTileCard(
        icon: LucideIcons.truck,
        color: const Color(0xFF0EA5E9),
        title: '${s['name']}',
        subtitle: [s['phone'], s['address']]
            .where((v) => v != null && '$v'.isNotEmpty)
            .join(' · '),
        trailing: RowAction(
          icon: LucideIcons.trash2,
          color: MoodaTheme.danger,
          onTap: () => confirmDelete(ctx,
              what: 'supplier',
              action: () => AdminService.deleteSupplier(s['id'] as int),
              reload: reload),
        ),
      ),
    );
  }
}

// ======================= Karyawan (User Management) =======================
class KaryawanScreen extends StatelessWidget {
  const KaryawanScreen({super.key});

  static const _roles = {'kasir': 'Kasir', 'kitchen': 'Dapur', 'admin': 'Admin'};

  Future<bool> _add(BuildContext context) async {
    final name = TextEditingController();
    final email = TextEditingController();
    final phone = TextEditingController();
    final password = TextEditingController();
    var role = 'kasir';

    final ok = await showClayFormDialog(
      context: context,
      title: 'Tambah karyawan',
      fields: [
        TextField(controller: name, decoration: const InputDecoration(labelText: 'Nama')),
        TextField(
          controller: email,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(labelText: 'Email'),
        ),
        TextField(
          controller: phone,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(labelText: 'No. HP (opsional)'),
        ),
        TextField(
          controller: password,
          obscureText: true,
          decoration: const InputDecoration(labelText: 'Kata sandi (min. 8 karakter)'),
        ),
        StatefulBuilder(
          builder: (_, set) => DropdownButtonFormField<String>(
            initialValue: role,
            decoration: const InputDecoration(labelText: 'Peran'),
            items: [
              for (final r in _roles.entries)
                DropdownMenuItem(value: r.key, child: Text(r.value)),
            ],
            onChanged: (v) => set(() => role = v ?? role),
          ),
        ),
      ],
    );

    if (ok != true || name.text.trim().isEmpty || !context.mounted) return false;
    return runAction(
      context,
      () => AdminService.addUser(
        name: name.text.trim(),
        email: email.text.trim(),
        password: password.text,
        role: role,
        phone: phone.text.trim(),
      ),
      success: 'Karyawan ditambahkan.',
    );
  }

  /// Blokir (dengan alasan & durasi, sama seperti web) atau buka blokir.
  Future<void> _toggleBan(BuildContext context, Json u, Future<void> Function() reload) async {
    final id = '${u['id']}';
    if (u['banned'] == true) {
      final yes = await Notify.confirm(
        context,
        title: 'Buka blokir ${u['name']}?',
        message: 'Karyawan bisa login kembali.',
        confirmLabel: 'Buka blokir',
        icon: LucideIcons.lockOpen,
      );
      if (!yes || !context.mounted) return;
      await runAction(context, () => AdminService.toggleBan(id),
          reload: reload, success: 'Blokir dibuka.');
      return;
    }

    final reason = TextEditingController();
    var duration = 'permanent';
    final ok = await showClayFormDialog(
      context: context,
      title: 'Blokir ${u['name']}?',
      subtitle: 'Karyawan langsung keluar dari web & aplikasi.',
      confirmLabel: 'Blokir',
      fields: [
        TextField(controller: reason, decoration: const InputDecoration(labelText: 'Alasan')),
        StatefulBuilder(
          builder: (_, set) => DropdownButtonFormField<String>(
            initialValue: duration,
            decoration: const InputDecoration(labelText: 'Durasi'),
            items: const [
              DropdownMenuItem(value: '1h', child: Text('1 jam')),
              DropdownMenuItem(value: '24h', child: Text('24 jam')),
              DropdownMenuItem(value: '1w', child: Text('1 minggu')),
              DropdownMenuItem(value: 'permanent', child: Text('Permanen')),
            ],
            onChanged: (v) => set(() => duration = v ?? duration),
          ),
        ),
      ],
    );
    if (ok != true || !context.mounted) return;
    await runAction(
      context,
      () => AdminService.toggleBan(id, reason: reason.text.trim(), duration: duration),
      reload: reload,
      success: 'Karyawan diblokir.',
    );
  }

  @override
  Widget build(BuildContext context) {
    // Izin pengguna yang login menentukan tombol mana yang tampil.
    var perms = <String>{};

    return ListModule<Json>(
      title: 'Karyawan',
      load: () async {
        final res = await Future.wait([AdminService.users(), AuthService.me()]);
        perms = ((res[1] as Json)['permissions'] as List? ?? const [])
            .map((e) => '$e')
            .toSet();
        if (((res[1] as Json)['roles'] as List? ?? const []).contains('Superadmin')) {
          perms.add('*');
        }
        return res[0] as List<Json>;
      },
      onAdd: _add,
      emptyText: 'Belum ada karyawan.',
      itemBuilder: (ctx, u, reload) {
        final banned = u['banned'] == true;
        final roleList = (u['roles'] as List? ?? const []).map((e) => '$e').toList();
        final roles = roleList.join(', ');
        final isOwner = roleList.contains('owner') || roleList.contains('Superadmin');
        final canBan = (perms.contains('*') || (perms.contains('user.ban') && !isOwner));
        return ListTileCard(
          icon: banned ? LucideIcons.userX : LucideIcons.userRound,
          color: banned ? MoodaTheme.danger : MoodaTheme.primary,
          title: '${u['name']}${banned ? ' (diblokir)' : ''}',
          subtitle: [u['email'], if (roles.isNotEmpty) roles].join(' · '),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (canBan)
                RowAction(
                  icon: banned ? LucideIcons.lockOpen : LucideIcons.ban,
                  color: MoodaTheme.warning,
                  onTap: () => _toggleBan(ctx, u, reload),
                ),
              RowAction(
                icon: LucideIcons.trash2,
                color: MoodaTheme.danger,
                onTap: () => confirmDelete(ctx,
                    what: 'karyawan',
                    action: () => AdminService.deleteUser('${u['id']}'),
                    reload: reload),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ======================= Log Aktivitas =======================
class AktivitasScreen extends StatelessWidget {
  const AktivitasScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListModule<Json>(
      title: 'Log Aktivitas',
      load: AdminService.activity,
      emptyText: 'Belum ada aktivitas.',
      itemBuilder: (ctx, a, _) => ListTileCard(
        icon: LucideIcons.history,
        color: const Color(0xFF64748B),
        title: '${a['description'] ?? '-'}',
        subtitle: [
          if (a['causer_name'] != null) '${a['causer_name']}',
          _dateTime(a['created_at']),
        ].join(' · '),
      ),
    );
  }
}

// ======================= Langganan & Deposit =======================
class LanggananScreen extends StatelessWidget {
  const LanggananScreen({super.key});

  static Future<List<Json>> _load() async {
    final res = await Future.wait([AdminService.plan(), AdminService.deposit()]);
    final plan = res[0];
    final dep = res[1];
    // Baris pertama = ringkasan; sisanya = riwayat deposit.
    return [
      {'_summary': true, ...plan, 'deposit': dep},
      ...(dep['history'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e)),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return ListModule<Json>(
      title: 'Langganan & Deposit',
      load: _load,
      itemBuilder: (ctx, r, _) {
        if (r['_summary'] == true) return _summary(r);
        final pts = (r['points'] as num?) ?? 0;
        return ListTileCard(
          icon: pts >= 0 ? LucideIcons.arrowDownLeft : LucideIcons.arrowUpRight,
          color: pts >= 0 ? MoodaTheme.success : MoodaTheme.danger,
          title: '${pts >= 0 ? '+' : ''}${Rupiah.format(pts)}',
          subtitle: [
            if ((r['description'] ?? '').toString().isNotEmpty) '${r['description']}',
            _dateTime(r['created_at']),
          ].join(' · '),
        );
      },
    );
  }

  Widget _summary(Json p) {
    final dep = Map<String, dynamic>.from(p['deposit'] as Map? ?? const {});
    final ends = p['subscription_ends_at'] ?? p['trial_ends_at'];

    Widget line(String k, String v) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(
            children: [
              Expanded(
                  child: Text(k, style: const TextStyle(fontSize: 12.5, color: MoodaTheme.muted))),
              Text(v,
                  style: const TextStyle(
                      fontSize: 12.5, fontWeight: FontWeight.w700, color: MoodaTheme.ink)),
            ],
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClayBox(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const ClayIconBadge(
                      icon: LucideIcons.crown, color: MoodaTheme.primary, size: 36),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Paket ${'${p['plan'] ?? '-'}'.toUpperCase()}',
                      style: const TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w800, color: MoodaTheme.ink),
                    ),
                  ),
                  ClayTag(text: '${p['subscription_status'] ?? '-'}', fontSize: 10.5),
                ],
              ),
              const SizedBox(height: 10),
              line('Mode tagihan', '${p['billing_mode'] ?? '-'}'),
              line('Berlaku sampai', _date(ends)),
              line('Saldo deposit', Rupiah.format((dep['balance'] as num?) ?? 0)),
              line('Biaya per transaksi', Rupiah.format((dep['fee_per_transaction'] as num?) ?? 0)),
            ],
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Perpanjang paket & top-up deposit dilakukan lewat web (dashboard Mooda).',
          style: TextStyle(fontSize: 11.5, color: MoodaTheme.muted),
        ),
        const SizedBox(height: 6),
        const Text('Riwayat deposit',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: MoodaTheme.ink)),
      ],
    );
  }
}

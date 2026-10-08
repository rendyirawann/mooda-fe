import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/api_client.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../services/admin_service.dart';
import '../widgets/clay.dart';
import '../widgets/clay_dialog.dart';
import '../widgets/list_module.dart';
import '../widgets/module_scaffold.dart';

String _ymd(DateTime d) => DateFormat('yyyy-MM-dd').format(d);
String _short(DateTime d) => DateFormat('d MMM', 'id').format(d);

/// Kerangka laporan dengan pemilih periode (Hari ini / 7 hari / 30 hari / pilih).
class _PeriodReport extends StatefulWidget {
  const _PeriodReport({required this.title, required this.load, required this.build});

  final String title;
  final Future<Object> Function(String from, String to) load;
  final Widget Function(BuildContext context, Object data, String from, String to) build;

  @override
  State<_PeriodReport> createState() => _PeriodReportState();
}

class _PeriodReportState extends State<_PeriodReport> {
  DateTime _from = DateTime.now();
  DateTime _to = DateTime.now();
  int? _preset = 0;
  Object? _data;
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
      final d = await widget.load(_ymd(_from), _ymd(_to));
      if (mounted) setState(() => _data = d);
    } catch (e) {
      if (mounted) setState(() => _error = ApiClient.errorMessage(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _setPreset(int days) {
    setState(() {
      _preset = days;
      _to = DateTime.now();
      _from = _to.subtract(Duration(days: days));
    });
    _load();
  }

  Future<void> _pick() async {
    final r = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2023),
      lastDate: DateTime.now(),
      initialDateRange: DateTimeRange(start: _from, end: _to),
    );
    if (r == null) return;
    setState(() {
      _preset = null;
      _from = r.start;
      _to = r.end;
    });
    _load();
  }

  Widget _chip(String label, bool active, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: ChoiceChip(
          label: Text(label, style: const TextStyle(fontSize: 12)),
          selected: active,
          visualDensity: VisualDensity.compact,
          onSelected: (_) => onTap(),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return ModuleScaffold(
      title: widget.title,
      onRefresh: _load,
      child: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Row(
              children: [
                _chip('Hari ini', _preset == 0, () => _setPreset(0)),
                _chip('7 hari', _preset == 6, () => _setPreset(6)),
                _chip('30 hari', _preset == 29, () => _setPreset(29)),
                _chip(
                  _preset == null ? '${_short(_from)} – ${_short(_to)}' : 'Pilih tanggal',
                  _preset == null,
                  _pick,
                ),
              ],
            ),
          ),
          Expanded(
            child: _loading || _error != null || _data == null
                ? ModuleState(loading: _loading, error: _error, onRetry: _load)
                : RefreshIndicator(
                    onRefresh: _load,
                    child: widget.build(context, _data!, _ymd(_from), _ymd(_to)),
                  ),
          ),
        ],
      ),
    );
  }
}

Widget _totals(List<(String, String)> items) => ClayBox(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          for (final (k, v) in items)
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(k, style: const TextStyle(fontSize: 11.5, color: MoodaTheme.muted)),
                  const SizedBox(height: 2),
                  Text(v, style: MoodaTheme.number(size: 16)),
                ],
              ),
            ),
        ],
      ),
    );

// ======================= Penjualan per item =======================
class LaporanItemScreen extends StatelessWidget {
  const LaporanItemScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return _PeriodReport(
      title: 'Penjualan per Item',
      load: (f, t) => AdminService.reportItems(from: f, to: t),
      build: (ctx, data, from, to) {
        final (rows, meta) = data as (List<Json>, Json);
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          itemCount: rows.length + 1,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (_, i) {
            if (i == 0) {
              return _totals([
                ('Item terjual', '${((meta['total_qty'] as num?) ?? 0).toInt()}'),
                ('Pendapatan', Rupiah.format((meta['total_revenue'] as num?) ?? 0)),
              ]);
            }
            final r = rows[i - 1];
            return ListTileCard(
              icon: LucideIcons.utensils,
              color: const Color(0xFF8B5CF6),
              title: '${r['menu']}',
              subtitle: '${r['category'] ?? 'Tanpa kategori'} · '
                  '${((r['qty'] as num?) ?? 0).toInt()} terjual',
              trailing: Text(Rupiah.format((r['revenue'] as num?) ?? 0),
                  style: MoodaTheme.number(size: 13)),
              onTap: () => showHppBreakdown(ctx, (r['menu_id'] as num).toInt(), '${r['menu']}',
                  from: from, to: to),
            );
          },
        );
      },
    );
  }
}

// ======================= Daftar transaksi =======================
class TransaksiScreen extends StatelessWidget {
  const TransaksiScreen({super.key});

  static const _methods = {'cash': 'Tunai', 'qris': 'QRIS'};

  @override
  Widget build(BuildContext context) {
    return _PeriodReport(
      title: 'Daftar Transaksi',
      load: (f, t) => AdminService.salesOrders(from: f, to: t),
      build: (ctx, data, _, __) {
        final rows = data as List<Json>;
        final valid = rows.where((r) => r['voided'] != true);
        final total = valid.fold<num>(0, (s, r) => s + ((r['grand_total'] as num?) ?? 0));
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          itemCount: rows.length + 1,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (_, i) {
            if (i == 0) {
              return _totals([
                ('Transaksi', '${valid.length}'),
                ('Total', Rupiah.format(total)),
              ]);
            }
            final r = rows[i - 1];
            final voided = r['voided'] == true;
            final at = DateTime.tryParse('${r['created_at']}')?.toLocal();
            return ListTileCard(
              icon: voided ? LucideIcons.ban : LucideIcons.receiptText,
              color: voided ? MoodaTheme.danger : MoodaTheme.success,
              title: '${r['invoice_no'] ?? '#${r['id']}'}${voided ? ' (void)' : ''}',
              subtitle: [
                if (at != null) DateFormat('d MMM, HH:mm', 'id').format(at),
                _methods[r['payment_method']] ?? '${r['payment_method'] ?? '-'}',
                if ((r['customer_name'] ?? '').toString().isNotEmpty) '${r['customer_name']}',
              ].join(' · '),
              trailing: Text(Rupiah.format((r['grand_total'] as num?) ?? 0),
                  style: MoodaTheme.number(
                      size: 13, color: voided ? MoodaTheme.muted : MoodaTheme.ink)),
            );
          },
        );
      },
    );
  }
}

// ======================= Target penjualan harian =======================
class TargetScreen extends StatefulWidget {
  const TargetScreen({super.key});

  @override
  State<TargetScreen> createState() => _TargetScreenState();
}

class _TargetScreenState extends State<TargetScreen> {
  Json? _data;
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
      final d = await AdminService.target();
      if (mounted) setState(() => _data = d);
    } catch (e) {
      if (mounted) setState(() => _error = ApiClient.errorMessage(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _edit() async {
    final ctrl = TextEditingController(
        text: RupiahInputFormatter.group('${((_data?['target'] as num?) ?? 0).toInt()}'));
    final ok = await showClayFormDialog(
      context: context,
      title: 'Target hari ini',
      fields: [
        TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          inputFormatters: const [RupiahInputFormatter()],
          decoration: const InputDecoration(labelText: 'Target penjualan (Rp)'),
        ),
      ],
    );
    if (ok != true || !mounted) return;
    await runAction(context, () => AdminService.setTarget(RupiahInputFormatter.digits(ctrl.text)),
        reload: _load, success: 'Target tersimpan.');
  }

  @override
  Widget build(BuildContext context) {
    final target = ((_data?['target'] as num?) ?? 0).toDouble();
    final achieved = ((_data?['achieved'] as num?) ?? 0).toDouble();
    final pct = target > 0 ? (achieved / target).clamp(0.0, 1.0) : 0.0;

    return ModuleScaffold(
      title: 'Target Penjualan',
      onRefresh: _load,
      child: _loading || _error != null
          ? ModuleState(loading: _loading, error: _error, onRetry: _load)
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              children: [
                ClayBox(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text('Tercapai hari ini',
                          style: TextStyle(fontSize: 12, color: MoodaTheme.muted)),
                      const SizedBox(height: 4),
                      Text(Rupiah.format(achieved), style: MoodaTheme.number(size: 24)),
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(100),
                        child: LinearProgressIndicator(
                          value: pct,
                          minHeight: 10,
                          backgroundColor: MoodaTheme.line,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        target > 0
                            ? '${(_data?['progress_pct'] ?? 0)}% dari target ${Rupiah.format(target)}'
                            : 'Target hari ini belum diatur.',
                        style: const TextStyle(fontSize: 12, color: MoodaTheme.muted),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                ClayButton(
                  label: target > 0 ? 'Ubah target' : 'Atur target',
                  icon: LucideIcons.target,
                  onPressed: _edit,
                ),
              ],
            ),
    );
  }
}

// ======================= Rincian HPP per menu =======================
Future<void> showHppBreakdown(
  BuildContext context,
  int menuId,
  String menuName, {
  required String from,
  required String to,
}) async {
  Json data;
  try {
    data = await AdminService.hppBreakdown(menuId, from: from, to: to);
  } catch (e) {
    if (context.mounted) await runAction(context, () => Future.error(e));
    return;
  }
  if (!context.mounted) return;

  final rows = (data['ingredients'] as List? ?? const []).whereType<Map>().toList();

  Widget line(String k, String v, {bool strong = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          children: [
            Expanded(
              child: Text(k,
                  style: TextStyle(
                      fontSize: 12.5,
                      color: strong ? MoodaTheme.ink : MoodaTheme.muted,
                      fontWeight: strong ? FontWeight.w800 : FontWeight.w500)),
            ),
            Text(v,
                style: const TextStyle(
                    fontSize: 12.5, fontWeight: FontWeight.w700, color: MoodaTheme.ink)),
          ],
        ),
      );

  await showClayDialog<void>(
    context: context,
    title: 'HPP · $menuName',
    subtitle: '$from s/d $to',
    content: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        line('Porsi terjual', '${((data['sold_qty'] as num?) ?? 0).toInt()}'),
        line('Total HPP', Rupiah.format((data['total_hpp'] as num?) ?? 0)),
        line('HPP per porsi', Rupiah.format((data['hpp_per_portion'] as num?) ?? 0),
            strong: true),
        const Divider(height: 20),
        if (rows.isEmpty)
          const Text('Tidak ada pemakaian bahan tercatat (resep belum diisi?).',
              style: TextStyle(fontSize: 12, color: MoodaTheme.muted))
        else
          for (final r in rows)
            line('${r['ingredient']} (${r['qty']} ${r['unit'] ?? ''})',
                Rupiah.format((r['cost'] as num?) ?? 0)),
      ],
    ),
  );
}

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/api_client.dart';
import '../core/theme.dart';
import '../services/admin_service.dart';
import '../widgets/clay.dart';
import '../widgets/clay_dialog.dart';
import '../widgets/feedback.dart';
import '../widgets/list_module.dart';
import '../widgets/module_scaffold.dart';

String _when(dynamic v) {
  final d = DateTime.tryParse('${v ?? ''}')?.toLocal();
  return d == null ? '-' : DateFormat('d MMM yyyy, HH:mm', 'id').format(d);
}

/// Akun saya: profil, ganti kata sandi, perangkat aktif, dan riwayat login
/// (padanan menu My Profile / My Security / Login Session di web).
class AkunScreen extends StatefulWidget {
  const AkunScreen({super.key});

  @override
  State<AkunScreen> createState() => _AkunScreenState();
}

class _AkunScreenState extends State<AkunScreen> {
  Json? _profile;
  List<Json> _devices = [];
  List<Json> _history = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  static List<Json> _list(dynamic v) =>
      (v as List? ?? const []).whereType<Map>().map((e) => Json.from(e)).toList();

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await Future.wait([AdminService.profile(), AdminService.sessions()]);
      if (!mounted) return;
      setState(() {
        _profile = res[0];
        _devices = _list(res[1]['devices']);
        _history = _list(res[1]['history']);
      });
    } catch (e) {
      if (mounted) setState(() => _error = ApiClient.errorMessage(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _editProfile() async {
    final p = _profile ?? const {};
    final name = TextEditingController(text: '${p['name'] ?? ''}');
    final email = TextEditingController(text: '${p['email'] ?? ''}');
    final wa = TextEditingController(text: '${p['no_wa'] ?? ''}');

    final ok = await showClayFormDialog(
      context: context,
      title: 'Ubah profil',
      fields: [
        TextField(controller: name, decoration: const InputDecoration(labelText: 'Nama lengkap')),
        TextField(
          controller: email,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(labelText: 'Email'),
        ),
        TextField(
          controller: wa,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(labelText: 'No. WhatsApp'),
        ),
      ],
    );
    if (ok != true || !mounted) return;
    await runAction(
      context,
      () => AdminService.updateProfile(name.text.trim(), email.text.trim(), wa.text.trim()),
      reload: _load,
      success: 'Profil tersimpan.',
    );
  }

  Future<void> _changePassword() async {
    final current = TextEditingController();
    final next = TextEditingController();
    final confirm = TextEditingController();

    final ok = await showClayFormDialog(
      context: context,
      title: 'Ganti password',
      subtitle: 'Perangkat lain akan otomatis keluar.',
      fields: [
        TextField(
          controller: current,
          obscureText: true,
          decoration: const InputDecoration(labelText: 'Password lama'),
        ),
        TextField(
          controller: next,
          obscureText: true,
          decoration: const InputDecoration(labelText: 'Password baru (min. 8 karakter)'),
        ),
        TextField(
          controller: confirm,
          obscureText: true,
          decoration: const InputDecoration(labelText: 'Ulangi password baru'),
        ),
      ],
    );
    if (ok != true || !mounted) return;
    await runAction(
      context,
      () => AdminService.changePassword(current.text, next.text, confirm.text),
      reload: _load,
      success: 'Password berhasil diganti.',
    );
  }

  Future<void> _logoutOthers() async {
    final yes = await Notify.confirm(
      context,
      title: 'Keluarkan perangkat lain?',
      message: 'Semua perangkat selain HP ini harus login ulang.',
      confirmLabel: 'Ya, keluarkan',
      icon: LucideIcons.logOut,
      color: MoodaTheme.danger,
    );
    if (!yes || !mounted) return;
    await runAction(context, AdminService.revokeOtherTokens,
        reload: _load, success: 'Perangkat lain dikeluarkan.');
  }

  Widget _section(String title, {Widget? action}) => Padding(
        padding: const EdgeInsets.fromLTRB(2, 18, 2, 8),
        child: Row(
          children: [
            Expanded(
              child: Text(title,
                  style: const TextStyle(
                      fontSize: 13.5, fontWeight: FontWeight.w800, color: MoodaTheme.ink)),
            ),
            if (action != null) action,
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final p = _profile ?? const {};
    final roles = (p['roles'] as List? ?? const []).join(', ');
    final others = _devices.where((d) => d['current'] != true).length;

    return ModuleScaffold(
      title: 'Akun Saya',
      onRefresh: _load,
      child: _loading || _error != null
          ? ModuleState(loading: _loading, error: _error, onRetry: _load)
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                children: [
                  ClayBox(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        const ClayIconBadge(
                            icon: LucideIcons.userRound, color: MoodaTheme.primary, size: 44),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${p['name'] ?? '-'}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                      color: MoodaTheme.ink)),
                              Text('${p['email'] ?? '-'}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 12, color: MoodaTheme.muted)),
                              Text(
                                [
                                  if ((p['no_wa'] ?? '').toString().isNotEmpty) '${p['no_wa']}',
                                  if (roles.isNotEmpty) roles,
                                ].join(' · '),
                                style: const TextStyle(fontSize: 11.5, color: MoodaTheme.muted),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: ClayButton(
                          label: 'Ubah profil',
                          icon: LucideIcons.pencil,
                          height: 42,
                          onPressed: _editProfile,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ClayButton(
                          label: 'Password',
                          icon: LucideIcons.keyRound,
                          height: 42,
                          color: MoodaTheme.bg,
                          textColor: MoodaTheme.primary,
                          onPressed: _changePassword,
                        ),
                      ),
                    ],
                  ),
                  _section(
                    'Perangkat aplikasi (${_devices.length})',
                    action: others > 0
                        ? TextButton(
                            onPressed: _logoutOthers,
                            child: const Text('Keluarkan lainnya',
                                style: TextStyle(fontSize: 12, color: MoodaTheme.danger)),
                          )
                        : null,
                  ),
                  for (final d in _devices) ...[
                    ListTileCard(
                      icon: LucideIcons.smartphone,
                      color: d['current'] == true ? MoodaTheme.success : const Color(0xFF64748B),
                      title: '${d['name'] ?? 'Perangkat'}${d['current'] == true ? ' (HP ini)' : ''}',
                      subtitle: 'Terakhir aktif ${_when(d['last_used_at'] ?? d['created_at'])}',
                      trailing: d['current'] == true
                          ? null
                          : RowAction(
                              icon: LucideIcons.logOut,
                              color: MoodaTheme.danger,
                              onTap: () => runAction(
                                context,
                                () => AdminService.revokeToken((d['id'] as num).toInt()),
                                reload: _load,
                                success: 'Perangkat dikeluarkan.',
                              ),
                            ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  _section('Riwayat login web'),
                  if (_history.isEmpty)
                    const Text('Belum ada riwayat.',
                        style: TextStyle(fontSize: 12, color: MoodaTheme.muted))
                  else
                    for (final h in _history) ...[
                      ListTileCard(
                        icon: h['type'] == 'logout' ? LucideIcons.logOut : LucideIcons.logIn,
                        color: h['type'] == 'logout' ? MoodaTheme.muted : MoodaTheme.primary,
                        title: '${h['description'] ?? h['type']}',
                        subtitle: [
                          _when(h['created_at']),
                          if (h['device'] != null) '${h['device']}',
                          if (h['ip'] != null) '${h['ip']}',
                        ].join(' · '),
                      ),
                      const SizedBox(height: 8),
                    ],
                ],
              ),
            ),
    );
  }
}

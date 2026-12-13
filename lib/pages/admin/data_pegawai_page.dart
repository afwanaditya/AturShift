import 'package:flutter/material.dart';

import '../../data/repo.dart';
import '../../models.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

class _PegawaiData {
  const _PegawaiData({required this.profiles, required this.outlets});

  final List<Profile> profiles;
  final List<Outlet> outlets;

  String? outletName(String? id) {
    for (final o in outlets) {
      if (o.id == id) return o.nama;
    }
    return null;
  }
}

/// Data pegawai: daftar profil, edit, dan tambah outlet.
class DataPegawaiPage extends StatefulWidget {
  const DataPegawaiPage({super.key, required this.profile});

  final Profile profile;

  @override
  State<DataPegawaiPage> createState() => _DataPegawaiPageState();
}

class _DataPegawaiPageState extends State<DataPegawaiPage> {
  late Future<_PegawaiData> _future;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_PegawaiData> _load() async {
    final res = await Future.wait<Object>([Repo.profiles(), Repo.outlets()]);
    return _PegawaiData(
      profiles: res[0] as List<Profile>,
      outlets: res[1] as List<Outlet>,
    );
  }

  Future<void> _refresh() {
    setState(() => _future = _load());
    return _future.then((_) {}, onError: (_) {});
  }

  Future<void> _addOutlet() async {
    final added = await showDialog<bool>(
      context: context,
      builder: (_) => const _OutletDialog(),
    );
    if (added == true && mounted) {
      showSnack(context, 'Outlet ditambahkan.');
      _refresh();
    }
  }

  Future<void> _edit(Profile p, List<Outlet> outlets) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _EditPegawaiDialog(
        profile: p,
        outlets: outlets,
        isSelf: p.id == widget.profile.id,
      ),
    );
    if (saved == true && mounted) {
      showSnack(context, 'Data ${p.displayName} disimpan.');
      _refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(24),
        children: [
          PageHeader(
            title: 'Data Pegawai',
            subtitle: 'Kelola nama, jabatan, outlet, peran, dan status pegawai.',
            actions: [
              OutlinedButton.icon(
                onPressed: _addOutlet,
                icon: const Icon(Icons.add_business_outlined),
                label: const Text('Tambah outlet'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const AppCard(
            color: AppColors.soft,
            borderColor: AppColors.soft,
            child: Row(
              children: [
                Icon(Icons.info_outline, color: AppColors.primary),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Pegawai baru otomatis muncul di daftar ini setelah login dengan '
                    'akun Google untuk pertama kali. Setelah itu, atur jabatan dan outletnya di sini.',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: 'Cari nama, email, atau jabatan',
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppColors.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppColors.border),
              ),
            ),
            onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
          ),
          const SizedBox(height: 16),
          FutureView<_PegawaiData>(
            future: _future,
            onRetry: _refresh,
            builder: (context, d) => _content(d),
          ),
        ],
      ),
    );
  }

  Widget _content(_PegawaiData d) {
    final list = d.profiles.where((p) {
      if (_query.isEmpty) return true;
      return p.displayName.toLowerCase().contains(_query) ||
          p.email.toLowerCase().contains(_query) ||
          (p.jabatan ?? '').toLowerCase().contains(_query);
    }).toList()
      ..sort((a, b) {
        // Aktif dulu, lalu urut nama.
        if (a.aktif != b.aktif) return a.aktif ? -1 : 1;
        return a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase());
      });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (d.outlets.isNotEmpty) ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text('Outlet:', style: TextStyle(color: AppColors.muted)),
              for (final o in d.outlets)
                Tooltip(
                  message: o.alamat ?? '',
                  child: Pill(
                    label: o.nama,
                    background: Colors.white,
                    foreground: AppColors.dark,
                    icon: Icons.storefront_outlined,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
        ],
        Text(
          '${list.length} dari ${d.profiles.length} pengguna',
          style: const TextStyle(color: AppColors.muted, fontSize: 13),
        ),
        const SizedBox(height: 8),
        if (list.isEmpty)
          AppCard(
            child: EmptyState(
              icon: Icons.person_search_outlined,
              title: d.profiles.isEmpty ? 'Belum ada pegawai' : 'Tidak ada yang cocok',
              message: d.profiles.isEmpty
                  ? 'Minta pegawai login dengan Google agar profilnya terbuat.'
                  : 'Coba kata kunci lain.',
            ),
          )
        else
          AppCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                for (var i = 0; i < list.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  _row(list[i], d),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _row(Profile p, _PegawaiData d) {
    final outlet = d.outletName(p.outletId);
    final info = [
      (p.jabatan == null || p.jabatan!.isEmpty) ? 'Jabatan belum diatur' : p.jabatan!,
      outlet ?? 'Outlet belum diatur',
    ].join(' · ');
    return Opacity(
      opacity: p.aktif ? 1 : 0.6,
      child: ListTile(
        onTap: () => _edit(p, d.outlets),
        leading: PersonAvatar(p),
        title: Wrap(
          spacing: 6,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(p.displayName, style: const TextStyle(fontWeight: FontWeight.w600)),
            if (p.isAdmin)
              const Pill(
                label: 'Admin',
                background: AppColors.soft,
                foreground: AppColors.primary,
                dense: true,
              ),
            if (!p.aktif)
              const Pill(
                label: 'Nonaktif',
                background: Color(0xFFF1F5F9),
                foreground: AppColors.muted,
                dense: true,
              ),
            if (p.id == widget.profile.id)
              const Pill(
                label: 'Kamu',
                background: Color(0xFFFFF1EC),
                foreground: Color(0xFF9A3412),
                dense: true,
              ),
          ],
        ),
        subtitle: Text('$info\n${p.email}'),
        isThreeLine: true,
        trailing: const Icon(Icons.edit_outlined, color: AppColors.muted),
      ),
    );
  }
}

class _EditPegawaiDialog extends StatefulWidget {
  const _EditPegawaiDialog({
    required this.profile,
    required this.outlets,
    required this.isSelf,
  });

  final Profile profile;
  final List<Outlet> outlets;
  final bool isSelf;

  @override
  State<_EditPegawaiDialog> createState() => _EditPegawaiDialogState();
}

class _EditPegawaiDialogState extends State<_EditPegawaiDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _nama = TextEditingController(text: widget.profile.nama ?? '');
  late final _jabatan = TextEditingController(text: widget.profile.jabatan ?? '');
  late String? _outletId =
      widget.outlets.any((o) => o.id == widget.profile.outletId) ? widget.profile.outletId : null;
  late String _role = widget.profile.role;
  late bool _aktif = widget.profile.aktif;
  bool _saving = false;

  @override
  void dispose() {
    _nama.dispose();
    _jabatan.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final jabatan = _jabatan.text.trim();
      await Repo.updateProfile(widget.profile.id, {
        'nama': _nama.text.trim(),
        'jabatan': jabatan.isEmpty ? null : jabatan,
        'outlet_id': _outletId,
        'role': _role,
        'aktif': _aktif,
      });
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      showSnack(context, errorText(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Edit pegawai'),
      content: SizedBox(
        width: 440,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(widget.profile.email, style: const TextStyle(color: AppColors.muted)),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _nama,
                  decoration: const InputDecoration(
                    labelText: 'Nama',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Nama wajib diisi' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _jabatan,
                  decoration: const InputDecoration(
                    labelText: 'Jabatan',
                    hintText: 'Contoh: Kasir, Barista',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String?>(
                  initialValue: _outletId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Outlet',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('Belum diatur'),
                    ),
                    for (final o in widget.outlets)
                      DropdownMenuItem<String?>(value: o.id, child: Text(o.nama)),
                  ],
                  onChanged: (v) => setState(() => _outletId = v),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _role,
                  decoration: InputDecoration(
                    labelText: 'Peran',
                    border: const OutlineInputBorder(),
                    helperText: widget.isSelf
                        ? 'Kamu tidak bisa mengubah peran akunmu sendiri.'
                        : null,
                  ),
                  items: const [
                    DropdownMenuItem(value: 'pegawai', child: Text('Pegawai')),
                    DropdownMenuItem(value: 'admin', child: Text('Admin')),
                  ],
                  onChanged: widget.isSelf
                      ? null
                      : (v) => setState(() => _role = v ?? 'pegawai'),
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Aktif'),
                  subtitle: Text(
                    widget.isSelf
                        ? 'Akunmu sendiri selalu aktif.'
                        : 'Pegawai nonaktif tidak tampil di jadwal dan daftar rekan.',
                  ),
                  value: _aktif,
                  onChanged: widget.isSelf ? null : (v) => setState(() => _aktif = v),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context, false),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                )
              : const Text('Simpan'),
        ),
      ],
    );
  }
}

class _OutletDialog extends StatefulWidget {
  const _OutletDialog();

  @override
  State<_OutletDialog> createState() => _OutletDialogState();
}

class _OutletDialogState extends State<_OutletDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nama = TextEditingController();
  final _alamat = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _nama.dispose();
    _alamat.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await Repo.addOutlet(nama: _nama.text.trim(), alamat: _alamat.text.trim());
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      showSnack(context, errorText(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Tambah outlet'),
      content: SizedBox(
        width: 400,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _nama,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Nama outlet',
                  border: OutlineInputBorder(),
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Nama outlet wajib diisi' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _alamat,
                decoration: const InputDecoration(
                  labelText: 'Alamat (opsional)',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context, false),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}

import 'package:flutter/material.dart';

import '../../data/repo.dart';
import '../../models.dart';
import '../../theme.dart';
import '../../utils/dates.dart';
import '../../widgets/common.dart';

class _PegawaiData {
  const _PegawaiData({
    required this.profiles,
    required this.outlets,
    required this.invites,
    required this.company,
  });

  final List<Profile> profiles;
  final List<Outlet> outlets;
  final List<EmployeeInvite> invites;
  final Company? company;

  /// Anggota terdaftar + undangan yang menunggu login pertama.
  int get kuotaTerpakai => profiles.length + invites.length;

  String? outletName(String? id) {
    for (final o in outlets) {
      if (o.id == id) return o.nama;
    }
    return null;
  }
}

enum _EditResult { saved, removed }

/// Data pegawai: daftar profil, undangan, edit, dan tambah outlet.
class DataPegawaiPage extends StatefulWidget {
  const DataPegawaiPage({super.key, required this.profile, this.company});

  final Profile profile;
  final Company? company;

  @override
  State<DataPegawaiPage> createState() => _DataPegawaiPageState();
}

class _DataPegawaiPageState extends State<DataPegawaiPage> {
  late Future<_PegawaiData> _future;
  String _query = '';
  final Set<String> _busyInvites = {};

  String? get _companyId => widget.profile.companyId ?? widget.company?.id;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_PegawaiData> _load() async {
    final res = await Future.wait<Object?>([
      Repo.profiles(),
      Repo.outlets(),
      Repo.invites(),
      Repo.getMyCompany(),
    ]);
    return _PegawaiData(
      profiles: res[0] as List<Profile>,
      outlets: res[1] as List<Outlet>,
      invites: res[2] as List<EmployeeInvite>,
      company: (res[3] as Company?) ?? widget.company,
    );
  }

  Future<void> _refresh() {
    setState(() => _future = _load());
    return _future.then((_) {}, onError: (_) {});
  }

  bool _ensureCompany() {
    if (_companyId != null) return true;
    showSnack(context, 'Data perusahaan tidak ditemukan. Muat ulang halaman.', error: true);
    return false;
  }

  Future<void> _addOutlet() async {
    if (!_ensureCompany()) return;
    final added = await showDialog<bool>(
      context: context,
      builder: (_) => _OutletDialog(companyId: _companyId!),
    );
    if (added == true && mounted) {
      showSnack(context, 'Outlet ditambahkan.');
      _refresh();
    }
  }

  Future<void> _addPegawai(List<Outlet> outlets) async {
    if (!_ensureCompany()) return;
    final email = await showDialog<String>(
      context: context,
      builder: (_) => _InviteDialog(companyId: _companyId!, outlets: outlets),
    );
    if (email != null && mounted) {
      showSnack(
        context,
        '$email ditambahkan. Pegawai cukup masuk dengan akun Google tersebut.',
      );
      _refresh();
    }
  }

  Future<void> _cancelInvite(EmployeeInvite inv) async {
    final ok = await confirmDialog(
      context,
      title: 'Batalkan undangan?',
      message: '${inv.email} tidak akan bisa masuk ke perusahaan ini kecuali diundang lagi.',
      confirmLabel: 'Batalkan undangan',
      cancelLabel: 'Kembali',
      destructive: true,
    );
    if (!ok || !mounted) return;
    setState(() => _busyInvites.add(inv.id));
    try {
      await Repo.deleteInvite(inv.id);
      if (!mounted) return;
      showSnack(context, 'Undangan untuk ${inv.email} dibatalkan.');
      await _refresh();
    } catch (e) {
      if (mounted) showSnack(context, errorText(e), error: true);
    } finally {
      if (mounted) setState(() => _busyInvites.remove(inv.id));
    }
  }

  Future<void> _edit(Profile p, List<Outlet> outlets) async {
    final result = await showDialog<_EditResult>(
      context: context,
      builder: (_) => _EditPegawaiDialog(
        profile: p,
        outlets: outlets,
        isSelf: p.id == widget.profile.id,
      ),
    );
    if (result == null || !mounted) return;
    showSnack(
      context,
      result == _EditResult.removed
          ? '${p.displayName} dikeluarkan dari perusahaan.'
          : 'Data ${p.displayName} disimpan.',
    );
    _refresh();
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(24),
        children: [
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

    final company = d.company;
    final penuh = company != null && d.kuotaTerpakai >= company.maksPegawai;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: 'Data Pegawai',
          subtitle: 'Tambah pegawai, atur jabatan, outlet, peran, dan status.',
          actions: [
            OutlinedButton.icon(
              onPressed: _addOutlet,
              icon: const Icon(Icons.add_business_outlined),
              label: const Text('Tambah outlet'),
            ),
            FilledButton.icon(
              onPressed: () => _addPegawai(d.outlets),
              icon: const Icon(Icons.person_add_alt_1_outlined),
              label: const Text('Tambah pegawai'),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (company != null) ...[
          AppCard(
            color: penuh ? const Color(0xFFFFF1EC) : Colors.white,
            borderColor: penuh ? const Color(0xFFFED7CC) : AppColors.border,
            child: Row(
              children: [
                Icon(
                  Icons.groups_outlined,
                  color: penuh ? AppColors.accent : AppColors.primary,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${d.kuotaTerpakai} dari ${company.maksPegawai} pegawai '
                        '(paket ${company.paketLabel})',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        penuh
                            ? 'Kuota penuh. Upgrade paket di menu Langganan untuk menambah pegawai.'
                            : 'Termasuk ${d.invites.length} undangan yang menunggu login pertama.',
                        style: const TextStyle(color: AppColors.muted, fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        const AppCard(
          color: AppColors.soft,
          borderColor: AppColors.soft,
          child: Row(
            children: [
              Icon(Icons.info_outline, color: AppColors.primary),
              SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Pegawai yang ditambahkan muncul di daftar pegawai setelah login dengan '
                  'akun Google (email yang didaftarkan) untuk pertama kali.',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (d.invites.isNotEmpty) ...[
          SectionTitle('Menunggu login pertama (${d.invites.length})'),
          AppCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                for (var i = 0; i < d.invites.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  _inviteRow(d.invites[i], d),
                ],
              ],
            ),
          ),
          const SizedBox(height: 20),
        ],
        const SectionTitle('Anggota perusahaan'),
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
        const SizedBox(height: 12),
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
          '${list.length} dari ${d.profiles.length} anggota',
          style: const TextStyle(color: AppColors.muted, fontSize: 13),
        ),
        const SizedBox(height: 8),
        if (list.isEmpty)
          AppCard(
            child: EmptyState(
              icon: Icons.person_search_outlined,
              title: d.profiles.isEmpty ? 'Belum ada anggota' : 'Tidak ada yang cocok',
              message: d.profiles.isEmpty
                  ? 'Tambahkan pegawai dengan tombol Tambah pegawai.'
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

  Widget _inviteRow(EmployeeInvite inv, _PegawaiData d) {
    final busy = _busyInvites.contains(inv.id);
    final info = [
      if (inv.jabatan != null && inv.jabatan!.isNotEmpty) inv.jabatan!,
      d.outletName(inv.outletId) ?? 'Outlet belum diatur',
      if (inv.createdAt != null) 'diundang ${fmtTanggalPendek(inv.createdAt!)}',
    ].join(' · ');
    return ListTile(
      leading: const CircleAvatar(
        backgroundColor: Color(0xFFFEF3C7),
        child: Icon(Icons.hourglass_top_outlined, color: Color(0xFF92400E), size: 20),
      ),
      title: Wrap(
        spacing: 6,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(inv.displayName, style: const TextStyle(fontWeight: FontWeight.w600)),
          if (inv.isAdmin)
            const Pill(
              label: 'HRD/Admin',
              background: AppColors.soft,
              foreground: AppColors.primary,
              dense: true,
            ),
        ],
      ),
      subtitle: Text(inv.nama == null || inv.nama!.trim().isEmpty ? info : '${inv.email}\n$info'),
      isThreeLine: !(inv.nama == null || inv.nama!.trim().isEmpty),
      trailing: TextButton(
        style: TextButton.styleFrom(foregroundColor: const Color(0xFFB91C1C)),
        onPressed: busy ? null : () => _cancelInvite(inv),
        child: Text(busy ? 'Membatalkan…' : 'Batalkan undangan'),
      ),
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
                label: 'HRD/Admin',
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

// ---------------------------------------------------------------------
// Dialog tambah pegawai (undangan)
// ---------------------------------------------------------------------

final _emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

class _InviteDialog extends StatefulWidget {
  const _InviteDialog({required this.companyId, required this.outlets});

  final String companyId;
  final List<Outlet> outlets;

  @override
  State<_InviteDialog> createState() => _InviteDialogState();
}

class _InviteDialogState extends State<_InviteDialog> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _nama = TextEditingController();
  final _jabatan = TextEditingController();
  String? _outletId;
  String _role = 'pegawai';
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.outlets.length == 1) _outletId = widget.outlets.first.id;
  }

  @override
  void dispose() {
    _email.dispose();
    _nama.dispose();
    _jabatan.dispose();
    super.dispose();
  }

  String? _clean(TextEditingController c) {
    final v = c.text.trim();
    return v.isEmpty ? null : v;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final email = _email.text.trim().toLowerCase();
      await Repo.createInvite(
        companyId: widget.companyId,
        email: email,
        nama: _clean(_nama),
        jabatan: _clean(_jabatan),
        outletId: _outletId,
        role: _role,
      );
      if (mounted) Navigator.pop(context, email);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = errorText(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Tambah pegawai'),
      content: SizedBox(
        width: 460,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Masukkan email Google pegawai. Ia bisa langsung masuk ke perusahaan '
                  'ini saat login pertama kali dengan email tersebut.',
                  style: TextStyle(color: AppColors.muted),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _email,
                  enabled: !_saving,
                  autofocus: true,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Email Google *',
                    hintText: 'nama@gmail.com',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) {
                    final t = (v ?? '').trim();
                    if (t.isEmpty) return 'Email wajib diisi';
                    if (!_emailPattern.hasMatch(t)) return 'Format email tidak valid';
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _nama,
                  enabled: !_saving,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Nama',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _jabatan,
                  enabled: !_saving,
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
                    const DropdownMenuItem<String?>(value: null, child: Text('Belum diatur')),
                    for (final o in widget.outlets)
                      DropdownMenuItem<String?>(value: o.id, child: Text(o.nama)),
                  ],
                  onChanged: _saving ? null : (v) => setState(() => _outletId = v),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _role,
                  decoration: const InputDecoration(
                    labelText: 'Peran',
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'pegawai', child: Text('Pegawai')),
                    DropdownMenuItem(value: 'admin', child: Text('HRD / Admin')),
                  ],
                  onChanged: _saving ? null : (v) => setState(() => _role = v ?? 'pegawai'),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEE2E2),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(_error!, style: const TextStyle(color: Color(0xFF991B1B))),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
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
              : const Text('Tambahkan'),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------
// Dialog edit pegawai
// ---------------------------------------------------------------------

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
      if (mounted) Navigator.pop(context, _EditResult.saved);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      showSnack(context, errorText(e), error: true);
    }
  }

  Future<void> _remove() async {
    final ok = await confirmDialog(
      context,
      title: 'Keluarkan ${widget.profile.displayName}?',
      message: 'Ia tidak bisa lagi mengakses data perusahaan ini dan tidak dihitung dalam '
          'kuota pegawai. Riwayat jadwal dan absensinya tidak ikut terhapus.',
      confirmLabel: 'Keluarkan',
      destructive: true,
    );
    if (!ok || !mounted) return;
    setState(() => _saving = true);
    try {
      await Repo.removeFromCompany(widget.profile.id);
      if (mounted) Navigator.pop(context, _EditResult.removed);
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
                    DropdownMenuItem(value: 'admin', child: Text('HRD / Admin')),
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
                        : 'Pegawai nonaktif tidak bisa masuk dan tidak tampil di jadwal.',
                  ),
                  value: _aktif,
                  onChanged: widget.isSelf ? null : (v) => setState(() => _aktif = v),
                ),
                if (!widget.isSelf) ...[
                  const Divider(height: 24),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      style: TextButton.styleFrom(foregroundColor: const Color(0xFFB91C1C)),
                      onPressed: _saving ? null : _remove,
                      icon: const Icon(Icons.person_remove_outlined),
                      label: const Text('Keluarkan dari perusahaan'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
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

// ---------------------------------------------------------------------
// Dialog tambah outlet
// ---------------------------------------------------------------------

class _OutletDialog extends StatefulWidget {
  const _OutletDialog({required this.companyId});

  final String companyId;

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
      await Repo.addOutlet(
        companyId: widget.companyId,
        nama: _nama.text.trim(),
        alamat: _alamat.text.trim(),
      );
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

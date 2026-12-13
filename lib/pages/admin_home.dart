import 'package:flutter/material.dart';

import '../models.dart';
import '../widgets/brand.dart';
import '../widgets/common.dart';
import 'admin/dasbor_page.dart';
import 'admin/data_pegawai_page.dart';
import 'admin/jadwal_shift_page.dart';
import 'admin/pengajuan_admin_page.dart';

class _Menu {
  const _Menu(this.icon, this.label, this.description);
  final IconData icon;
  final String label;
  final String description;
}

const _menus = <_Menu>[
  _Menu(Icons.dashboard_outlined, 'Dasbor', 'Ringkasan pegawai, shift, dan pengajuan.'),
  _Menu(Icons.people_outline, 'Data Pegawai', 'Kelola profil, jabatan, dan outlet pegawai.'),
  _Menu(Icons.calendar_month_outlined, 'Jadwal Shift', 'Susun jadwal, pola berulang, dan edit massal.'),
  _Menu(Icons.fact_check_outlined, 'Pengajuan', 'Setujui atau tolak cuti, ubah shift, dan tukar shift.'),
  _Menu(Icons.face_retouching_natural_outlined, 'Absensi & Rekap', 'Absensi wajah dan rekap jam kerja pegawai.'),
];

/// Tampilan utama admin/HRD (web).
class AdminHome extends StatefulWidget {
  const AdminHome({super.key, required this.profile});

  final Profile profile;

  @override
  State<AdminHome> createState() => _AdminHomeState();
}

class _AdminHomeState extends State<AdminHome> {
  int _index = 0;

  Widget _content() {
    switch (_index) {
      case 0:
        return DasborPage(
          profile: widget.profile,
          onNavigate: (i) => setState(() => _index = i),
        );
      case 1:
        return DataPegawaiPage(profile: widget.profile);
      case 2:
        return const JadwalShiftPage();
      case 3:
        return const PengajuanAdminPage();
      default:
        final menu = _menus[_index];
        return ListView(
          padding: const EdgeInsets.all(24),
          children: [
            PageHeader(title: menu.label, subtitle: menu.description),
            const SizedBox(height: 24),
            ComingSoonCard(
              icon: menu.icon,
              title: menu.label,
              description: '${menu.description} Dikerjakan pada Fase 5.',
            ),
          ],
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;

    return Scaffold(
      appBar: AppBar(
        title: const BrandTitle(),
        actions: const [LogoutButton(), SizedBox(width: 8)],
      ),
      drawer: wide
          ? null
          : NavigationDrawer(
              selectedIndex: _index,
              onDestinationSelected: (i) {
                setState(() => _index = i);
                Navigator.pop(context);
              },
              children: [
                const SizedBox(height: 16),
                for (final m in _menus)
                  NavigationDrawerDestination(
                    icon: Icon(m.icon),
                    label: Text(m.label),
                  ),
              ],
            ),
      body: wide
          ? Row(
              children: [
                NavigationRail(
                  selectedIndex: _index,
                  onDestinationSelected: (i) => setState(() => _index = i),
                  labelType: NavigationRailLabelType.all,
                  destinations: [
                    for (final m in _menus)
                      NavigationRailDestination(
                        icon: Icon(m.icon),
                        label: Text(m.label),
                      ),
                  ],
                ),
                const VerticalDivider(width: 1),
                Expanded(child: _content()),
              ],
            )
          : _content(),
    );
  }
}

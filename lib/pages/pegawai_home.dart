import 'package:flutter/material.dart';

import '../models.dart';
import '../widgets/brand.dart';
import '../widgets/common.dart';
import 'pegawai/beranda_page.dart';
import 'pegawai/jadwal_page.dart';
import 'pegawai/pengajuan_page.dart';

/// Tampilan utama pegawai (mobile).
class PegawaiHome extends StatefulWidget {
  const PegawaiHome({super.key, required this.profile});

  final Profile profile;

  @override
  State<PegawaiHome> createState() => _PegawaiHomeState();
}

class _PegawaiHomeState extends State<PegawaiHome> {
  int _index = 0;

  void _go(int i) => setState(() => _index = i);

  Widget _page() {
    switch (_index) {
      case 1:
        return JadwalPage(profile: widget.profile);
      case 2:
        return PengajuanPage(profile: widget.profile);
      case 3:
        return ListView(
          padding: pagePadding(context),
          children: const [
            ComingSoonCard(
              icon: Icons.face_retouching_natural_outlined,
              title: 'Absensi',
              description:
                  'Clock in/out dengan pengenalan wajah dan rekap jam kerja saya. '
                  'Dikerjakan pada Fase 5.',
            ),
          ],
        );
      default:
        return BerandaPage(profile: widget.profile, onNavigate: _go);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const BrandTitle(),
        actions: const [LogoutButton(), SizedBox(width: 8)],
      ),
      body: _page(),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: _go,
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), label: 'Beranda'),
          NavigationDestination(icon: Icon(Icons.calendar_month_outlined), label: 'Jadwal'),
          NavigationDestination(icon: Icon(Icons.edit_calendar_outlined), label: 'Pengajuan'),
          NavigationDestination(icon: Icon(Icons.face_retouching_natural_outlined), label: 'Absensi'),
        ],
      ),
    );
  }
}

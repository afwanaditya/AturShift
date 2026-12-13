import 'package:flutter/material.dart';

import '../models.dart';
import '../theme.dart';
import '../widgets/brand.dart';

/// Tampilan utama pegawai (mobile).
class PegawaiHome extends StatefulWidget {
  const PegawaiHome({super.key, required this.profile});

  final Profile profile;

  @override
  State<PegawaiHome> createState() => _PegawaiHomeState();
}

class _PegawaiHomeState extends State<PegawaiHome> {
  int _index = 0;

  Widget _page() {
    switch (_index) {
      case 1:
        return const _Placeholder(
          icon: Icons.calendar_month_outlined,
          title: 'Jadwal & Roster Tim',
          description: 'Jadwal saya, jadwal rekan satu tim, dan ajakan tukar shift.',
        );
      case 2:
        return const _Placeholder(
          icon: Icons.edit_calendar_outlined,
          title: 'Pengajuan',
          description: 'Ajukan cuti dan ubah shift untuk banyak tanggal sekaligus.',
        );
      case 3:
        return const _Placeholder(
          icon: Icons.face_retouching_natural_outlined,
          title: 'Absensi',
          description: 'Clock in/out dengan pengenalan wajah dan rekap jam kerja saya.',
        );
      default:
        return _Beranda(profile: widget.profile);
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
        onDestinationSelected: (i) => setState(() => _index = i),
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

class _Beranda extends StatelessWidget {
  const _Beranda({required this.profile});

  final Profile profile;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          'Halo, ${profile.firstName}',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 4),
        Text(
          profile.jabatan ?? 'Pegawai',
          style: const TextStyle(color: AppColors.muted),
        ),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: AppColors.primary,
            borderRadius: BorderRadius.circular(16),
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Shift hari ini', style: TextStyle(color: Colors.white)),
              SizedBox(height: 6),
              Text(
                'Jadwal tampil di sini setelah admin menyusun shift',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const ComingSoonCard(
          icon: Icons.timer_outlined,
          title: 'Rekap jam kerja saya',
          description: 'Jam kerja, lembur, dan cuti per periode (fase berikutnya).',
        ),
      ],
    );
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder({
    required this.icon,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        ComingSoonCard(
          icon: icon,
          title: title,
          description: '$description (fase berikutnya)',
        ),
      ],
    );
  }
}

import 'package:flutter/material.dart';

import '../models.dart';
import '../theme.dart';

/// Label "Simulasi, tanpa pembayaran".
class SimulasiBadge extends StatelessWidget {
  const SimulasiBadge({super.key, this.text = 'Simulasi, tanpa pembayaran'});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF3C7),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.science_outlined, size: 14, color: Color(0xFF92400E)),
          const SizedBox(width: 4),
          Text(
            text,
            style: const TextStyle(
              color: Color(0xFF92400E),
              fontWeight: FontWeight.w600,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

/// Susunan kartu paket: berjajar di layar lebar, bertumpuk di ponsel.
class PaketGrid extends StatelessWidget {
  const PaketGrid({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        const gap = 12.0;
        final cols = c.maxWidth >= 640 ? children.length : 1;
        final w = (c.maxWidth - gap * (cols - 1)) / cols;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [for (final ch in children) SizedBox(width: w, child: ch)],
        );
      },
    );
  }
}

/// Kartu satu paket langganan.
class PaketCard extends StatelessWidget {
  const PaketCard({
    super.key,
    required this.paket,
    required this.selected,
    this.onTap,
    this.badge,
    this.action,
  });

  final PaketInfo paket;
  final bool selected;
  final VoidCallback? onTap;

  /// Label kecil di pojok kanan atas (mis. "Paket saat ini").
  final String? badge;

  /// Tombol di bawah kartu (mis. "Pilih paket").
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(16);
    return Material(
      color: selected ? AppColors.soft : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(
          color: selected ? AppColors.primary : AppColors.border,
          width: selected ? 2 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      paket.nama,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  if (badge != null)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        badge!,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    )
                  else if (onTap != null)
                    Icon(
                      selected ? Icons.radio_button_checked : Icons.radio_button_off,
                      color: selected ? AppColors.primary : AppColors.muted,
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Hingga ${paket.maksPegawai} pegawai',
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
              ),
              const SizedBox(height: 2),
              Text(
                paket.trial ? 'Uji coba gratis 14 hari' : 'Gratis selamanya',
                style: TextStyle(
                  color: paket.trial ? AppColors.primary : const Color(0xFF166534),
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 8),
              Text(paket.keterangan, style: const TextStyle(color: AppColors.muted, fontSize: 13)),
              if (action != null) ...[
                const SizedBox(height: 12),
                SizedBox(width: double.infinity, child: action!),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

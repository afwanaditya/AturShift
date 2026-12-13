import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models.dart';
import '../theme.dart';
import '../utils/dates.dart';

// ---------------------------------------------------------------------
// Pesan & error
// ---------------------------------------------------------------------

/// Pesan error yang ramah dibaca dari exception Supabase atau lainnya.
String errorText(Object error) {
  if (error is PostgrestException) return error.message;
  if (error is AuthException) return error.message;
  final s = error.toString();
  return s.startsWith('Exception: ') ? s.substring(11) : s;
}

void showSnack(BuildContext context, String message, {bool error = false}) {
  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      content: Text(message),
      behavior: SnackBarBehavior.floating,
      backgroundColor: error ? const Color(0xFFB91C1C) : AppColors.dark,
    ),
  );
}

/// Dialog konfirmasi ya/tidak.
Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  String? message,
  String confirmLabel = 'Ya',
  String cancelLabel = 'Batal',
  bool destructive = false,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: message == null ? null : Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text(cancelLabel),
        ),
        FilledButton(
          style: destructive
              ? FilledButton.styleFrom(backgroundColor: const Color(0xFFB91C1C))
              : null,
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return ok == true;
}

/// Pemilih rentang tanggal dengan teks Indonesia dan ukuran nyaman di desktop.
Future<DateTimeRange?> pickDateRange(
  BuildContext context, {
  DateTimeRange? initial,
  required DateTime firstDate,
  required DateTime lastDate,
  String helpText = 'Pilih rentang tanggal',
}) {
  return showDateRangePicker(
    context: context,
    initialDateRange: initial,
    firstDate: firstDate,
    lastDate: lastDate,
    helpText: helpText,
    saveText: 'Simpan',
    cancelText: 'Batal',
    confirmText: 'Pilih',
    errorFormatText: 'Format tanggal salah',
    errorInvalidText: 'Tanggal di luar batas',
    errorInvalidRangeText: 'Rentang tidak valid',
    fieldStartHintText: 'Mulai',
    fieldEndHintText: 'Selesai',
    fieldStartLabelText: 'Tanggal mulai',
    fieldEndLabelText: 'Tanggal selesai',
    builder: (context, child) {
      final wide = MediaQuery.sizeOf(context).width >= 600;
      if (!wide || child == null) return child ?? const SizedBox();
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480, maxHeight: 680),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: child,
          ),
        ),
      );
    },
  );
}

/// Padding halaman yang memusatkan konten di layar lebar.
EdgeInsets pagePadding(BuildContext context, {double maxWidth = 720}) {
  final w = MediaQuery.sizeOf(context).width;
  final side = w > maxWidth + 40 ? (w - maxWidth) / 2 : 20.0;
  return EdgeInsets.fromLTRB(side, 20, side, 32);
}

// ---------------------------------------------------------------------
// Kartu, header, status
// ---------------------------------------------------------------------

class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.color = Colors.white,
    this.borderColor = AppColors.border,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color color;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(16);
    return Material(
      color: color,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// Judul halaman + keterangan + tombol aksi opsional.
class PageHeader extends StatelessWidget {
  const PageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const [],
  });

  final String title;
  final String? subtitle;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final texts = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(title, style: Theme.of(context).textTheme.headlineSmall),
        if (subtitle != null) ...[
          const SizedBox(height: 4),
          Text(subtitle!, style: const TextStyle(color: AppColors.muted)),
        ],
      ],
    );
    if (actions.isEmpty) return texts;
    return Wrap(
      spacing: 16,
      runSpacing: 12,
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        texts,
        Wrap(spacing: 8, runSpacing: 8, children: actions),
      ],
    );
  }
}

/// Judul kecil untuk bagian di dalam halaman.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

class StatusBadge extends StatelessWidget {
  const StatusBadge(this.status, {super.key});

  final String status;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, label) = switch (status) {
      statusDisetujui => (const Color(0xFFDCFCE7), const Color(0xFF166534), 'Disetujui'),
      statusDitolak => (const Color(0xFFFEE2E2), const Color(0xFF991B1B), 'Ditolak'),
      statusDibatalkan => (const Color(0xFFF1F5F9), AppColors.muted, 'Dibatalkan'),
      _ => (const Color(0xFFFEF3C7), const Color(0xFF92400E), 'Menunggu'),
    };
    return Pill(label: label, background: bg, foreground: fg);
  }
}

/// Label kecil membulat.
class Pill extends StatelessWidget {
  const Pill({
    super.key,
    required this.label,
    required this.background,
    required this.foreground,
    this.icon,
    this.dense = false,
  });

  final String label;
  final Color background;
  final Color foreground;
  final IconData? icon;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: dense ? 8 : 10, vertical: dense ? 3 : 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: dense ? 12 : 14, color: foreground),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              color: foreground,
              fontWeight: FontWeight.w600,
              fontSize: dense ? 11.5 : 12.5,
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------
// Chip shift
// ---------------------------------------------------------------------

/// Chip berwarna untuk shift. Label selalu bertuliskan nama
/// (tidak mengandalkan warna saja).
class ShiftChip extends StatelessWidget {
  const ShiftChip({
    super.key,
    required this.label,
    required this.background,
    required this.foreground,
    this.icon,
    this.dense = false,
  });

  final String label;
  final Color background;
  final Color foreground;
  final IconData? icon;
  final bool dense;

  static const _liburBg = Color(0xFFF1F5F9);
  static const _liburFg = Color(0xFF475569);
  static const _cutiBg = Color(0xFFFCE7F3);
  static const _cutiFg = Color(0xFF9D174D);

  /// Warna (latar, teks) berdasarkan nama shift.
  static (Color, Color) colorsFor(String nama) {
    final n = nama.toLowerCase();
    if (n.contains('pagi')) return (const Color(0xFFFEF3C7), const Color(0xFF92400E));
    if (n.contains('siang')) return (const Color(0xFFE0F2FE), const Color(0xFF075985));
    if (n.contains('malam')) return (AppColors.soft, const Color(0xFF3730A3));
    return (const Color(0xFFDCFCE7), const Color(0xFF166534));
  }

  factory ShiftChip.shift(ShiftType? type, {Key? key, bool dense = false}) {
    if (type == null) {
      return ShiftChip(
        key: key,
        label: 'Kerja',
        background: const Color(0xFFDCFCE7),
        foreground: const Color(0xFF166534),
        dense: dense,
      );
    }
    final (bg, fg) = colorsFor(type.nama);
    return ShiftChip(
      key: key,
      label: type.nama,
      background: bg,
      foreground: fg,
      dense: dense,
    );
  }

  factory ShiftChip.libur({Key? key, bool dense = false}) => ShiftChip(
        key: key,
        label: 'Libur',
        background: _liburBg,
        foreground: _liburFg,
        dense: dense,
      );

  factory ShiftChip.cuti({Key? key, bool dense = false}) => ShiftChip(
        key: key,
        label: 'Cuti',
        background: _cutiBg,
        foreground: _cutiFg,
        icon: Icons.beach_access_outlined,
        dense: dense,
      );

  factory ShiftChip.empty({Key? key, bool dense = false}) => ShiftChip(
        key: key,
        label: 'Belum ada',
        background: Colors.white,
        foreground: const Color(0xFF94A3B8),
        dense: dense,
      );

  factory ShiftChip.fromSchedule(
    Schedule? s,
    Map<String, ShiftType> types, {
    Key? key,
    bool dense = false,
  }) {
    if (s == null) return ShiftChip.empty(key: key, dense: dense);
    if (s.isCuti) return ShiftChip.cuti(key: key, dense: dense);
    if (s.isLibur) return ShiftChip.libur(key: key, dense: dense);
    return ShiftChip.shift(types[s.shiftTypeId], key: key, dense: dense);
  }

  @override
  Widget build(BuildContext context) {
    final isEmpty = background == Colors.white;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: dense ? 8 : 12,
        vertical: dense ? 4 : 6,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
        border: isEmpty ? Border.all(color: AppColors.border) : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: dense ? 12 : 14, color: foreground),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              color: foreground,
              fontWeight: FontWeight.w600,
              fontSize: dense ? 12 : 13,
            ),
          ),
        ],
      ),
    );
  }
}

/// Keterangan jam untuk sebuah jadwal ("07.00–15.00", "Libur", ...).
String scheduleTimeLabel(Schedule? s, Map<String, ShiftType> types) {
  if (s == null) return 'Belum ada jadwal';
  if (s.isCuti) return 'Sedang cuti';
  if (s.isLibur) return 'Hari libur';
  return types[s.shiftTypeId]?.jamLabel ?? 'Jam belum diatur';
}

// ---------------------------------------------------------------------
// Loading, error, kosong
// ---------------------------------------------------------------------

class LoadError extends StatelessWidget {
  const LoadError({super.key, required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_off_outlined, size: 44, color: AppColors.accent),
          const SizedBox(height: 12),
          const Text(
            'Gagal memuat data',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.muted),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('Coba lagi'),
          ),
        ],
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
  });

  final IconData icon;
  final String title;
  final String? message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: AppColors.soft,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: AppColors.primary),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          if (message != null) ...[
            const SizedBox(height: 4),
            Text(
              message!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.muted),
            ),
          ],
        ],
      ),
    );
  }
}

/// FutureBuilder dengan tampilan loading, error (coba lagi), dan data.
///
/// Saat dimuat ulang, data lama tetap tampil dengan garis progres di atasnya.
class FutureView<T> extends StatelessWidget {
  const FutureView({
    super.key,
    required this.future,
    required this.onRetry,
    required this.builder,
  });

  final Future<T> future;
  final VoidCallback onRetry;
  final Widget Function(BuildContext context, T data) builder;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<T>(
      future: future,
      builder: (context, snap) {
        final waiting = snap.connectionState != ConnectionState.done;
        if (!waiting && snap.hasError) {
          return LoadError(message: errorText(snap.error!), onRetry: onRetry);
        }
        if (snap.hasData) {
          final content = builder(context, snap.data as T);
          if (!waiting) return content;
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const LinearProgressIndicator(minHeight: 2),
              content,
            ],
          );
        }
        return const Padding(
          padding: EdgeInsets.symmetric(vertical: 48),
          child: Center(child: CircularProgressIndicator()),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------
// Navigasi minggu & avatar
// ---------------------------------------------------------------------

class WeekNavigator extends StatelessWidget {
  const WeekNavigator({
    super.key,
    required this.weekStart,
    required this.onChanged,
  });

  final DateTime weekStart;
  final ValueChanged<DateTime> onChanged;

  @override
  Widget build(BuildContext context) {
    final isThisWeek = isSameDay(weekStart, startOfWeek(today()));
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Minggu sebelumnya',
            icon: const Icon(Icons.chevron_left),
            onPressed: () => onChanged(addDays(weekStart, -7)),
          ),
          Flexible(
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: isThisWeek ? null : () => onChanged(startOfWeek(today())),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      fmtRange(weekStart, addDays(weekStart, 6)),
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    Text(
                      isThisWeek ? 'Minggu ini' : 'Ketuk untuk ke minggu ini',
                      style: const TextStyle(color: AppColors.muted, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Minggu berikutnya',
            icon: const Icon(Icons.chevron_right),
            onPressed: () => onChanged(addDays(weekStart, 7)),
          ),
        ],
      ),
    );
  }
}

class PersonAvatar extends StatelessWidget {
  const PersonAvatar(this.profile, {super.key, this.radius = 20});

  final Profile profile;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return CircleAvatar(
      radius: radius,
      backgroundColor: AppColors.soft,
      child: Text(
        profile.initials,
        style: TextStyle(
          color: AppColors.primary,
          fontWeight: FontWeight.w700,
          fontSize: radius * 0.7,
        ),
      ),
    );
  }
}

/// Kolom isian yang menampilkan rentang tanggal terpilih.
class RangeField extends StatelessWidget {
  const RangeField({super.key, required this.label, required this.range, required this.onTap});

  final String label;
  final DateTimeRange? range;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final r = range;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          suffixIcon: const Icon(Icons.date_range_outlined),
        ),
        child: Text(
          r == null
              ? 'Ketuk untuk memilih'
              : '${fmtRange(r.start, r.end)} · ${daysBetween(r.start, r.end) + 1} hari',
          style: TextStyle(color: r == null ? AppColors.muted : AppColors.dark),
        ),
      ),
    );
  }
}

/// Map id → objek, untuk menggabungkan data di Flutter.
Map<String, T> byId<T>(Iterable<T> items, String Function(T) id) =>
    {for (final it in items) id(it): it};

/// Pemilih bulan: ◀ Desember 2026 ▶
class MonthNavigator extends StatelessWidget {
  const MonthNavigator({super.key, required this.month, required this.onChanged});

  /// Tanggal 1 bulan yang dipilih.
  final DateTime month;
  final ValueChanged<DateTime> onChanged;

  @override
  Widget build(BuildContext context) {
    final current = startOfMonth(today());
    final isThisMonth = month.year == current.year && month.month == current.month;
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Bulan sebelumnya',
            icon: const Icon(Icons.chevron_left),
            onPressed: () => onChanged(addMonths(month, -1)),
          ),
          Flexible(
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: isThisMonth ? null : () => onChanged(current),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      fmtBulan(month),
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    Text(
                      isThisMonth ? 'Bulan ini' : 'Ketuk untuk ke bulan ini',
                      style: const TextStyle(color: AppColors.muted, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Bulan berikutnya',
            icon: const Icon(Icons.chevron_right),
            onPressed: () => onChanged(addMonths(month, 1)),
          ),
        ],
      ),
    );
  }
}

/// Kotak angka ringkas (mis. "Hadir 20 hari").
class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.label,
    required this.value,
    this.icon,
    this.color = AppColors.primary,
  });

  final String label;
  final String value;
  final IconData? icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (icon != null) ...[
            Icon(icon, color: color, size: 20),
            const SizedBox(height: 8),
          ],
          Text(
            value,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(height: 1.1),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(color: AppColors.muted, fontSize: 12.5),
          ),
        ],
      ),
    );
  }
}

/// Grid responsif untuk [StatTile].
class StatGrid extends StatelessWidget {
  const StatGrid({super.key, required this.children, this.minTileWidth = 150});

  final List<Widget> children;
  final double minTileWidth;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        const gap = 10.0;
        var cols = ((c.maxWidth + gap) / (minTileWidth + gap)).floor();
        if (cols < 2) cols = 2;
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

/// Foto kecil dari URL (signed URL); ketuk untuk memperbesar.
class PhotoThumb extends StatelessWidget {
  const PhotoThumb({super.key, required this.url, this.size = 56, this.caption});

  final String? url;
  final double size;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final u = url;
    final placeholder = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      child: const Icon(Icons.no_photography_outlined, size: 20, color: AppColors.muted),
    );
    if (u == null) return placeholder;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => showDialog<void>(
        context: context,
        builder: (ctx) => Dialog(
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Flexible(
                  child: InteractiveViewer(
                    child: Image.network(
                      u,
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => const Padding(
                        padding: EdgeInsets.all(32),
                        child: Text('Foto gagal dimuat.', textAlign: TextAlign.center),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          caption ?? 'Foto',
                          style: const TextStyle(color: AppColors.muted),
                        ),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Tutup'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.network(
          u,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => placeholder,
          loadingBuilder: (context, child, progress) => progress == null
              ? child
              : SizedBox(
                  width: size,
                  height: size,
                  child: const Center(
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

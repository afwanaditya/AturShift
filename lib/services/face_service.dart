import 'dart:js_interop';
import 'dart:math' as math;
import 'dart:typed_data';

/// Dua wajah dianggap cocok bila jarak Euclidean descriptor-nya ≤ nilai ini.
const double faceMatchThreshold = 0.5;

/// Hasil pengambilan wajah dari kamera.
class FaceCapture {
  const FaceCapture(this.descriptor, this.jpegBytes);

  /// 128 angka pengenal wajah dari face-api.
  final List<double> descriptor;

  /// Foto bukti (JPEG).
  final Uint8List jpegBytes;
}

/// Error dari modul wajah, pesannya sudah berbahasa Indonesia.
class FaceException implements Exception {
  const FaceException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Jarak Euclidean antara dua descriptor wajah (semakin kecil semakin mirip).
double faceDistance(List<double> a, List<double> b) {
  if (a.length != b.length || a.isEmpty) return double.infinity;
  var sum = 0.0;
  for (var i = 0; i < a.length; i++) {
    final d = a[i] - b[i];
    sum += d * d;
  }
  return math.sqrt(sum);
}

bool isFaceMatch(double distance) => distance <= faceMatchThreshold;

// ---------------------------------------------------------------------
// Interop dengan web/face.js (window.aturFace)
// ---------------------------------------------------------------------

@JS('aturFace')
external _AturFace? get _aturFace;

extension type _AturFace._(JSObject _) implements JSObject {
  external JSPromise<_CaptureResult?> capture(_CaptureOptions options);
  external bool isSupported();
  external String? unsupportedReason();
  external String? get lastError;
}

extension type _CaptureOptions._(JSObject _) implements JSObject {
  external factory _CaptureOptions({String title, String instruction});
}

extension type _CaptureResult._(JSObject _) implements JSObject {
  external JSArray<JSNumber> get descriptor;
  external String get photo;
}

/// Jembatan Dart ke modul wajah JavaScript.
class FaceService {
  FaceService._();

  static const _notLoaded =
      'Modul kamera belum siap. Muat ulang halaman lalu coba lagi.';

  /// Alasan kamera tidak bisa dipakai, atau null bila bisa.
  static String? unsupportedReason() {
    final api = _aturFace;
    if (api == null) return _notLoaded;
    return api.unsupportedReason();
  }

  /// Membuka kamera dan mengambil satu wajah.
  /// Mengembalikan null bila pengguna menekan Batal.
  /// Melempar [FaceException] bila gagal.
  static Future<FaceCapture?> capture({
    required String title,
    required String instruction,
  }) async {
    final api = _aturFace;
    if (api == null) throw const FaceException(_notLoaded);

    _CaptureResult? result;
    try {
      result = await api
          .capture(_CaptureOptions(title: title, instruction: instruction))
          .toDart;
    } catch (_) {
      throw FaceException(api.lastError ?? 'Gagal mengambil wajah. Coba lagi.');
    }
    if (result == null) return null;

    final descriptor = [for (final n in result.descriptor.toDart) n.toDartDouble];
    if (descriptor.length != 128) {
      throw const FaceException('Data wajah tidak lengkap. Coba lagi.');
    }
    final bytes = UriData.parse(result.photo).contentAsBytes();
    return FaceCapture(descriptor, bytes);
  }
}

import 'dart:math' as math;
import 'dart:typed_data';

class AudioEnMemoria {
  final int frecuenciaHz;
  final BytesBuilder _pcm = BytesBuilder(copy: false);

  AudioEnMemoria(this.frecuenciaHz);

  int get bytes => _pcm.length;

  double get segundos => _pcm.length / (2 * frecuenciaHz);

  void agregar(Uint8List bloque) => _pcm.add(bloque);

  void descartar() => _pcm.clear();

  Uint8List comoWav() {
    final datos = _pcm.toBytes();
    final wav = Uint8List(44 + datos.length);
    final v = ByteData.view(wav.buffer);
    void texto(int pos, String s) {
      for (int i = 0; i < s.length; i++) {
        wav[pos + i] = s.codeUnitAt(i);
      }
    }

    texto(0, 'RIFF');
    v.setUint32(4, 36 + datos.length, Endian.little);
    texto(8, 'WAVE');
    texto(12, 'fmt ');
    v.setUint32(16, 16, Endian.little);
    v.setUint16(20, 1, Endian.little);
    v.setUint16(22, 1, Endian.little);
    v.setUint32(24, frecuenciaHz, Endian.little);
    v.setUint32(28, frecuenciaHz * 2, Endian.little);
    v.setUint16(32, 2, Endian.little);
    v.setUint16(34, 16, Endian.little);
    texto(36, 'data');
    v.setUint32(40, datos.length, Endian.little);
    wav.setRange(44, wav.length, datos);
    return wav;
  }

  static double nivel(Uint8List bloque) {
    final n = bloque.lengthInBytes ~/ 2;
    if (n == 0) return 0;
    final muestras = ByteData.sublistView(bloque);
    double suma = 0;
    for (int i = 0; i < n; i++) {
      final m = muestras.getInt16(i * 2, Endian.little) / 32768.0;
      suma += m * m;
    }
    final rms = math.sqrt(suma / n);
    if (rms <= 0) return 0;
    final db = 20 * math.log(rms) / math.ln10;
    return ((db + 60) / 60).clamp(0.0, 1.0);
  }
}

import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ya_mero_truena/monitor_en_vivo.dart';

List<String> simular(Uint8List wav) {
  final d = ByteData.sublistView(wav);
  int fs = d.getUint32(24, Endian.little);
  final canales = d.getUint16(22, Endian.little);
  int pos = 12;
  int inicio = 44, largo = wav.length - 44;
  while (pos + 8 <= wav.length) {
    final id = String.fromCharCodes(wav.sublist(pos, pos + 4));
    final tam = d.getUint32(pos + 4, Endian.little);
    if (id == 'data') {
      inicio = pos + 8;
      largo = tam.clamp(0, wav.length - inicio);
      break;
    }
    pos += 8 + tam + (tam & 1);
  }
  var pcm = wav.sublist(inicio, inicio + largo);
  if (canales == 2) {
    final m = Uint8List(pcm.length ~/ 2);
    for (int i = 0, j = 0; i + 3 < pcm.length; i += 4, j += 2) {
      m[j] = pcm[i];
      m[j + 1] = pcm[i + 1];
    }
    pcm = m;
  }
  final mon = MonitorEnVivo(fs);
  final out = <String>[];
  const trozo = 4096;
  int enviadas = 0;
  double sigEval = 0.5;
  for (int i = 0; i < pcm.length; i += trozo) {
    final b = pcm.sublist(i, (i + trozo).clamp(0, pcm.length));
    mon.agregar(Uint8List.fromList(b));
    enviadas += b.length ~/ 2;
    if (enviadas / fs >= sigEval) {
      sigEval += 0.5;
      out.add(mon.evaluar().tipo.name);
    }
  }
  return out;
}

String dominante(List<String> tl) {
  final cuenta = <String, int>{};
  for (final t in tl.skip(3)) {
    cuenta[t] = (cuenta[t] ?? 0) + 1;
  }
  return cuenta.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
}

Uint8List wavSintetico(int fs, double seg, double Function(double t) f) {
  final n = (fs * seg).round();
  final b = ByteData(44 + n * 2);
  void txt(int p, String s) {
    for (int i = 0; i < s.length; i++) {
      b.setUint8(p + i, s.codeUnitAt(i));
    }
  }

  txt(0, 'RIFF');
  b.setUint32(4, 36 + n * 2, Endian.little);
  txt(8, 'WAVE');
  txt(12, 'fmt ');
  b.setUint32(16, 16, Endian.little);
  b.setUint16(20, 1, Endian.little);
  b.setUint16(22, 1, Endian.little);
  b.setUint32(24, fs, Endian.little);
  b.setUint32(28, fs * 2, Endian.little);
  b.setUint16(32, 2, Endian.little);
  b.setUint16(34, 16, Endian.little);
  txt(36, 'data');
  b.setUint32(40, n * 2, Endian.little);
  for (int i = 0; i < n; i++) {
    b.setInt16(
      44 + i * 2,
      (f(i / fs).clamp(-1.0, 1.0) * 32767).round(),
      Endian.little,
    );
  }
  return b.buffer.asUint8List();
}

void main() {
  const audios = '../api_local/pruebas/audios';
  final hayAudios = Directory(audios).existsSync();

  test(
    'ventiladores del banco de pruebas: "se escucha bien"',
    () {
      for (final f in [
        'ventilador_sano',
        'ventilador_falla',
        'ventilador_falla_leve',
      ]) {
        final tl = simular(File('$audios/$f.wav').readAsBytesSync());
        expect(dominante(tl), 'bien', reason: '$f: $tl');
      }
    },
    skip: hayAudios ? false : 'Falta $audios',
  );

  test(
    'tono puro: "no se detecta un ventilador"',
    () {
      final tl = simular(File('$audios/tono_1000hz.wav').readAsBytesSync());
      expect(dominante(tl), 'noVentilador', reason: '$tl');
    },
    skip: hayAudios ? false : 'Falta $audios',
  );

  test('casi silencio y señal débil', () {
    final silencio = wavSintetico(
      44100,
      4,
      (t) => 0.001 * math.sin(2 * math.pi * 300 * t),
    );
    expect(dominante(simular(silencio)), 'silencio');
    final debil = wavSintetico(
      44100,
      4,
      (t) =>
          0.008 * math.sin(2 * math.pi * 300 * t) +
          0.004 * math.sin(2 * math.pi * 600 * t),
    );
    expect(dominante(simular(debil)), 'lejos');
  });

  test('ruido del cuarto sin ventilador: "no se detecta un ventilador"', () {
    const fs = 44100;
    final az = math.Random(7);
    double gauss() =>
        math.sqrt(-2 * math.log(az.nextDouble() + 1e-12)) *
        math.cos(2 * math.pi * az.nextDouble());
    final m = List<double>.filled(fs * 5, 0);
    double b0 = 0, b1 = 0, b2 = 0, b3 = 0, b4 = 0, b5 = 0, b6 = 0;
    for (int i = 0; i < m.length; i++) {
      final w = gauss();
      b0 = 0.99886 * b0 + w * 0.0555179;
      b1 = 0.99332 * b1 + w * 0.0750759;
      b2 = 0.969 * b2 + w * 0.153852;
      b3 = 0.8665 * b3 + w * 0.3104856;
      b4 = 0.55 * b4 + w * 0.5329522;
      b5 = -0.7616 * b5 - w * 0.016898;
      m[i] = b0 + b1 + b2 + b3 + b4 + b5 + b6 + w * 0.5362;
      b6 = w * 0.115926;
    }
    final rms = math.sqrt(m.fold<double>(0, (s, x) => s + x * x) / m.length);
    final k = math.pow(10, -38 / 20) / rms;
    final cuarto = wavSintetico(
      fs,
      5,
      (t) => m[math.min(m.length - 1, (t * fs).round())] * k,
    );
    expect(dominante(simular(cuarto)), 'noVentilador');
  });

  test('saturación', () {
    final fuerte = wavSintetico(
      44100,
      4,
      (t) => 1.6 * math.sin(2 * math.pi * 120 * t),
    );
    expect(dominante(simular(fuerte)), 'saturado');
  });

  test('calibración con WAVS', () {
    final dir = Platform.environment['WAVS'];
    if (dir == null) return;
    final archivos =
        Directory(dir)
            .listSync()
            .whereType<File>()
            .where((f) => f.path.endsWith('.wav'))
            .toList()
          ..sort((a, b) => a.path.compareTo(b.path));
    final sw = Stopwatch()..start();
    for (final f in archivos) {
      final tl = simular(f.readAsBytesSync());
      final nombre = f.uri.pathSegments.last.padRight(32);
      final partes = <String>[];
      for (final t in tl) {
        if (partes.isNotEmpty && partes.last.startsWith('$t×')) {
          final n = int.parse(partes.last.split('×')[1]) + 1;
          partes[partes.length - 1] = '$t×$n';
        } else {
          partes.add('$t×1');
        }
      }
      // ignore: avoid_print
      print('$nombre ${partes.join('  ')}');
    }
    // ignore: avoid_print
    print('tiempo total ${sw.elapsedMilliseconds} ms');
  });
}

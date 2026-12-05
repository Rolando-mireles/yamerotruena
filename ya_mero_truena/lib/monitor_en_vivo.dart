import 'dart:math' as math;
import 'dart:typed_data';

enum NivelAviso { neutral, bien, atencion, problema }

enum TipoAviso {
  escuchando,
  bien,
  saturado,
  silencio,
  lejos,
  viento,
  voces,
  musica,
  ruidoFondo,
  noVentilador,
}

class AvisoEnVivo {
  final TipoAviso tipo;
  final NivelAviso nivel;
  final String titulo;
  final String texto;

  const AvisoEnVivo(this.tipo, this.nivel, this.titulo, this.texto);

  static const escuchando = AvisoEnVivo(
    TipoAviso.escuchando,
    NivelAviso.neutral,
    'Escuchando…',
    'Mantén el teléfono quieto, cerca del motor.',
  );

  static AvisoEnVivo de(TipoAviso t) => switch (t) {
    TipoAviso.escuchando => escuchando,
    TipoAviso.bien => const AvisoEnVivo(
      TipoAviso.bien,
      NivelAviso.bien,
      'Se escucha bien el ventilador',
      'Mantén el teléfono quieto en esta posición.',
    ),
    TipoAviso.saturado => const AvisoEnVivo(
      TipoAviso.saturado,
      NivelAviso.atencion,
      'Demasiado cerca',
      'El sonido se satura. Aleja un poco el teléfono.',
    ),
    TipoAviso.silencio => const AvisoEnVivo(
      TipoAviso.silencio,
      NivelAviso.problema,
      'Casi no se escucha nada',
      'Acerca el teléfono al motor del ventilador.',
    ),
    TipoAviso.lejos => const AvisoEnVivo(
      TipoAviso.lejos,
      NivelAviso.atencion,
      'Muy lejos del ventilador',
      'Acércate más: de 5 a 15 cm del motor.',
    ),
    TipoAviso.viento => const AvisoEnVivo(
      TipoAviso.viento,
      NivelAviso.atencion,
      'Mucho viento en el micrófono',
      'Ponte a un lado o detrás del motor, fuera de la corriente de aire.',
    ),
    TipoAviso.voces => const AvisoEnVivo(
      TipoAviso.voces,
      NivelAviso.atencion,
      'Se escuchan voces',
      'Pide silencio un momento para no confundir el análisis.',
    ),
    TipoAviso.musica => const AvisoEnVivo(
      TipoAviso.musica,
      NivelAviso.atencion,
      'Se escucha música',
      'Apaga la música o la TV mientras grabas.',
    ),
    TipoAviso.ruidoFondo => const AvisoEnVivo(
      TipoAviso.ruidoFondo,
      NivelAviso.atencion,
      'Mucho ruido de fondo',
      'Busca un lugar más silencioso o acércate más al motor.',
    ),
    TipoAviso.noVentilador => const AvisoEnVivo(
      TipoAviso.noVentilador,
      NivelAviso.problema,
      'No se detecta un ventilador',
      'Verifica que esté encendido y apunta el micrófono hacia el motor.',
    ),
  };
}

class _Ventana {
  final double nivelDb;
  final double recortePct;
  final double vientoPct;
  final List<double> perfil;
  final List<_Linea> lineas;
  final int armonicos;
  final double tonoPct;
  final double planitud;
  final double centroideHz;

  _Ventana({
    required this.nivelDb,
    required this.recortePct,
    required this.vientoPct,
    required this.perfil,
    required this.lineas,
    required this.armonicos,
    required this.tonoPct,
    required this.planitud,
    required this.centroideHz,
  });
}

class _Linea {
  final double hz;
  final double promDb;
  final double amp;
  _Linea(this.hz, this.promDb, this.amp);
}

class _Biquad {
  final double b0, b1, b2, a1, a2;
  double _x1 = 0, _x2 = 0, _y1 = 0, _y2 = 0;

  _Biquad(this.b0, this.b1, this.b2, this.a1, this.a2);

  factory _Biquad.pasoAlto(double fc, int fs) {
    final w = 2 * math.pi * fc / fs;
    final al = math.sin(w) / (2 * math.sqrt1_2);
    final cw = math.cos(w);
    final a0 = 1 + al;
    return _Biquad(
      (1 + cw) / 2 / a0,
      -(1 + cw) / a0,
      (1 + cw) / 2 / a0,
      -2 * cw / a0,
      (1 - al) / a0,
    );
  }

  factory _Biquad.pasoBajo(double fc, int fs) {
    final w = 2 * math.pi * fc / fs;
    final al = math.sin(w) / (2 * math.sqrt1_2);
    final cw = math.cos(w);
    final a0 = 1 + al;
    return _Biquad(
      (1 - cw) / 2 / a0,
      (1 - cw) / a0,
      (1 - cw) / 2 / a0,
      -2 * cw / a0,
      (1 - al) / a0,
    );
  }

  double paso(double x) {
    final y = b0 * x + b1 * _x1 + b2 * _x2 - a1 * _y1 - a2 * _y2;
    _x2 = _x1;
    _x1 = x;
    _y2 = _y1;
    _y1 = y;
    return y;
  }
}

class MonitorEnVivo {
  final int fs;

  late final Float64List _anillo;
  int _escritas = 0;

  late final _Biquad _hp1, _hp2, _lp1, _lp2;
  late final int _muestrasBloque;
  double _sumaBloque = 0;
  int _nBloque = 0;
  final List<double> _bloquesDb = [];
  static const int _maxBloques = 150;

  final List<_Ventana> _historial = [];
  static const int _maxHistorial = 6;

  TipoAviso _candidato = TipoAviso.escuchando;
  int _racha = 0;
  AvisoEnVivo _actual = AvisoEnVivo.escuchando;

  late final int _tamFft;
  late final Float64List _hann;
  late final double _techo;
  late final List<double> _bordes;

  MonitorEnVivo(this.fs) {
    _anillo = Float64List(fs * 3);
    _hp1 = _Biquad.pasoAlto(150, fs);
    _hp2 = _Biquad.pasoAlto(150, fs);
    final fcBajo = math.min(4000.0, fs / 2 * 0.9);
    _lp1 = _Biquad.pasoBajo(fcBajo, fs);
    _lp2 = _Biquad.pasoBajo(fcBajo, fs);
    _muestrasBloque = (fs * 0.02).round();
    _tamFft = fs >= 32000 ? 4096 : 2048;
    _hann = Float64List(_tamFft);
    for (int i = 0; i < _tamFft; i++) {
      _hann[i] = 0.5 - 0.5 * math.cos(2 * math.pi * i / (_tamFft - 1));
    }
    _techo = math.min(8000.0, fs / 2 * 0.95);
    _bordes = [
      100,
      150,
      220,
      330,
      500,
      750,
      1100,
      1600,
      2400,
      3500,
      5000,
      _techo,
    ].where((b) => b <= _techo).map((b) => b.toDouble()).toList();
  }

  AvisoEnVivo get aviso => _actual;

  double get segundos => _escritas / fs;

  void reiniciar() {
    _escritas = 0;
    _bloquesDb.clear();
    _historial.clear();
    _sumaBloque = 0;
    _nBloque = 0;
    _candidato = TipoAviso.escuchando;
    _racha = 0;
    _actual = AvisoEnVivo.escuchando;
  }

  void agregar(Uint8List bloque) {
    final n = bloque.lengthInBytes ~/ 2;
    final d = ByteData.sublistView(bloque);
    for (int i = 0; i < n; i++) {
      final x = d.getInt16(i * 2, Endian.little) / 32768.0;
      _anillo[_escritas % _anillo.length] = x;
      _escritas++;
      final y = _lp2.paso(_lp1.paso(_hp2.paso(_hp1.paso(x))));
      _sumaBloque += y * y;
      if (++_nBloque >= _muestrasBloque) {
        _bloquesDb.add(
          10 * math.log(_sumaBloque / _nBloque + 1e-20) / math.ln10,
        );
        if (_bloquesDb.length > _maxBloques) _bloquesDb.removeAt(0);
        _sumaBloque = 0;
        _nBloque = 0;
      }
    }
  }

  AvisoEnVivo evaluar() {
    if (_escritas < fs) return _actual;
    final v = _medirVentana();
    _historial.add(v);
    if (_historial.length > _maxHistorial) _historial.removeAt(0);

    final propuesto = _decidir(v);
    if (propuesto == _candidato) {
      _racha++;
    } else {
      _candidato = propuesto;
      _racha = 1;
    }
    if (_racha >= 2 || _actual.tipo == TipoAviso.escuchando) {
      _actual = AvisoEnVivo.de(_candidato);
    }
    return _actual;
  }

  Float64List _ultimoSegundo() {
    final out = Float64List(fs);
    final inicio = _escritas - fs;
    for (int i = 0; i < fs; i++) {
      out[i] = _anillo[(inicio + i) % _anillo.length];
    }
    return out;
  }

  _Ventana _medirVentana() {
    final x = _ultimoSegundo();
    double suma = 0;
    int recortes = 0;
    for (final m in x) {
      suma += m * m;
      if (m.abs() >= 0.985) recortes++;
    }
    final rms = math.sqrt(suma / x.length);
    final nivelDb = 20 * math.log(rms + 1e-12) / math.ln10;

    final mitad = _tamFft ~/ 2;
    final p = Float64List(mitad + 1);
    final re = Float64List(_tamFft);
    final im = Float64List(_tamFft);
    int tramas = 0;
    for (int a = 0; a + _tamFft <= x.length; a += mitad) {
      for (int i = 0; i < _tamFft; i++) {
        re[i] = x[a + i] * _hann[i];
        im[i] = 0;
      }
      _fft(re, im);
      for (int k = 0; k <= mitad; k++) {
        p[k] += re[k] * re[k] + im[k] * im[k];
      }
      tramas++;
    }
    final res = fs / _tamFft;
    final amp = Float64List(mitad + 1);
    for (int k = 0; k <= mitad; k++) {
      amp[k] = math.sqrt(p[k] / math.max(1, tramas));
    }

    double energia(double desde, double hasta) {
      final k0 = math.max(1, (desde / res).floor());
      final k1 = math.min(mitad, (hasta / res).floor());
      double e = 0;
      for (int k = k0; k <= k1; k++) {
        e += amp[k] * amp[k];
      }
      return e;
    }

    final eTotal = energia(1, fs / 2);
    final vientoPct = eTotal > 0 ? 100 * energia(1, 60) / eTotal : 0.0;

    final perfil = <double>[];
    for (int b = 0; b < _bordes.length - 1; b++) {
      perfil.add(
        10 * math.log(energia(_bordes[b], _bordes[b + 1]) + 1e-20) / math.ln10,
      );
    }

    final lineas = _lineasTonales(amp, res, 40, math.min(4000, _techo), 6);
    final armonicos = _armonicos(lineas, res);

    final eUtil = energia(60, fs / 2);
    _Linea? fuerte;
    for (final l in lineas) {
      if (l.hz >= 60 && (fuerte == null || l.amp > fuerte.amp)) fuerte = l;
    }
    final tonoPct = fuerte != null && eUtil > 0
        ? 100 * energia(fuerte.hz - 3 * res, fuerte.hz + 3 * res) / eUtil
        : 0.0;

    double sLog = 0, sLin = 0, num = 0, den = 0;
    int n = 0;
    for (
      int k = math.max(1, (150 / res).floor());
      k <= math.min(mitad, (_techo / res).floor());
      k++
    ) {
      final pk = amp[k] * amp[k] + 1e-20;
      sLog += math.log(pk);
      sLin += pk;
      n++;
    }
    for (
      int k = math.max(1, (60 / res).floor());
      k <= math.min(mitad, (_techo / res).floor());
      k++
    ) {
      final pk = amp[k] * amp[k];
      num += k * res * pk;
      den += pk;
    }

    return _Ventana(
      nivelDb: nivelDb,
      recortePct: 100 * recortes / x.length,
      vientoPct: vientoPct,
      perfil: perfil,
      lineas: lineas,
      armonicos: armonicos,
      tonoPct: tonoPct,
      planitud: n > 0 ? math.exp(sLog / n) / (sLin / n) : 0,
      centroideHz: den > 0 ? num / den : 0,
    );
  }

  List<_Linea> _lineasTonales(
    Float64List a,
    double res,
    double desde,
    double hasta,
    double promMin,
  ) {
    final kDesde = math.max(2, (desde / res).ceil());
    final kHasta = math.min(a.length - 3, (hasta / res).floor());
    final ancho = math.max(12, (25 / res).round());
    final out = <_Linea>[];
    for (int k = kDesde; k <= kHasta; k++) {
      if (!(a[k] > a[k - 1] && a[k] >= a[k + 1])) continue;
      final vecinos = <double>[];
      for (int j = k - ancho; j <= k + ancho; j++) {
        if (j < 1 || j >= a.length || (j - k).abs() <= 2) continue;
        vecinos.add(a[j]);
      }
      final med = math.max(_mediana(vecinos), a[k] * 1e-6);
      final prom = 20 * math.log(a[k] / med) / math.ln10;
      if (prom >= promMin) out.add(_Linea(k * res, prom, a[k]));
    }
    out.sort((x, y) => y.promDb.compareTo(x.promDb));
    return out;
  }

  int _armonicos(List<_Linea> todas, double res) {
    if (todas.isEmpty) return 0;
    final maxAmp = todas.map((l) => l.amp).reduce(math.max);
    final lineas = todas.where((l) => l.amp >= maxAmp * 0.003).toList();
    final candidatos = lineas
        .where((l) => l.hz >= 40 && l.hz <= 500)
        .take(12)
        .toList();
    int mejor = 0;
    for (final c in candidatos) {
      int cuenta = 0;
      for (int h = 1; h <= 10; h++) {
        final obj = h * c.hz;
        final tol = math.max(1.6 * res, obj * 0.02);
        if (lineas.any((l) => (l.hz - obj).abs() <= tol)) cuenta++;
      }
      mejor = math.max(mejor, cuenta);
    }
    return mejor;
  }

  TipoAviso _decidir(_Ventana v) {
    final h = _historial;
    final res = fs / _tamFft;
    final tolLinea = 3 * res;

    if (v.recortePct >= 0.3) return TipoAviso.saturado;
    if (v.nivelDb <= -50) return TipoAviso.silencio;
    if (v.nivelDb <= -42 && v.vientoPct < 70) return TipoAviso.lejos;

    final perfilMed = List.generate(
      v.perfil.length,
      (i) => _mediana(h.map((w) => w.perfil[i]).toList()),
    );
    final desviacion = _mediana(
      h
          .map(
            (w) =>
                List.generate(
                  w.perfil.length,
                  (i) => (w.perfil[i] - perfilMed[i]).abs(),
                ).fold<double>(0, (s, d) => s + d) /
                math.max(1, w.perfil.length),
          )
          .toList(),
    );

    final fuertes = h
        .map(
          (w) =>
              w.lineas.where((l) => l.promDb >= 10).map((l) => l.hz).toList(),
        )
        .toList();
    final similitudes = <double>[];
    for (int i = 1; i < fuertes.length; i++) {
      final a = fuertes[i - 1], b = fuertes[i];
      if (a.isEmpty && b.isEmpty) continue;
      final comun = a
          .where(
            (f) => b.any((g) => (f - g).abs() <= math.max(tolLinea, f * 0.02)),
          )
          .length;
      similitudes.add(comun / math.max(a.length, b.length));
    }
    final similitud = similitudes.isEmpty ? 1.0 : _mediana(similitudes);
    final lineasPorVentana = _mediana(
      fuertes.map((f) => f.length.toDouble()).toList(),
    );

    double estabilidad = 0;
    final principales = v.lineas.take(8).toList();
    if (principales.isNotEmpty && h.length > 1) {
      double s = 0;
      for (final l in principales) {
        final presentes = h
            .where(
              (w) => w.lineas.any(
                (x) => (x.hz - l.hz).abs() <= math.max(2.5 * res, l.hz * 0.02),
              ),
            )
            .length;
        s += presentes / h.length;
      }
      estabilidad = s / principales.length;
    }
    final armonicos = _mediana(
      h.map((w) => w.armonicos.toDouble()).toList(),
    ).round();

    final b = _bloquesDb;
    double pausasPct = 0, silencioPct = 0, rangoDb = 0, concentracion = 0;
    if (b.length >= 25) {
      final med = _mediana(b);
      final p95 = _percentil(b, 95);
      pausasPct = 100 * b.where((x) => x < med - 12).length / b.length;
      silencioPct = 100 * b.where((x) => x < p95 - 20).length / b.length;
      rangoDb = p95 - _percentil(b, 5);
      final e = b.map((x) => math.pow(10, x / 10).toDouble()).toList()
        ..sort((x, y) => y.compareTo(x));
      final top = math.max(1, (e.length * 0.1).round());
      final total = e.fold<double>(0, (s, x) => s + x);
      concentracion = total > 0
          ? 100 * e.take(top).fold<double>(0, (s, x) => s + x) / total
          : 0;
    }

    bool contaminada(_Ventana w) {
      if (h.length < 4) return false;
      final subidas = List.generate(w.perfil.length, (i) {
        final tranquilo = _percentil(h.map((x) => x.perfil[i]).toList(), 30);
        return math.max(0.0, w.perfil[i] - tranquilo);
      })..sort((x, y) => y.compareTo(x));
      return subidas.take(3).fold<double>(0, (s, x) => s + x) / 3 > 4.5;
    }

    TipoAviso? tipo;
    final ventoso = v.vientoPct >= 60;
    if (!ventoso && v.tonoPct >= 55 && v.planitud < 0.05 && armonicos < 2) {
      tipo = TipoAviso.noVentilador;
    } else if (concentracion >= 65 && silencioPct >= 40) {
      tipo = TipoAviso.ruidoFondo;
    } else if ((pausasPct >= 12 || silencioPct >= 15) && rangoDb >= 20) {
      tipo = TipoAviso.voces;
    } else if (h.length >= 3 &&
        ((lineasPorVentana >= 8 && (desviacion >= 1 || rangoDb >= 8)) ||
            (similitud < 0.5 && lineasPorVentana >= 4 && desviacion >= 1.5))) {
      tipo = TipoAviso.musica;
    } else if (!ventoso &&
        v.planitud >= 0.35 &&
        v.centroideHz >= 3500 &&
        armonicos < 3) {
      tipo = TipoAviso.noVentilador;
    } else if (armonicos < 3 && v.vientoPct >= 70) {
      tipo = TipoAviso.viento;
    }

    double pts = 50;
    if (armonicos >= 3 && estabilidad >= 0.55) {
      pts += 28;
    } else if (armonicos >= 2 ||
        (principales.isNotEmpty && estabilidad >= 0.6)) {
      pts += 12;
    }
    if (desviacion <= 1.5) {
      pts += 14;
    } else if (desviacion <= 2.5) {
      pts += 6;
    } else if (desviacion > 4) {
      pts -= 12;
    }
    if (pausasPct <= 2) {
      pts += 6;
    } else if (pausasPct >= 10) {
      pts -= 15;
    }
    if (rangoDb <= 8) {
      pts += 6;
    } else if (rangoDb >= 18) {
      pts -= 8;
    }
    if (v.centroideHz >= 100 && v.centroideHz <= 2500) {
      pts += 6;
    } else if (v.centroideHz > 4000) {
      pts -= 12;
    }
    if (lineasPorVentana >= 8) pts -= 20;
    if (similitud < 0.5 && lineasPorVentana >= 3) {
      pts -= 15;
    } else if (similitud >= 0.7 && lineasPorVentana >= 1) {
      pts += 6;
    }

    if (tipo != null) return tipo;

    if (v.vientoPct >= 85 || (v.vientoPct >= 65 && pts < 60)) {
      return TipoAviso.viento;
    }

    final ultimas = h.length >= 2 ? h.sublist(h.length - 2) : h;
    if (ultimas.where(contaminada).length >= 2) return TipoAviso.ruidoFondo;

    if (h.length >= 3) {
      final nivel = _mediana(h.map((w) => w.nivelDb).toList());
      final plan = _mediana(h.map((w) => w.planitud).toList());
      final tonos =
          armonicos >= 2 || (principales.isNotEmpty && estabilidad >= 0.6);
      final prueba = nivel >= -32 || plan < 0.12 || (tonos && plan < 0.35);
      if (!prueba) return TipoAviso.noVentilador;
    }

    if (h.length >= 3 && pts < 40) {
      final vientoMed = _mediana(h.map((w) => w.vientoPct).toList());
      return vientoMed >= 50 ? TipoAviso.viento : TipoAviso.noVentilador;
    }
    if (h.length >= 3 && pts >= 60) return TipoAviso.bien;
    return TipoAviso.escuchando;
  }

  static double _mediana(List<double> v) {
    if (v.isEmpty) return 0;
    final s = [...v]..sort();
    final m = s.length ~/ 2;
    return s.length.isOdd ? s[m] : (s[m - 1] + s[m]) / 2;
  }

  static double _percentil(List<double> v, double p) {
    if (v.isEmpty) return 0;
    final s = [...v]..sort();
    final pos = (p / 100) * (s.length - 1);
    final i = pos.floor();
    final f = pos - i;
    return i + 1 < s.length ? s[i] * (1 - f) + s[i + 1] * f : s[i];
  }

  static void _fft(Float64List re, Float64List im) {
    final n = re.length;
    for (int i = 1, j = 0; i < n; i++) {
      int bit = n >> 1;
      for (; (j & bit) != 0; bit >>= 1) {
        j ^= bit;
      }
      j ^= bit;
      if (i < j) {
        final tr = re[i];
        re[i] = re[j];
        re[j] = tr;
        final ti = im[i];
        im[i] = im[j];
        im[j] = ti;
      }
    }
    for (int len = 2; len <= n; len <<= 1) {
      final ang = -2 * math.pi / len;
      final wr = math.cos(ang), wi = math.sin(ang);
      for (int i = 0; i < n; i += len) {
        double cr = 1, ci = 0;
        for (int k = 0; k < len ~/ 2; k++) {
          final a = i + k, b = a + len ~/ 2;
          final xr = re[b] * cr - im[b] * ci;
          final xi = re[b] * ci + im[b] * cr;
          re[b] = re[a] - xr;
          im[b] = im[a] - xi;
          re[a] += xr;
          im[a] += xi;
          final t = cr * wr - ci * wi;
          ci = cr * wi + ci * wr;
          cr = t;
        }
      }
    }
  }
}

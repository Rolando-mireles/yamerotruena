import 'dart:convert';

class ContextoVentilador {
  final String ventiladorId;

  final String nombre;

  final String? tipo;

  final int? edadAnios;

  final int? horasPorDia;

  final DateTime? ultimoMantenimiento;

  final String? velocidad;

  final int? numAspas;

  final List<String> sintomas;

  final String? ruidoDesde;

  final Map<String, dynamic>? basal;

  const ContextoVentilador({
    this.ventiladorId = 'ventilador-1',
    this.nombre = 'Mi ventilador',
    this.tipo,
    this.edadAnios,
    this.horasPorDia,
    this.ultimoMantenimiento,
    this.velocidad,
    this.numAspas,
    this.sintomas = const [],
    this.ruidoDesde,
    this.basal,
  });

  factory ContextoVentilador.vacio({String ventiladorId = 'ventilador-1', String nombre = 'Mi ventilador'}) {
    return ContextoVentilador(ventiladorId: ventiladorId, nombre: nombre);
  }

  int? get ultimoMantenimientoDias {
    final fecha = ultimoMantenimiento;
    if (fecha == null) return null;
    final dias = DateTime.now().difference(fecha).inDays;
    return dias < 0 ? 0 : dias;
  }

  static String etiquetaRuidoDesde(String? valor) {
    switch (valor) {
      case 'hoy':
        return 'Hoy';
      case 'dias':
        return 'Hace unos días';
      case 'semanas':
        return 'Hace semanas';
      default:
        return 'No indicado';
    }
  }

  static String etiquetaSintoma(String valor) {
    switch (valor) {
      case 'vibracion':
        return 'Vibración';
      case 'ruido al arrancar':
        return 'Ruido al arrancar';
      case 'olor':
        return 'Olor extraño';
      case 'se calienta':
        return 'Se calienta';
      case 'pierde velocidad':
        return 'Pierde velocidad';
      case 'ninguno':
        return 'Ninguno';
      default:
        return valor;
    }
  }

  ContextoVentilador copyWith({
    String? ventiladorId,
    String? nombre,
    String? tipo,
    int? edadAnios,
    int? horasPorDia,
    DateTime? ultimoMantenimiento,
    String? velocidad,
    int? numAspas,
    List<String>? sintomas,
    String? ruidoDesde,
    Map<String, dynamic>? basal,
  }) {
    return ContextoVentilador(
      ventiladorId: ventiladorId ?? this.ventiladorId,
      nombre: nombre ?? this.nombre,
      tipo: tipo ?? this.tipo,
      edadAnios: edadAnios ?? this.edadAnios,
      horasPorDia: horasPorDia ?? this.horasPorDia,
      ultimoMantenimiento: ultimoMantenimiento ?? this.ultimoMantenimiento,
      velocidad: velocidad ?? this.velocidad,
      numAspas: numAspas ?? this.numAspas,
      sintomas: sintomas ?? this.sintomas,
      ruidoDesde: ruidoDesde ?? this.ruidoDesde,
      basal: basal ?? this.basal,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'ventiladorId': ventiladorId,
      'nombre': nombre,
      'tipo': tipo,
      'edadAnios': edadAnios,
      'horasPorDia': horasPorDia,
      'ultimoMantenimiento':
          ultimoMantenimiento?.toIso8601String(),
      'ultimoMantenimientoDias': ultimoMantenimientoDias,
      'velocidad': velocidad,
      'numAspas': numAspas,
      'sintomas': sintomas,
      'ruidoDesde': ruidoDesde,
      'basal': basal,
    };
  }

  Map<String, dynamic> toJsonBackend() {
    return {
      'tipo': tipo,
      'edadAnios': edadAnios,
      'horasPorDia': horasPorDia,
      'velocidad': velocidad,
      'numAspas': numAspas,
      'ultimoMantenimientoDias': ultimoMantenimientoDias,
      'sintomas': sintomas,
      'basal': basal,
    };
  }

  String toJsonBackendString() => jsonEncode(toJsonBackend());

  factory ContextoVentilador.fromJson(Map<String, dynamic> json) {
    DateTime? ultimo;
    final rawUltimo = json['ultimoMantenimiento'];
    if (rawUltimo is String && rawUltimo.isNotEmpty) {
      ultimo = DateTime.tryParse(rawUltimo);
    }
    ultimo ??= (json['ultimoMantenimientoDias'] is num)
        ? DateTime.now().subtract(
            Duration(days: (json['ultimoMantenimientoDias'] as num).toInt()))
        : null;

    final sintomasRaw = json['sintomas'];
    final List<String> sintomas = sintomasRaw is List
        ? sintomasRaw.map((s) => s.toString()).toList()
        : const [];

    return ContextoVentilador(
      ventiladorId: json['ventiladorId']?.toString() ?? 'ventilador-1',
      nombre: json['nombre']?.toString() ?? 'Mi ventilador',
      tipo: json['tipo']?.toString(),
      edadAnios: (json['edadAnios'] as num?)?.toInt(),
      horasPorDia: (json['horasPorDia'] as num?)?.toInt(),
      ultimoMantenimiento: ultimo,
      velocidad: json['velocidad']?.toString(),
      numAspas: (json['numAspas'] as num?)?.toInt(),
      sintomas: sintomas,
      ruidoDesde: json['ruidoDesde']?.toString(),
      basal: json['basal'] is Map<String, dynamic>
          ? json['basal'] as Map<String, dynamic>
          : (json['basal'] is Map
              ? Map<String, dynamic>.from(json['basal'] as Map)
              : null),
    );
  }
}

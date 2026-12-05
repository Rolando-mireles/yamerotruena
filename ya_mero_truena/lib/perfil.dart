import 'package:flutter/cupertino.dart';

import 'avatar.dart';
import 'pantallas/inicio_sesion/inicio_sesion.dart';
import 'pantallas_perfil.dart';
import 'servicio_historial.dart';
import 'servicio_sesion.dart';
import 'tema/componentes.dart';
import 'tema/tema.dart';

class PerfilScreen extends StatefulWidget {
  const PerfilScreen({super.key});

  @override
  State<PerfilScreen> createState() => _PerfilScreenState();
}

class _PerfilScreenState extends State<PerfilScreen> {
  int _analisis = 0;
  int _fallas = 0;
  int _ventiladores = 0;

  @override
  void initState() {
    super.initState();
    _cargar();
    ServicioHistorial.cambios.addListener(_cargar);
  }

  @override
  void dispose() {
    ServicioHistorial.cambios.removeListener(_cargar);
    super.dispose();
  }

  Future<void> _cargar() async {
    final h = await ServicioHistorial.cargarHistorial();
    final v = await ServicioHistorial.listarVentiladores();
    if (!mounted) return;
    setState(() {
      _analisis = h.length;
      _fallas = h.where((r) => EstadoVisual.esFalla(r['estado']?.toString())).length;
      _ventiladores = v.length;
    });
  }

  void _abrir(Widget pantalla) =>
      Navigator.push(context, CupertinoPageRoute(builder: (_) => pantalla));

  Future<void> _cerrarSesion() async {
    final ok = await confirmar(
      context,
      titulo: '¿Cerrar sesión?',
      mensaje: 'Podrás volver a entrar con tu correo cuando quieras.',
      textoConfirmar: 'Cerrar sesión',
      destructivo: true,
    );
    if (!ok) return;
    await ServicioSesion.cerrarSesion();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      CupertinoPageRoute(builder: (_) => const InicioSesion()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColores.de(context);
    return ValueListenableBuilder<Usuario?>(
      valueListenable: ServicioSesion.usuario,
      builder: (context, u, _) => PaginaIOS(
        titulo: 'Perfil',
        esPestana: true,
        hijos: [
          Tarjeta(
            onTap: () => _abrir(const EditarPerfilScreen()),
            child: Row(
              children: [
                const AvatarUsuario(tamano: 60),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        u?.nombre ?? 'Invitado',
                        style: TextStyle(
                          color: c.texto,
                          fontSize: 19,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.4,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        u?.correo ?? '',
                        style: TextStyle(color: c.textoSecundario, fontSize: 14),
                      ),
                    ],
                  ),
                ),
                Icon(CupertinoIcons.chevron_forward,
                    size: 17, color: c.textoTerciario),
              ],
            ),
          ),

          Tarjeta(
            padding: const EdgeInsets.symmetric(vertical: 16),
            margen: const EdgeInsets.only(bottom: 24),
            child: Row(
              children: [
                _Dato(numero: _analisis, texto: 'Análisis'),
                _divisor(c),
                _Dato(numero: _fallas, texto: 'Con falla', color: _fallas > 0 ? c.advertencia : null),
                _divisor(c),
                _Dato(numero: _ventiladores, texto: 'Ventiladores'),
              ],
            ),
          ),

          GrupoLista(
            hijos: [
              FilaLista(
                icono: CupertinoIcons.bell_fill,
                colorIcono: const Color(0xFFFF3B30),
                titulo: 'Avisos',
                onTap: () => _abrir(const NotificacionesScreen()),
              ),
              FilaLista(
                icono: CupertinoIcons.gear_alt_fill,
                colorIcono: const Color(0xFF8E8E93),
                titulo: 'Configuración',
                onTap: () => _abrir(const ConfiguracionScreen()),
              ),
            ],
          ),
          GrupoLista(
            hijos: [
              FilaLista(
                icono: CupertinoIcons.question,
                colorIcono: const Color(0xFF007AFF),
                titulo: 'Ayuda',
                onTap: () => _abrir(const AyudaScreen()),
              ),
              FilaLista(
                icono: CupertinoIcons.info,
                colorIcono: c.acento,
                titulo: 'Acerca de YaMeroTruena',
                onTap: () => _abrir(const AcercaDeScreen()),
              ),
            ],
          ),
          GrupoLista(
            hijos: [
              FilaLista(
                icono: CupertinoIcons.square_arrow_right,
                titulo: 'Cerrar sesión',
                destructivo: true,
                mostrarFlecha: false,
                onTap: _cerrarSesion,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _divisor(AppColores c) =>
      Container(width: 0.5, height: 36, color: c.separador);
}

class _Dato extends StatelessWidget {
  final int numero;
  final String texto;
  final Color? color;
  const _Dato({required this.numero, required this.texto, this.color});

  @override
  Widget build(BuildContext context) {
    final c = AppColores.de(context);
    return Expanded(
      child: Column(
        children: [
          Text(
            '$numero',
            style: TextStyle(
              color: color ?? c.texto,
              fontSize: 24,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 2),
          Text(texto, style: TextStyle(color: c.textoSecundario, fontSize: 13)),
        ],
      ),
    );
  }
}

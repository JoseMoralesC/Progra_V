import 'package:flutter/material.dart';

import 'login.dart';
import 'plantilla_movil.dart';
import 'sesion.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const NuevoAvatarApp());
}

class NuevoAvatarApp extends StatefulWidget {
  const NuevoAvatarApp({super.key});

  @override
  State<NuevoAvatarApp> createState() => _NuevoAvatarAppState();
}

class _NuevoAvatarAppState extends State<NuevoAvatarApp> {
  late final Sesion _sesion;

  @override
  void initState() {
    super.initState();
    _sesion = Sesion()..addListener(_actualizar);
    _sesion.restaurar();
  }

  void _actualizar() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _sesion.removeListener(_actualizar);
    _sesion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Nuevo Avatar',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF285AC5)),
          useMaterial3: true),
      home: _sesion.cargando
          ? const Scaffold(body: Center(child: CircularProgressIndicator()))
          : _sesion.activa
              ? PlantillaMovil(sesion: _sesion)
              : Login(sesion: _sesion),
    );
  }
}

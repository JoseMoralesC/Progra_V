import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:nuevo_avatar_movil/features/prematricula/presentation/prematricula.dart';
import 'package:nuevo_avatar_movil/core/sesion/sesion.dart';

class _SesionPrueba extends Sesion {
  bool correoConfirmado = true;
  bool? notificarSolicitado;
  int registros = 0;
  int periodoRecibido = 0;
  int cursoRecibido = 0;
  String? error;

  @override
  Future<http.Response> enviarConSesion(
    String ruta, {
    Map<String, dynamic>? cambios,
    bool crear = false,
    bool resultadoIncierto = false,
    Map<String, String>? parametros,
    String errorConexion = '',
  }) async {
    if (ruta.endsWith('/opciones')) {
      return http.Response(jsonEncode(await opcionesPrematricula()), 200,
          headers: {'content-type': 'application/json; charset=utf-8'});
    }
    if (!crear) {
      return http.Response(jsonEncode(await obtenerPrematriculas()), 200,
          headers: {'content-type': 'application/json; charset=utf-8'});
    }
    final resultado = await crearPrematricula(
      carrera: cambios!['carreraId'] as int,
      curso: (cambios['cursos'] as List).single as int,
      periodo: cambios['periodoId'] as int,
      observaciones: cambios['observaciones'] as String? ?? '',
      notificar: parametros?['notificar'] == 'true',
    );
    return http.Response(
      jsonEncode({'id': resultado.id}),
      201,
      headers: {'x-notificacion': resultado.correoEnviado ? 'ENVIADA' : ''},
    );
  }

  Future<Map<String, dynamic>> opcionesPrematricula() async => {
    'carreras': [
      {'id': 1, 'nombre': 'Informática'},
    ],
    'periodos': [
      {'id': 2, 'fechaInicio': '2027-03-01'},
    ],
    'cursos': [
      {'id': 5, 'carreraId': 1, 'nombre': 'Programación'},
      {'id': 6, 'carreraId': 1, 'nombre': 'Curso inscrito'},
      {'id': 7, 'carreraId': 8, 'nombre': 'Otra carrera'},
    ],
  };

  Future<List<dynamic>> obtenerPrematriculas() async => [
    {
      'periodoId': 2,
      'cursos': [6],
    },
  ];

  Future<({int id, bool correoEnviado})> crearPrematricula({
    required int carrera,
    required int curso,
    required int periodo,
    required String observaciones,
    required bool notificar,
  }) async {
    registros++;
    cursoRecibido = curso;
    periodoRecibido = periodo;
    notificarSolicitado = notificar;
    if (error != null) throw ErrorSesion(error!);
    return (id: 25, correoEnviado: correoConfirmado);
  }
}

Future<void> abrir(WidgetTester t, Sesion sesion) async {
  await t.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            child: const Text('Inicio'),
            onPressed: () async {
              final resultado = await Navigator.of(context).push<String>(
                MaterialPageRoute(
                  builder: (_) => PrematriculaPage(sesion: sesion),
                ),
              );
              if (context.mounted && resultado != null) {
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(SnackBar(content: Text(resultado)));
              }
            },
          ),
        ),
      ),
    ),
  );
  await t.tap(find.text('Inicio'));
  await t.pumpAndSettle();
}

Future<void> seleccionar(WidgetTester t, int indice, String opcion) async {
  await t.tap(find.byType(DropdownButtonFormField<int>).at(indice));
  await t.pumpAndSettle();
  if (indice == 2) {
    expect(find.text('Curso inscrito'), findsNothing);
    expect(find.text('Otra carrera'), findsNothing);
  }
  await t.tap(find.text(opcion).last);
  await t.pumpAndSettle();
}

Future<void> completar(WidgetTester t) async {
  await seleccionar(t, 0, 'Informática');
  await seleccionar(t, 1, 'Período 2 · 2027-03-01');
  await seleccionar(t, 2, 'Programación');
}

Future<void> confirmar(WidgetTester t, String accion) async {
  await t.tap(find.text('Registrar prematrícula'));
  await t.pumpAndSettle();
  await t.tap(find.text(accion));
  await t.pumpAndSettle();
}

void main() {
  testWidgets(
    'cancelar conserva la selección; confirmar registra una vez sin correo',
    (t) async {
      final sesion = _SesionPrueba();
      await abrir(t, sesion);
      await completar(t);
      await confirmar(t, 'Cancelar');
      expect(sesion.registros, 0);
      await confirmar(t, 'Confirmar');
      expect(sesion.registros, 1);
      expect(sesion.cursoRecibido, 5);
      expect(sesion.periodoRecibido, 2);
      expect(sesion.notificarSolicitado, false);
      expect(find.text('Prematrícula #25 registrada.'), findsOneWidget);
    },
  );

  for (final enviado in [true, false]) {
    testWidgets(
      'el resultado distingue el envío de correo confirmado: $enviado',
      (t) async {
        final sesion = _SesionPrueba()..correoConfirmado = enviado;
        await abrir(t, sesion);
        await completar(t);
        await t.tap(find.text('Recibir confirmación por correo'));
        await confirmar(t, 'Confirmar');
        expect(sesion.notificarSolicitado, true);
        expect(
          find.textContaining(
            enviado
                ? 'Se envió la confirmación'
                : 'No se pudo confirmar el envío',
          ),
          findsOneWidget,
        );
        expect(sesion.registros, 1);
      },
    );
  }

  testWidgets('muestra el rechazo del backend si la disponibilidad cambió', (
    t,
  ) async {
    final sesion = _SesionPrueba()..error = 'Ya existe una prematrícula.';
    await abrir(t, sesion);
    await completar(t);
    await confirmar(t, 'Confirmar');
    expect(find.text('Ya existe una prematrícula.'), findsOneWidget);
    expect(find.textContaining('#25 registrada'), findsNothing);
  });
}

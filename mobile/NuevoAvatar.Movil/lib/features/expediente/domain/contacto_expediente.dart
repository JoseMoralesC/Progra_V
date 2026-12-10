class ContactoExpediente {
  const ContactoExpediente({
    required this.telefonos,
    required this.provinciaId,
    required this.cantonId,
    required this.distritoId,
    required this.otrasSenas,
  });

  final List<String> telefonos;
  final int? provinciaId;
  final int? cantonId;
  final int? distritoId;
  final String otrasSenas;

  Map<String, dynamic> toJson() => {
        'telefonos': telefonos,
        'provinciaId': provinciaId,
        'cantonId': cantonId,
        'distritoId': distritoId,
        'otrasSenas': otrasSenas,
      };
}

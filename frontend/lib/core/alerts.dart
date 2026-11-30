import 'package:flutter/material.dart';

import 'theme.dart';

/// Alerta modal (card) para errores y avisos importantes.
///
/// Muestra un ícono de advertencia, el detalle del problema y un botón
/// [Aceptar]. Se usa en lugar del SnackBar cuando algo no se pudo completar.
void mostrarAlertaError(
  BuildContext context,
  String detalle, {
  String titulo = 'Atención',
}) {
  if (!context.mounted) return;
  showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shadowColor: AppColors.ink.withValues(alpha: .25),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      icon: const Icon(
        Icons.warning_amber_rounded,
        color: AppColors.amber,
        size: 44,
      ),
      title: Text(
        titulo,
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w700,
          color: AppColors.ink,
        ),
      ),
      content: Text(
        detalle,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 14, height: 1.4, color: AppColors.ink),
      ),
      actionsAlignment: MainAxisAlignment.center,
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: const Text('Aceptar'),
        ),
      ],
    ),
  );
}

/// Aviso breve de éxito en la parte inferior de la pantalla.
///
/// Flota sobre el contenido, se cierra solo y muestra un ícono de
/// confirmación junto al mensaje (por ejemplo: "Datos guardados con éxito").
void mostrarExito(BuildContext context, String mensaje) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.darkGreen,
        elevation: 6,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        duration: const Duration(seconds: 3),
        content: Row(
          children: [
            const Icon(
              Icons.check_circle_rounded,
              color: Colors.white,
              size: 22,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                mensaje,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  height: 1.3,
                ),
              ),
            ),
          ],
        ),
      ),
    );
}

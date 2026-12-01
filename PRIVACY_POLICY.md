# Política de privacidad — Que Palta
Versión 1.0 · Última actualización: 1 de diciembre de 2026

Que Palta es una aplicación independiente para acompañar a estudiantes ingresantes. No es una aplicación oficial ni afiliada a la Universidad Peruana de Ciencias Aplicadas (UPC), y no utiliza sus sistemas institucionales.

## Datos tratados
Al activar una cuenta en línea se procesan el correo electrónico (gestionado por Supabase Auth), nombre público, avatar, carrera o programa, biografía breve, preferencia voluntaria de mostrar el perfil, progreso de misiones, monedas, grupos, membresías y reportes de seguridad.

El diario emocional y las notas personales se guardan localmente en el dispositivo. No se envían a la base de datos ni se muestran a otros usuarios.

## Finalidades
Los datos de cuenta permiten iniciar sesión, sincronizar progreso, participar en grupos, validar misiones y gestionar reportes y bloqueos. No se utilizan para diagnosticar ni evaluar el rendimiento académico.

## Visibilidad
Los perfiles no son públicos por defecto. El usuario puede activar voluntariamente la visibilidad de nombre público, avatar, programa y biografía. El correo, contraseña y diario no son visibles a otros estudiantes.

## Proveedor y almacenamiento
Las funciones en línea pueden usar Supabase. El responsable de la aplicación debe configurar su proyecto, revisar las condiciones aplicables e informar su identidad, jurisdicción y contacto antes de habilitar registros públicos. Los datos locales permanecen en el dispositivo hasta que se borren los datos de la app o se desinstale.

## Conservación y eliminación
El usuario puede cerrar sesión, exportar datos locales y solicitar la eliminación de su cuenta en línea. Esta última función exige desplegar supabase/functions/delete-account con el secreto de servicio exclusivamente en el servidor.

## Seguridad
La aplicación utiliza HTTPS, políticas RLS, permisos administrativos separados y validación de QR en el servidor. La clave service_role nunca debe incluirse en el APK, repositorio público o app-config.js.

## Menores de edad
La aplicación está diseñada para estudiantes universitarios. Antes de publicarla ampliamente, el responsable debe fijar la edad mínima y revisar las obligaciones legales del país de distribución.

## Contacto pendiente antes de producción
El responsable debe añadir y publicar un correo válido de privacidad y soporte, así como completar la identidad legal del responsable de tratamiento. No se debe habilitar el registro público ni distribuir una versión de producción sin estos datos.

Esta política puede actualizarse cuando cambien funciones, proveedores o requisitos aplicables.
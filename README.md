# QUE PALTA 3.0 — Android

Aplicación independiente para acompañar a estudiantes ingresantes con misiones progresivas, exploración del campus, comunidad y bienestar personal. No es oficial ni está afiliada a UPC.

## Funciones
- Inicio con Vitocho, misiones recomendadas y progreso sin rankings.
- Diez misiones con categorías, dificultad, pasos, XP e insignias.
- Misiones QR: tokens aleatorios, caducidad y validación en servidor Supabase.
- Mapa basado en puntos del plano de accesibilidad de UPC Monterrico y enlaces al plano oficial y a indicaciones.
- Registro e inicio de sesión con Supabase Auth.
- Sincronización de perfil, XP, monedas y misiones completadas.
- Comunidad con grupos, perfiles públicos voluntarios, reportes y bloqueos.
- Avatar, niveles, insignias y preferencias de accesibilidad.
- Diario emocional privado y local.
- Recordatorios diarios con WorkManager.
- Panel de administración protegido por tabla de admins y RLS.
- Solicitud de eliminación de cuenta mediante Edge Function.
- WebViewAssetLoader, HTTPS, QR nativo y navegación externa restringida.

## Configuración de Supabase necesaria
El código está preparado para Supabase, pero el titular del proyecto debe crear su propio backend. No hay acceso automático a una cuenta externa.

1. Crear un proyecto Supabase.
2. Ejecutar en SQL Editor, en este orden, `supabase/migrations/20261201000000_quepalta.sql` y `supabase/migrations/20261201010000_quepalta_security_hardening.sql` (la segunda migración refuerza bloqueos, roles de grupo y límites de miembros).
3. Desplegar la función desde supabase/functions/delete-account.
4. Añadir SUPABASE_URL y la clave pública/anon en QuePalta_Android/app/src/main/assets/app-config.js. Nunca usar la clave service_role en Android.
5. Configurar autenticación y confirmación de correo. Añadir `SUPPORT_EMAIL` (correo real de soporte/privacidad) en `app-config.js`; mientras falte, el registro público queda bloqueado.
6. Registrar al administrador después de crear la cuenta:
   insert into public.admin_users(user_id) select id from auth.users where email = 'EMAIL_ADMIN';
7. Probar con varias cuentas el registro, sincronización, grupos, reportes, bloqueos, QR y borrado antes de aceptar usuarios.

## Compilaciones
La GitHub Action genera:
- Que-Palta-3.0-APK: APK debug instalable para pruebas Android.
- Que-Palta-3.0-AAB: Android App Bundle de release. Sin secretos de firma, el AAB queda sin firmar y no puede subirse a Play Console.

Para firmar release, añadir los GitHub Actions repository secrets:
- ANDROID_KEYSTORE_BASE64
- ANDROID_KEYSTORE_PASSWORD
- ANDROID_KEY_ALIAS
- ANDROID_KEY_PASSWORD

Nunca subir el keystore ni sus contraseñas al repositorio.

## Google Play y producción
El target API está configurado en 36. La publicación exige además firma release, ficha y declaraciones de Play Console, política de privacidad con contacto real, pruebas y revisión aplicables. Algunas cuentas personales nuevas deben completar una prueba cerrada antes de solicitar producción.

## Revisión previa
- Confirmar los puntos del plano con la administración del campus antes de colocar QR físicos.
- No hay login institucional UPC ni verificación de matrícula.
- El diario emocional nunca se sincroniza.
- Completar identidad y correo del responsable de privacidad antes de abrir el registro público.
- Realizar pruebas reales de seguridad, accesibilidad, recuperación, sincronización, QR, recordatorios y eliminación de cuenta.

Enlaces: repositorio https://github.com/Carhuamaca/QUEPALTA | Actions https://github.com/Carhuamaca/QUEPALTA/actions | Releases https://github.com/Carhuamaca/QUEPALTA/releases
Plano oficial: https://www.upc.edu.pe/nosotros/pilares-estrategicos/resultados/documentos/CAMPUS%20UPC%20MONTERRICO_MAPA%20ACCESIBILIDAD.pdf

## Versión web / PWA

La versión web vive en la carpeta web y reutiliza las pantallas y la lógica de Que Palta. Incluye diseño adaptable, modo local con almacenamiento del navegador, instalación como PWA, caché de inicio para uso sin conexión, lector QR mediante cámara en navegadores compatibles, generación de QR en el panel administrador y notificaciones del navegador mientras el sitio permanece abierto.

### Despliegue en Vercel
- Importar este repositorio desde GitHub en Vercel.
- Configurar Root Directory como web.
- Usar despliegue estático (sin comando de build ni instalación de dependencias; output directory .).
- El archivo web/app-config.js contiene valores públicos vacíos por defecto. Para habilitar cuentas, grupos y sincronización hay que desplegar las migraciones y Edge Function de Supabase indicadas arriba y rellenar la URL del proyecto, la clave anon/publishable y el correo de soporte.
- Nunca colocar service_role ni secretos de servidor en archivos públicos.

La cámara QR necesita HTTPS y permiso del usuario. Los recordatorios web dependen del permiso de notificaciones y solo se pueden programar mientras el sitio permanece abierto; Android conserva los recordatorios nativos.


### Configuración segura de Supabase en Vercel
La versión web obtiene su configuración pública en tiempo de ejecución desde `/api/config.js`. Configura en Vercel estas variables para Production (y Preview solo para pruebas):
- `SUPABASE_URL`: URL HTTPS del proyecto.
- `SUPABASE_ANON_KEY` o `SUPABASE_PUBLISHABLE_KEY`: clave pública anon/publishable. Es la única clave que puede llegar al navegador; RLS debe proteger cada tabla.
- `SUPPORT_EMAIL`: correo real de soporte y privacidad que se mostrará a los usuarios.

No crear variables públicas para `SUPABASE_SERVICE_ROLE_KEY`. La Edge Function de eliminación usa esa clave solo en el entorno seguro de Supabase.


### Registro público y correo de autenticación
El formulario de registro solo se habilita cuando `AUTH_EMAIL_READY=true` en Vercel. Antes de activarlo, configura un SMTP transaccional en Supabase Auth y ajusta **Authentication → URL Configuration**:
- Site URL: `https://que-palta.vercel.app`
- Redirect URL: `https://que-palta.vercel.app/**`

El SMTP predeterminado de Supabase es de desarrollo: solo entrega correos a direcciones autorizadas del equipo del proyecto. No es suficiente para cuentas de estudiantes. La lista de proveedores compatibles incluye Resend, AWS SES, Postmark, SendGrid y Brevo; usa uno con dominio remitente verificado.


### Validación de misiones
Cada misión registra su inicio en el servidor, exige evidencias por paso, respeta el tiempo estimado y requiere aprobar tres preguntas de cierre corregidas en Postgres. Las respuestas correctas se guardan en un esquema privado y no se envían al navegador. Las misiones QR también necesitan el código oficial de su estación. El registro público permanece pausado hasta configurar SMTP transaccional en Supabase.

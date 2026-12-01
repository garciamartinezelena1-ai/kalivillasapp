# KALI · app del equipo de Kali Villas

App para móvil (se instala como una aplicación) con fichajes, calendario de Bahay Kali, Bahay Lia y Casa de Elena,
limpiezas, trabajos del día, salarios y adelantos. Español y tagalog.

- **La web** está en GitHub Pages (gratis).
- **Los datos** están en Supabase (gratis). Cada persona entra con su nombre y un PIN de 6 cifras.
- **Privacidad real:** Eric solo ve lo suyo y Jovie solo ve lo suyo. Daniel y Elena ven todo. Lo garantiza la base de datos, no solo la pantalla.
- **Airbnb:** un trabajo programado de GitHub lee los calendarios cada hora y añade las reservas nuevas.
- **Traducción al tagalog:** una función de Supabase usa Claude para traducir lo que escriben Daniel y Elena.

## Pasos (una sola vez, unos 30-40 minutos)

### 1. GitHub
1. Crea un repositorio **nuevo** (por ejemplo `kali-equipo`). Puede ser público: no lleva ninguna contraseña ni dato de personas.
2. Descomprime el zip. En el repositorio pulsa **Add file → Upload files** y arrastra **el contenido** de la carpeta (no la carpeta entera). Pulsa **Commit changes**.
3. Los archivos que empiezan por punto se ocultan en algunos ordenadores. Para el Airbnb automático, crea a mano el archivo del trabajo programado: **Add file → Create new file**, y en el nombre escribe exactamente `.github/workflows/airbnb-sync.yml`. Pega dentro el contenido de `sync/airbnb-sync.yml` y pulsa **Commit changes**.
4. **No subas `supabase/seed_datos.sql`** (lleva salarios). Va en un archivo aparte, solo para pegarlo en Supabase.

### 2. Supabase
1. Entra en https://supabase.com y crea una cuenta. Pulsa **New project**, ponle de nombre `kali`, elige una contraseña para la base de datos (guárdala) y la región más cercana a Filipinas (**Southeast Asia (Singapore)**).
2. Cuando esté listo, ve a **Project Settings → API**. Anota dos cosas: **Project URL** y la clave **anon public**.

### 3. Crear la base de datos
En Supabase, **SQL Editor → New query**:
1. Pega todo el contenido de `supabase/schema.sql` y pulsa **Run**.
2. Pega todo el contenido de `seed_datos.sql` y pulsa **Run**. (Son los datos que ya tienes: personas, reservas, limpiezas, noviembre de Jovie. Este archivo **no se sube a GitHub**, porque lleva salarios.)

### 4. Crear los accesos de las 4 personas
1. **Authentication → Sign In / Providers → Email**: desactiva **Confirm email** y desactiva **Allow new users to sign up**. Guarda.
2. **Authentication → Users → Add user → Create new user**. Crea estos cuatro, marcando **Auto Confirm User**. La contraseña es el PIN de 6 cifras de cada persona (elígelo tú y díselo):

   | Correo | Contraseña |
   |---|---|
   | daniel@kalivillasph.com | 6 cifras |
   | elena@kalivillasph.com | 6 cifras |
   | eric@kalivillasph.com | 6 cifras |
   | jovie@kalivillasph.com | 6 cifras |

   Los correos son solo nombres internos: no se envía ningún mensaje.
3. En **SQL Editor** pega y ejecuta `supabase/link_users.sql`. Tiene que mostrar 4 filas al final.

Cada persona puede cambiar su PIN desde su perfil dentro de la app.

### 5. Conectar la web con Supabase
Abre `config.js` y pega la **Project URL** y la clave **anon public** del paso 2. Guarda y sube el cambio a GitHub.

### 6. Publicar en GitHub Pages
En el repositorio: **Settings → Pages → Build and deployment → Source: Deploy from a branch → Branch: main, carpeta / (root) → Save**.
En un minuto o dos tendrás una dirección tipo `https://TU-USUARIO.github.io/kali-equipo/`. Esa es la dirección que le das al equipo.

### 7. Traducción al tagalog (opcional pero recomendado)
1. Crea una clave en https://console.anthropic.com (API Keys). Lo que cuesta traducir notas cortas son céntimos al mes.
2. En Supabase: **Edge Functions → Deploy a new function → Via Editor**. Nómbrala `translate`, pega el contenido de `supabase/functions/translate/index.ts` y despliega.
3. En **Edge Functions → Secrets** añade `ANTHROPIC_API_KEY` con tu clave.
4. Si la traducción no funciona, la app guarda el texto igualmente y avisa «Guardado, pero sin traducción».

### 8. Reservas de Airbnb automáticas
En el repositorio: **Settings → Secrets and variables → Actions → New repository secret**. Crea cuatro:

| Nombre | Valor |
|---|---|
| `SUPABASE_URL` | la Project URL |
| `SUPABASE_SERVICE_KEY` | la clave **service_role** de Supabase (Project Settings → API). **Es secreta: no la pegues en ningún otro sitio.** |
| `ICAL_KALI` | el enlace iCal de Airbnb de Bahay Kali |
| `ICAL_LIA` | el enlace iCal de Airbnb de Bahay Lia |

Luego en la pestaña **Actions → Sincronizar Airbnb → Run workflow** para probarlo. Después se ejecuta solo cada hora.

### 9. Instalarla en el móvil
- **iPhone (Safari):** abre la dirección, pulsa **Compartir** y **Añadir a pantalla de inicio**.
- **Android (Chrome):** abre la dirección, menú de los tres puntos → **Instalar aplicación** (o **Añadir a pantalla de inicio**).

Queda con el icono de Kali Villas y se abre a pantalla completa como una app.

## Si algo falla
- **«Tu cuenta no está vinculada a una persona»:** falta ejecutar `supabase/link_users.sql`, o el correo no coincide.
- **No salen las personas en la primera pantalla:** revisa `config.js` (URL y clave) y que ejecutaste `schema.sql`.
- **PIN incorrecto:** el PIN es la contraseña que pusiste en Authentication → Users. Puedes cambiarla ahí.
- **Una persona nueva:** crea su acceso en Authentication → Users (correo `nombre@kalivillasph.com`), añádela en la app desde Equipo → Añadir (el nombre en minúsculas sin espacios será su identificador; si la creas desde la app, el identificador es automático, así que pídeme que te prepare la línea de `link_users.sql`).

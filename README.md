# Claude Usage para macOS

App de la barra de menus que muestra el uso de los limites de tu plan de Claude:

```
[logo de Claude] 56% 5h  40% 7d
```

Al pulsar se abre un panel con barras de progreso, el tiempo hasta el reinicio de cada ventana, los limites semanales por modelo (Sonnet / Opus) si tu plan los tiene y el uso extra si esta activado. Las barras cambian a naranja y rojo segun los umbrales de Ajustes.

Requiere macOS 13 (Ventura) o posterior. No tiene icono en el Dock: vive solo en la barra de menus.

Es la version para Mac de la extension de GNOME "Claude Usage" y usa la misma logica.

## Instalacion rapida

```bash
git clone https://github.com/jemarinero/claude-usage-macos.git
cd claude-usage-macos
swift run ClaudeUsageChecks   # pruebas de la logica
./scripts/build.sh
open build
```

Arrastra `Claude Usage.app` a Aplicaciones. Para actualizar: `git pull && ./scripts/build.sh`.

## Como obtiene los datos

No hay API publica documentada para esto. La app hace lo mismo que el comando `/usage` de Claude Code:

- Lee el token OAuth de Claude Code. En macOS, Claude Code lo guarda en el **Llavero** (servicio `Claude Code-credentials`). La app lo lee con `/usr/bin/security`, como el propio Claude Code, asi que macOS no pide la contrasena del llavero.
- Si no esta en el Llavero, prueba con `~/.claude/.credentials.json` (o `$CLAUDE_CONFIG_DIR/.credentials.json`). En Ajustes se puede indicar otro fichero.
- Llama a `GET https://api.anthropic.com/api/oauth/usage` con la cabecera `anthropic-beta: oauth-2025-04-20`.

Las credenciales se vuelven a leer en cada consulta: cuando Claude Code renueva el token, la app lo coge sola. La app no modifica ni renueva el token.

Requisito: Claude Code instalado y con sesion iniciada (`claude` en la Terminal y `/login`) con una cuenta de Pro o Max.

El endpoint es interno y puede cambiar sin aviso. El parser acepta el formato plano (`five_hour`, `seven_day`) y tambien un objeto o array `limits`.

### Condiciones de uso

Desde febrero de 2026 la pagina legal de Claude Code dice que los tokens OAuth de cuentas Free, Pro y Max no se pueden usar en otros productos o herramientas. La app solo lee el uso de tu propia cuenta, con una peticion cada pocos minutos, pero no es un uso autorizado de forma oficial. Tenlo en cuenta antes de usarla o repartirla.

## Compilar

Requisitos: Xcode 15 o posterior, o al menos las Command Line Tools (`xcode-select --install`).

```bash
swift run ClaudeUsageChecks   # pruebas de la logica (no necesitan Xcode)
./scripts/build.sh            # genera build/Claude Usage.app y build/ClaudeUsage.zip
```

Despues arrastra `build/Claude Usage.app` a Aplicaciones y abrela.

- Con Xcode completo sale un binario universal (Apple Silicon e Intel). Con solo las Command Line Tools, sale para la arquitectura de tu Mac.
- Para probar sin empaquetar: `swift run ClaudeUsage` (usa un icono del sistema en lugar del logo).
- Firma y notarizacion opcionales, igual que en Copilot Usage: variables `DEVELOPER_ID` y `NOTARY_PROFILE` de `scripts/build.sh`.

### Repartirla

Se reparte `build/ClaudeUsage.zip`. Como no esta firmada con un certificado de Apple, la primera vez macOS la bloquea: **Ajustes del Sistema > Privacidad y seguridad > Abrir igualmente** (o `xattr -dr com.apple.quarantine "/Applications/Claude Usage.app"`). Cada persona necesita Claude Code instalado y con sesion iniciada.

## Ajustes

Icono de la barra de menus > **Ajustes...**

- Origen de las credenciales detectado y boton **Comprobar**.
- Intervalo de actualizacion (por defecto 5 minutos; por debajo de 5 la API puede devolver 429).
- Fichero de credenciales personalizado (vacio = Llavero y despues `~/.claude/.credentials.json`).
- Mostrar "5h" y "7d" y el tiempo hasta el reinicio en la barra.
- Abrir al iniciar sesion.
- Umbrales de color naranja y rojo.

## Si algo falla

- "No se encuentran las credenciales": ejecuta `claude` en la Terminal e inicia sesion. Puedes comprobar que el token esta en el Llavero con
  `security find-generic-password -s "Claude Code-credentials" -a "$USER" > /dev/null && echo ok`
- "El token ha caducado" o "Token no valido": abre Claude Code y usalo un momento; al renovar el token, la app lo coge en la siguiente consulta.
- Si usas `CLAUDE_CONFIG_DIR` con Claude Code, indica en Ajustes la ruta de su `.credentials.json` si no lo detecta.

## Publicar una version

El workflow `.github/workflows/release.yml` compila la app en un Mac de GitHub (con Xcode, asi que sale un binario universal para Apple Silicon e Intel) y crea la release con el zip adjunto. Hay dos formas:

- **Desde la web**: pestaña **Actions > Release > Run workflow**, escribe la version (por ejemplo `1.0.0`) y pulsa **Run workflow**. Crea la etiqueta `v1.0.0` y la release.
- **Con git**:

  ```bash
  git tag v1.0.0
  git push origin v1.0.0
  ```

En unos minutos aparece en la pestaña **Releases** con `ClaudeUsage-1.0.0.zip` y las instrucciones de instalacion. El numero de version es el que muestra la app. Si la version ya existe o no tiene el formato `1.2.3`, el workflow se para con un error y no publica nada.

Para probar la compilacion sin publicar nada: **Run workflow** con la version vacia. El zip queda como artefacto de esa ejecucion.

La app sale con firma ad-hoc: quien la descargue tendra que pulsar "Abrir igualmente" la primera vez. Para evitarlo hace falta un certificado de Apple Developer y anadir la firma y la notarizacion al workflow (`DEVELOPER_ID` y `NOTARY_PROFILE` de `scripts/build.sh`).

## Estructura

```
Package.swift
Sources/
  ClaudeUsageCore/           logica sin interfaz (misma que lib/usage.js de la extension de GNOME)
    Models.swift             tipos: ventanas, uso, credenciales
    Parsing.swift            lectura de credenciales y de la respuesta de uso
    Format.swift             porcentajes, tiempos y texto de la barra
    CredentialsStore.swift   token del Llavero (/usr/bin/security) o de fichero
    UsageClient.swift        peticion a /api/oauth/usage (URLSession)
  ClaudeUsage/               app (SwiftUI)
    ClaudeUsageApp.swift     barra de menus, icono, ventana de ajustes
    MenuView.swift           panel desplegable
    SettingsView.swift       ajustes
    UsageStore.swift         estado, consultas periodicas, arranque al iniciar sesion
  ClaudeUsageChecks/         pruebas de la logica (ejecutable, sin XCTest)
Resources/
  Info.plist                 LSUIElement (sin Dock)
  claude.pdf                 logo para la barra de menus (imagen plantilla)
  menubar.svg, appicon.svg   fuentes de los iconos
  AppIcon.iconset/           icono de la app
scripts/build.sh             compila, monta la .app, firma y crea el zip
```

El logo de Claude es una marca registrada de Anthropic. Para uso personal o interno no hay problema; si se publica fuera, revisa sus condiciones de uso de marca.

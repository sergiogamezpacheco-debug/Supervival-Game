# Firebase: registro de errores y partida en la nube

Todo va con el plan gratuito (Spark), sin servidor propio. El código está en `scripts/autoload/cloud.gd`
(clase `Cloud`) y se activa solo cuando `data/info.json > "firebase"` tiene datos:

```json
"firebase": {"project_id": "mi-proyecto", "api_key": "AIza...", "database_url": "https://mi-proyecto-default-rtdb.europe-west1.firebasedatabase.app"}
```

## Qué hace

- **Enviar registro** (Ajustes > REGISTRO DE ERRORES > ENVIAR): sube la partida actual y la anterior a
  `/logs/<ID de jugador>/<fecha>` con versión, móvil y GPU.
- **Informe de cuelgue automático**: si la partida anterior se colgó (`user://logs/cuelgue.txt`), al abrir el
  juego se manda solo una vez.
- **Partida en la nube** (Ajustes > General > PARTIDA EN LA NUBE): SUBIR guarda la partida en
  `/saves/<código de recuperación>`; RECUPERAR pide el código (10 letras y números) y la baja. La partida
  del móvil se copia antes a `save.json.antes_de_la_nube`.
- Usuario **anónimo** (Identity Toolkit `accounts:signUp`); el token se renueva solo.

## Pasos en la consola de Firebase

1. Crear (o usar) el proyecto. *Compilación > Authentication > Método de acceso*: activar **Anónimo**.
2. *Compilación > Realtime Database*: crear la base de datos (la región da igual).
3. *Configuración del proyecto > Tus apps*: añadir una app **web** y copiar `apiKey`, `projectId` y `databaseURL`.
4. Reglas de la Realtime Database:

```json
{
  "rules": {
    "logs": {
      "$player": { "$stamp": { ".write": "auth != null && !data.exists() && newData.child('log').val().length < 70000", ".read": false } }
    },
    "saves": {
      "$code": {
        ".read": "auth != null && $code.length == 10",
        ".write": "auth != null && $code.length == 10 && newData.child('data').val().length < 900000"
      }
    },
    "reports": {
      "$player": { "$stamp": { ".write": "auth != null && !data.exists() && newData.child('text').val().length < 2000 && (!newData.child('shot').exists() || newData.child('shot').val().length < 120000)", ".read": false } }
    },
    "feedback": {
      "$player": { "$stamp": { ".write": "auth != null && !data.exists() && newData.child('text').val().length < 2000", ".read": false } }
    },
    "invites": {
      "$code": {
        ".read": "auth != null && $code.length == 6",
        "$uid": { ".write": "auth != null && auth.uid == $uid && ((!data.exists() && newData.child('level').val() >= 5) || !newData.exists())" }
      }
    }
  }
}
```

`/invites/<código>/<uid>`: cada amigo validado (logro Amistad, ver `docs/logros.md`). Solo puede escribirse a sí
mismo, una vez, y con el nivel de validación; el que invitó cuenta las entradas con `?shallow=true`.

Los registros solo se pueden escribir (no leer desde el juego); los lees tú en la consola. Una partida solo la
lee quien sabe su código.

`/reports/<jugador>/<fecha>`: informes de fallo de la beta (texto, final del registro y captura JPG en base64).
`/feedback/<jugador>/<fecha>`: opiniones (estrellas y comentario). Se leen desde la consola de Firebase.

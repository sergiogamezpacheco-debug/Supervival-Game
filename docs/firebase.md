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
        "$uid": { ".write": "auth != null && auth.uid == $uid && ((!data.exists() && newData.child('level').val() >= 5 && root.child('rooms/' + newData.child('room').val() + '/players/' + newData.child('with').val() + '/inv').val() == $code && newData.parent().parent().parent().child('validated/' + $uid).val() == $code) || !newData.exists())" }
      }
    },
    "validated": {
      "$uid": { ".read": false, ".write": "auth != null && auth.uid == $uid && !data.exists()" }
    },
    "rooms": {
      "$room": {
        ".read": "auth != null && $room.length == 6",
        ".write": "auth != null && $room.length == 6 && ((!data.exists() && newData.child('host').val() == auth.uid) || (data.child('host').val() == auth.uid && !newData.exists()))",
        "players": {
          "$uid": { ".write": "auth != null && auth.uid == $uid && (!newData.exists() || newData.child('n').val().length < 40)" }
        },
        "gifts": {
          "$to": { "$g": { ".write": "auth != null && ((!data.exists() && newData.child('from').val() == auth.uid && newData.child('qty').val() > 0 && newData.child('qty').val() <= 999) || (auth.uid == $to && !newData.exists()))" } }
        },
        "meta": {
          "cfg": { ".write": "auth != null && root.child('rooms/' + $room + '/host').val() == auth.uid" },
          "prog": { ".write": "auth != null && root.child('rooms/' + $room + '/host').val() == auth.uid" },
          "done": { ".write": "auth != null && root.child('rooms/' + $room + '/host').val() == auth.uid" },
          "vote": { ".write": "auth != null && root.child('rooms/' + $room + '/players/' + auth.uid).exists()" }
        },
        "req": {
          "$to": { "$r": { ".write": "auth != null && ((!data.exists() && newData.child('from').val() == auth.uid) || (auth.uid == $to && !newData.exists()))" } }
        }
      }
    },
    "lobby": {
      ".read": "auth != null",
      "$room": { ".write": "auth != null && root.child('rooms/' + $room + '/host').val() == auth.uid" }
    },
    "basesnap": {
      "$room": {
        ".read": "auth != null && root.child('rooms/' + $room + '/players/' + auth.uid).exists()",
        ".write": "auth != null && root.child('rooms/' + $room + '/host').val() == auth.uid && !newData.exists()",
        "$uid": { ".write": "auth != null && (auth.uid == $uid || root.child('rooms/' + $room + '/host').val() == auth.uid)" }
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

## Juego con un amigo (cooperativo, `scripts/autoload/coop.gd`)

- `/rooms/<sala>`: `host` (uid de quien la creó) y `players/<uid>` con el estado de cada uno (~6 veces por segundo: zona,
  posición, giro, si anda o golpea, arma, vida, nivel, aspecto, código de invitación y último mensaje rápido).
- `/rooms/<sala>/gifts/<uid>/<id>`: regalos pendientes; el que los recibe los borra antes de dárselos (no se duplican).
- `/rooms/<sala>/meta`: `cfg` (ajustes del anfitrión: `public`, `ff`, `storage` no|mirar|si, `build`), `prog` (progreso del anfitrión que
  usan los invitados: trozos, zonas visitadas, reparaciones, tren, limpiezas, misiones, confianza), `done/<misión>` (premio que cobran
  también los invitados) y `vote` (viaje propuesto: destino, coste, `yes/<uid>`, `go`).
- Peticiones (`hit` fuego amigo, `mob` golpe de criatura del anfitrión, `mhit` golpe a una de sus criaturas, `kill` baja para su
  misión, `take`/`put`/`give` cofres, `bop` obras en su refugio): van dentro del estado del jugador (`rq`, 5 s) y no tienen ruta propia.
  El estado del anfitrión lleva también sus criaturas (`mb`) y cada uno la versión de la foto de su refugio (`bv`).
- `/basesnap/<sala>/penal`: defensas del penal del anfitrión durante el motín (las escribe el anfitrión).
- `/lobby/<sala>`: salas públicas (nombre y nivel del anfitrión, jugadores, hora). `/basesnap/<sala>/<uid>`: foto del refugio de
  cada uno para que los demás lo visiten.
- Validar amigo: el invitado, tras 10 min en la misma sala que quien le invitó, escribe a la vez `/invites/<código>/<uid>` y
  `/validated/<uid>`. Las reglas exigen nivel 5, que el que invitó esté en esa sala con ese código de invitación y que ese
  uid no se haya validado nunca antes (cada cuenta solo cuenta una vez y para una sola persona).

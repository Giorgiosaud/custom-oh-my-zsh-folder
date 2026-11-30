#!/usr/bin/env python3
"""Estado de las otras sesiones de Claude Code.

Fuente: `claude agents --json`. Dos modos:
  --brief   segmento corto para el statusline; VACIO si no hay nada que atender
  (default) tabla agrupada por estado, con la accion para destrabar cada una

Cache compartida entre sesiones: 34 statuslines renderizando a 0.3s por llamada
serian un goteo constante. Un solo archivo, escritura atomica, TTL corto, y si
la lectura falla se sirve lo viejo antes que romper el statusline.
"""
import json, os, subprocess, sys, tempfile, time

TTL = 10          # segundos
FETCH_TIMEOUT = 2  # corte duro: macOS no trae timeout(1)
CACHE = os.path.join(os.environ.get("TMPDIR", "/tmp"), "cc-sessions-cache.json")

# interactive usa "status", background usa "state". No es lo mismo el nombre.
NEEDS_HUMAN = ("waiting", "blocked")


def fetch():
    out = subprocess.run(["claude", "agents", "--json"],
                         capture_output=True, text=True, timeout=FETCH_TIMEOUT)
    return json.loads(out.stdout)


def load(force=False):
    """Devuelve (sesiones, edad_del_dato_en_segundos). Sirve stale antes que fallar."""
    cached, age = None, None
    try:
        age = time.time() - os.path.getmtime(CACHE)
        with open(CACHE) as fh:
            cached = json.load(fh)
    except Exception:
        pass
    if cached is not None and not force and age is not None and age < TTL:
        return cached, age
    try:
        data = fetch()
    except Exception:
        if cached is not None:
            return cached, age          # stale, pero util
        return [], None
    try:                                 # escritura atomica
        d = os.path.dirname(CACHE)
        fd, tmp = tempfile.mkstemp(dir=d, prefix=".cc-sessions.")
        with os.fdopen(fd, "w") as fh:
            json.dump(data, fh)
        os.replace(tmp, CACHE)
    except Exception:
        pass
    return data, 0


def normalize(raw):
    """Una fila por sessionId. La interactiva gana: es la unica que trae waitingFor."""
    by_id = {}
    for s in raw:
        sid = s.get("sessionId") or s.get("id")
        row = {
            "sid": sid,
            "id": s.get("id"),
            "pid": s.get("pid"),
            "kind": s.get("kind"),
            "name": s.get("name") or "(sin nombre)",
            "cwd": (s.get("cwd") or "").replace(os.path.expanduser("~"), "~"),
            "estado": s.get("status") or s.get("state") or "?",
            "porque": s.get("waitingFor"),
            "desde": s.get("startedAt"),
        }
        prev = by_id.get(sid)
        if prev is None or (prev["kind"] != "interactive" and row["kind"] == "interactive"):
            if prev is not None and row.get("porque") is None:
                row["porque"] = prev.get("porque")
            if prev is not None and row.get("id") is None:
                row["id"] = prev.get("id")   # el id de attach lo trae la fila background
            by_id[sid] = row
    return list(by_id.values())


def edad(ms):
    if not ms:
        return "?"
    d = (time.time() - ms / 1000) / 86400
    if d >= 1:
        return f"{d:.0f}d"
    h = d * 24
    return f"{h:.0f}h" if h >= 1 else f"{h*60:.0f}m"


def accion(s):
    if s["kind"] == "background" and s.get("id"):
        return f"claude attach {s['id']}"
    if s["kind"] == "interactive":
        return f"ir a la terminal · pid {s['pid']}"
    return ""


def main():
    args = sys.argv[1:]
    brief = "--brief" in args
    force = "--no-cache" in args
    yo = os.environ.get("CC_SESSION_ID")

    raw, age = load(force=force)
    ses = [s for s in normalize(raw) if s["sid"] != yo]
    atencion = [s for s in ses if s["estado"] in NEEDS_HUMAN]

    if brief:
        if not atencion:
            return 0                       # silencio: nada que atender
        esperando = [s for s in atencion if s["estado"] == "waiting"]
        trabadas = [s for s in atencion if s["estado"] == "blocked"]
        partes = []
        if esperando:
            partes.append(f"\033[0;33m{len(esperando)} esperando\033[0m")
        if trabadas:
            partes.append(f"\033[0;31m{len(trabadas)} trabada{'s' if len(trabadas)>1 else ''}\033[0m")
        stale = " \033[2m(dato viejo)\033[0m" if age is not None and age > 60 else ""
        print(" | \033[2m\033[0m " + " \033[2m·\033[0m ".join(partes) + stale)
        return 0

    if "--json" in args:
        print(json.dumps(ses, indent=1, ensure_ascii=False))
        return 0

    if not raw:
        print("No pude leer `claude agents --json`.")
        return 1

    print(f"{len(ses)} sesiones · dato de hace {age:.0f}s\n" if age is not None
          else f"{len(ses)} sesiones\n")

    if atencion:
        print("NECESITAN QUE VAYAS VOS")
        for s in sorted(atencion, key=lambda x: x["desde"] or 0):
            porque = f"  ({s['porque']})" if s.get("porque") else ""
            print(f"  {s['estado']:<8} {s['name'][:40]:<42}{porque}")
            print(f"           {s['cwd']}")
            print(f"           → {accion(s)}   · sesión abierta hace {edad(s['desde'])}")
        print()
    else:
        print("Nada trabado ni esperando aprobación.\n")

    otras = [s for s in ses if s["estado"] not in NEEDS_HUMAN]
    grupos = {}
    for s in otras:
        grupos.setdefault(s["estado"], []).append(s)
    for est in sorted(grupos):
        print(f"{est}: {len(grupos[est])}")
        if est != "idle":
            for s in grupos[est]:
                print(f"  {s['name'][:40]:<42} {s['cwd']}")
    print("\nOJO: «hace Xd» es antigüedad de la sesión, no del bloqueo.")
    print("No detecta una sesión que quedó idle tras una denegación de permiso.")
    return 0


if __name__ == "__main__":
    sys.exit(main())

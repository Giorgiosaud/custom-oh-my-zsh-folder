# custom (oh-my-zsh)

Carpeta `custom` de oh-my-zsh: plugins, `zshrc` y temas. Se sincroniza entre máquinas por git.

## Este repo es PÚBLICO

Nada de tokens, URLs internas de empresas o clientes, ni nombres de clientes en código, comentarios
o mensajes de commit. Revisar el diff completo antes de cada push.

## Secretos y credenciales

- **Ningún secreto se exporta en `envs`, `zshrc` ni en ningún plugin que cargue al abrir la shell.**
  Lo exportado ahí llega a todos los procesos, incluidas las sesiones de Claude y sus herramientas.
- **Secretos personales:** se guardan en el Keychain con el plugin `apple-secret` y se leen con
  `get-secret` **dentro** de la función o el alias que los usa, no al iniciar la shell (ver
  [SECURITY.md](SECURITY.md)).
- **Credenciales de un cliente o de un MCP:** van en la configuración de ese MCP, en la máquina donde se
  usan (`~/.claude.json`), nunca acá. Se resuelven al conectar:
  - MCP HTTP/SSE: `headersHelper` apuntando a un script en `~/.claude/scripts/`. Ejemplo:
    ```bash
    #!/bin/bash
    # ~/.claude/scripts/<cliente>-mcp-headers.sh — lo llama Claude Code en cada conexión del MCP
    set -euo pipefail
    TOKEN=$(security find-generic-password -s '<cliente>-local-mcp' -a 'bearer-token' -w)
    printf '{"Authorization": "Bearer %s"}' "$TOKEN"
    ```
    Con 1Password, igual pero `TOKEN=$(op read "op://<vault>/<item>/credential")`
    (así está el de SonarQube).
  - MCP stdio que lee una variable: inyectarla solo en ese proceso, en el `command` del MCP:
    `sh -c 'VAR=$(security find-generic-password -s … -w) exec <servidor>'`.
- **Variables de un proyecto con `.env`:** el `.env` guarda referencias `op://` y se corre con
  `modyo-run <comando>` (`op run` las resuelve solo para ese proceso).

## Hook global de secretos (git)

`git-hooks/pre-commit` revisa **cada commit de todos los repos** (lo haga uno o Claude): solo las líneas
agregadas, sin dependencias. Bloquea asignaciones literales de claves (`password`, `token`, `secret`,
`api_key`…), `${VAR:default}` con secretos, credenciales en base64, llaves privadas y llaves de AWS.

- Falso positivo: agregar `# secret-ok` al final de la línea. `--no-verify` salta todos los hooks.
- Instalación en una máquina nueva:
  `ln -sfn ~/.oh-my-zsh/custom/git-hooks ~/.git-hooks && git config --global core.hooksPath ~/.git-hooks`
- **No detecta** URLs internas ni nombres de clientes: eso sigue siendo revisión manual del diff.

## Otros

- `plugins/ws` es un enlace local al repo de ws: está en `.gitignore`.
- Commits: `tipo(alcance): descripción` y el trailer `Assisted-by: Claude Code` cuando aplica.

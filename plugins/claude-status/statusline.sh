#!/usr/bin/env bash
# Claude Code statusline — Nerd Font icons, progress bars, latency indicator

# Números como "42.6": con un locale de coma decimal printf los rechazaría.
export LC_ALL=C

source "$(dirname "$0")/latency-common.sh"

# Una sola llamada a jq; campos separados por \x1f (no tabs: read colapsa separadores de
# espacio consecutivos y correría los campos que vienen después de uno vacío).
IFS=$'\x1f' read -r cwd model used_pct five_pct five_resets week_pct week_resets session_id pr_number pr_state < <(
  jq -r '[
      (.workspace.current_dir // .cwd // ""),
      (.model.display_name // ""),
      (.context_window.used_percentage // ""),
      (.rate_limits.five_hour.used_percentage // ""),
      (.rate_limits.five_hour.resets_at // ""),
      (.rate_limits.seven_day.used_percentage // ""),
      (.rate_limits.seven_day.resets_at // ""),
      (.session_id // ""),
      (.pr.number // ""),
      (.pr.review_state // "")
    ] | map(tostring) | join("\u001f")'
)

user=$(whoami)
host=$(hostname -s)

home="$HOME"
short_cwd="${cwd/#$home/~}"

# Rama y marca de cambios sin commit con una sola llamada a git
git_branch=""
git_dirty=""
if _gst=$(git -C "$cwd" --no-optional-locks status --porcelain=v2 --branch 2>/dev/null); then
  git_branch=$(sed -n 's/^# branch\.head //p' <<<"$_gst")
  [ "$git_branch" = "(detached)" ] && git_branch=$(sed -n 's/^# branch\.oid \(.\{7\}\).*/\1/p' <<<"$_gst")
  grep -qv '^#' <<<"$_gst" && git_dirty="*"
fi

# Color por uso: verde < 50, amarillo < 75, naranja < 90, rojo
usage_color() {
  local pct=$1 c
  if   [ "$pct" -lt 50 ]; then c=114
  elif [ "$pct" -lt 75 ]; then c=221
  elif [ "$pct" -lt 90 ]; then c=208
  else                          c=203
  fi
  printf '\033[38;5;%sm' "$c"
}
RST=$(printf '\033[0m')

# Día abreviado en español (LC_ALL=C deja los días en inglés)
dia_es() {
  case "$1" in
    Mon) printf lun ;; Tue) printf mar ;; Wed) printf mié ;; Thu) printf jue ;;
    Fri) printf vie ;; Sat) printf sáb ;; Sun) printf dom ;; *) printf "%s" "$1" ;;
  esac
}

make_bar() {
  local pct=$1
  local filled=$(( pct * 10 / 100 ))
  local empty=$(( 10 - filled ))
  local bar="" i
  for (( i=0; i<filled; i++ )); do bar="${bar}█"; done
  for (( i=0; i<empty;  i++ )); do bar="${bar}░"; done
  printf "%s" "$bar"
}

ctx_segment=""
if [ -n "$used_pct" ]; then
  used_int=$(printf "%.0f" "$used_pct")
  bar=$(make_bar "$used_int")
  _uc=$(usage_color "$used_int")
  ctx_segment=" |  ${_uc}[${bar}] ${used_int}%${RST}"
fi

rate_segment=""
if [ -n "$five_pct" ]; then
  five_int=$(printf "%.0f" "$five_pct")
  bar=$(make_bar "$five_int")
  _uc=$(usage_color "$five_int")
  refill_str=""
  if [ -n "$five_resets" ]; then
    refill_time=$(date -r "${five_resets%.*}" "+%H:%M" 2>/dev/null \
      || date -d "@${five_resets%.*}" "+%H:%M" 2>/dev/null)
    [ -n "$refill_time" ] && refill_str=" (refill ${refill_time})"
  fi
  rate_segment=" |  ${_uc}[${bar}] ${five_int}%${RST}${refill_str}"
fi

# Consumo semanal (7d) con día y hora de reinicio
week_segment=""
if [ -n "$week_pct" ]; then
  week_int=$(printf "%.0f" "$week_pct")
  bar=$(make_bar "$week_int")
  _uc=$(usage_color "$week_int")
  reset_str=""
  if [ -n "$week_resets" ]; then
    _r=$(date -r "${week_resets%.*}" "+%a %H:%M" 2>/dev/null)
    [ -n "$_r" ] && reset_str=" ($(dia_es "${_r%% *}") ${_r#* })"
  fi
  _cal=$(printf '\xef\x81\xb3')   # U+F073 calendario (Nerd Font)
  week_segment=" | ${_cal} ${_uc}[${bar}] ${week_int}%${RST}${reset_str}"
fi

# PR de la rama actual (Claude lo entrega en el JSON) con color por estado de revisión
pr_segment=""
if [ -n "$pr_number" ]; then
  case "$pr_state" in
    approved)          _pc=114 ;;
    changes_requested) _pc=203 ;;
    draft)             _pc=246 ;;
    *)                 _pc=111 ;;
  esac
  _pri=$(printf '\xef\x90\x87')   # U+F407 pull request (Nerd Font)
  pr_segment=$(printf ' | \033[38;5;%sm%s #%s' "$_pc" "$_pri" "$pr_number")
  [ -n "$pr_state" ] && pr_segment="${pr_segment} ${pr_state//_/ }"
  pr_segment="${pr_segment}${RST}"
fi

latency_segment=""
if claude_latency_read; then
  case "$CLAUDE_LATENCY_LEVEL" in
    normal)      _lcolor="\033[0;32m" ;;   # green
    warn)        _lcolor="\033[0;33m" ;;   # yellow
    peak)        _lcolor="\033[0;31m" ;;   # red
    unavailable) _lcolor="\033[0;90m" ;;   # grey
    *)           _lcolor="\033[0m"    ;;
  esac
  if [ -n "$CLAUDE_LATENCY_MS" ] && [ "$CLAUDE_LATENCY_MS" != "null" ]; then
    latency_segment=" | ${_lcolor}${CLAUDE_LATENCY_ICON} ${CLAUDE_LATENCY_MS}ms\033[0m"
  else
    latency_segment=" | ${_lcolor}${CLAUDE_LATENCY_ICON}\033[0m"
  fi
fi

# Memoria del sistema: % libre (kern.memorystatus_level) y nivel de presión (1 normal, 2 aviso, 4 crítico)
mem_segment=""
_mem_free=$(sysctl -n kern.memorystatus_level 2>/dev/null)
if [ -n "$_mem_free" ]; then
  case "$(sysctl -n kern.memorystatus_vm_pressure_level 2>/dev/null)" in
    2) _mcolor="\033[0;33m" ;;   # aviso
    4) _mcolor="\033[0;31m" ;;   # crítico
    *) _mcolor="\033[0;32m" ;;   # normal
  esac
  mem_segment=" | ${_mcolor} RAM ${_mem_free}% libre\033[0m"
fi

sessions_segment=""
_sess_script="$(dirname "$0")/sessions.py"
if [ -f "$_sess_script" ]; then
  sessions_segment=$(CC_SESSION_ID="$session_id" python3 "$_sess_script" --brief 2>/dev/null) || sessions_segment=""
fi

printf "\033[1;36m%s@%s\033[0m" "$user" "$host"
printf " \033[0;33m %s\033[0m" "$short_cwd"

if [ -n "$git_branch" ]; then
  printf " \033[0;32m %s\033[0m" "$git_branch"
  [ -n "$git_dirty" ] && printf "\033[38;5;215m%s\033[0m" "$git_dirty"
fi

printf "\n"

if [ -n "$model" ]; then
  printf " \033[2m %s\033[0m" "$model"
fi

printf "%s%s%s%b%b%s%b\n" "$ctx_segment" "$rate_segment" "$week_segment" "$latency_segment" "$mem_segment" "$pr_segment" "$sessions_segment"


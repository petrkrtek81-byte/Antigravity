#!/usr/bin/env bash
# Spustí Antigravity CLI s Remote Control (`agy --remote-control`) na pozadí
# v tmux session "agy". Volá se z postStartCommand při každém startu Codespace.
#
# Skript nikdy nekončí chybou: když agy chybí nebo není přihlášený, start
# Codespace se kvůli tomu nezastaví, jen se chyba zapíše do ~/agy-start.log.
#
# Ruční použití v terminálu Codespace:
#   bash .devcontainer/start-agy.sh   # (znovu)spustí agy, pokud neběží
#   tmux attach -t agy                # podívat se na agy (odpojení: Ctrl+B, pak D)
#   cat ~/agy-start.log               # co se dělo při startu

SESSION="agy"
LOG="$HOME/agy-start.log"
SCRIPT="$(readlink -f "${BASH_SOURCE[0]}")"
WORKDIR="$(dirname "$(dirname "$SCRIPT")")"
export PATH="$HOME/.local/bin:$PATH"
export TERM="${TERM:-xterm-256color}"

log() {
  printf '[%s] %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*" >> "$LOG" 2>/dev/null
}

agy_bezi() {
  pgrep -u "$(id -u)" -f -- "agy --remote-control" > /dev/null 2>&1
}

# Tahle část běží uvnitř tmux, aby agy měl skutečný terminál.
uvnitr_tmux() {
  log "Spouštím: agy --remote-control"
  agy --remote-control
  local kod=$?
  if [ "$kod" -ne 0 ]; then
    log "CHYBA: agy skončil s kódem $kod (nejspíš není přihlášený). Poslední výstup:"
    tmux capture-pane -p -J -S -40 -t "${TMUX_PANE:-$SESSION}" 2>/dev/null \
      | grep -v '^[[:space:]]*$' | sed 's/^/    /' >> "$LOG" 2>/dev/null
    log "Řešení: v terminálu Codespace spusť 'agy', přihlas se, ukonči ho a pak spusť 'bash .devcontainer/start-agy.sh'."
  else
    log "agy skončil (kód 0)."
  fi
  echo
  echo "agy skončil (kód $kod). Podrobnosti: ~/agy-start.log"
  # Session nechá otevřenou, aby šel výstup zobrazit přes 'tmux attach -t agy'.
  exec bash -l
}

spustit() {
  # Log nenechat neomezeně růst.
  if [ -f "$LOG" ] && [ "$(wc -l < "$LOG")" -gt 1000 ]; then
    tail -n 300 "$LOG" > "$LOG.tmp" 2>/dev/null && mv "$LOG.tmp" "$LOG"
  fi

  log "---- Start Codespace ----"

  if ! command -v tmux > /dev/null 2>&1; then
    log "CHYBA: tmux není nainstalovaný (instaluje ho postCreateCommand). Pomůže: sudo apt-get install -y tmux"
    return 0
  fi

  if ! command -v agy > /dev/null 2>&1; then
    log "CHYBA: příkaz 'agy' nenalezen. Antigravity CLI se instaluje v postCreateCommand; zkus 'source ~/.bashrc' nebo Rebuild Container."
    return 0
  fi

  if tmux has-session -t "$SESSION" 2> /dev/null; then
    if agy_bezi; then
      log "agy --remote-control už běží v tmux session '$SESSION', nic nespouštím."
      return 0
    fi
    # Session zůstala po skončeném agy, založíme ji znovu.
    tmux kill-session -t "$SESSION" 2> /dev/null
  fi

  if tmux new-session -d -s "$SESSION" -x 200 -y 50 -c "$WORKDIR" "bash '$SCRIPT' --uvnitr-tmux"; then
    log "OK: tmux session '$SESSION' založena, spouštím v ní agy --remote-control."
  else
    log "CHYBA: tmux session '$SESSION' se nepodařilo založit."
  fi
  return 0
}

if [ "${1:-}" = "--uvnitr-tmux" ]; then
  uvnitr_tmux
else
  spustit
fi
exit 0

#!/usr/bin/env bash
# Spustí Antigravity CLI (`agy`) na pozadí v tmux session "agy" a sám do něj
# napíše příkaz /remote-control, aby se stroj objevil na antigravity.google.com.
# Volá se z postStartCommand při každém startu Codespace.
#
# Skript nikdy nekončí chybou: když agy chybí nebo není přihlášený, start
# Codespace se kvůli tomu nezastaví, jen se chyba zapíše do ~/agy-start.log.
#
# Notifikace (volitelné): když je v Codespace proměnná NTFY_TOPIC (Codespaces
# secret), pošle se přes ntfy.sh push notifikace, až bude Antigravity online
# nebo když se něco pokazí. Bez NTFY_TOPIC se nic neposílá.
#
# Ruční použití v terminálu Codespace:
#   bash .devcontainer/start-agy.sh   # (znovu)spustí agy, pokud neběží
#   tmux attach -t agy                # podívat se na agy (odpojení: Ctrl+B, pak D)
#   cat ~/agy-start.log               # co se dělo při startu

SESSION="agy"
LOG="$HOME/agy-start.log"
SCRIPT="$(readlink -f "${BASH_SOURCE[0]}")"
WORKDIR="$(dirname "$(dirname "$SCRIPT")")"
PRIKAZ="/remote-control"
CEKANI_MAX=600         # kolik sekund nejvýš čekat, než se agy připraví
CEKANI_PRIHLASENI=7200 # když agy čeká na přihlášení, dát uživateli až 2 hodiny
STAV_DIR="${XDG_RUNTIME_DIR:-$HOME/.cache}"
STAV_SOUBOR="$STAV_DIR/agy-start.stav"   # "bezi", dokud agy v tmux běží
NTFY_SERVER="${NTFY_SERVER:-https://ntfy.sh}"
NAZEV="${CODESPACE_NAME:-Codespace}"
export PATH="$HOME/.local/bin:$PATH"
export TERM="${TERM:-xterm-256color}"

log() {
  printf '[%s] %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*" >> "$LOG" 2>/dev/null
}

# notifikace <titulek> <zpráva> <tag> <priorita 1-5> [odkaz po klepnutí]
# Posílá JSON na ntfy (kvůli diakritice), na pozadí, nikdy neblokuje ani nespadne.
notifikace() {
  [ -n "${NTFY_TOPIC:-}" ] || return 0
  command -v curl > /dev/null 2>&1 || { log "Notifikace: chybí curl."; return 0; }
  local json=""
  if command -v python3 > /dev/null 2>&1; then
    json="$(N_TOPIC="$NTFY_TOPIC" N_TITLE="$1" N_MSG="$2" N_TAG="$3" N_PRIO="$4" N_CLICK="${5:-}" python3 -c '
import json, os
e = os.environ
d = {"topic": e["N_TOPIC"], "title": e["N_TITLE"], "message": e["N_MSG"],
     "tags": [e["N_TAG"]], "priority": int(e["N_PRIO"])}
if e.get("N_CLICK"):
    d["click"] = e["N_CLICK"]
print(json.dumps(d, ensure_ascii=False))' 2> /dev/null)"
  elif command -v jq > /dev/null 2>&1; then
    json="$(jq -nc --arg t "$NTFY_TOPIC" --arg ti "$1" --arg m "$2" --arg g "$3" --argjson p "$4" --arg c "${5:-}" \
      '{topic:$t, title:$ti, message:$m, tags:[$g], priority:$p} + (if $c == "" then {} else {click:$c} end)' 2> /dev/null)"
  fi
  [ -n "$json" ] || { log "Notifikace: nejde sestavit zprávu (chybí python3 i jq)."; return 0; }
  (
    curl -fsS -m 15 -H "Content-Type: application/json; charset=utf-8" --data-binary "$json" "$NTFY_SERVER" > /dev/null 2>&1 \
      || log "Notifikace: nepodařilo se odeslat na $NTFY_SERVER."
  ) &
}

obsah_panelu() {
  tmux capture-pane -p -J -t "$1" 2>/dev/null
}

vypis_panel_do_logu() {
  obsah_panelu "$1" | grep -v '^[[:space:]]*$' | tail -n 25 | sed 's/^/    /' >> "$LOG" 2>/dev/null
}

# Běží agy v tmux session? (stav zapisuje uvnitr_tmux, session zaniká s restartem stroje)
agy_bezi() {
  [ "$(cat "$STAV_SOUBOR" 2> /dev/null)" = "bezi" ] && tmux has-session -t "$SESSION" 2> /dev/null
}

remote_zapnuty() {
  obsah_panelu "$1" | grep -qi "remote control on"
}

zaloguj_adresu() {
  local url
  url="$(obsah_panelu "$1" | grep -o 'https://antigravity\.google\.com/r/[A-Za-z0-9_-]*' | tail -n 1)"
  log "OK: Remote Control je zapnutý${url:+ – $url}. Na antigravity.google.com stačí obnovit stránku."
  notifikace "Antigravity je online" "$NAZEV běží a Remote Control je zapnutý. Klepni pro otevření." \
    "white_check_mark" 4 "${url:-https://antigravity.google.com}"
}

# Počká, až agy ukáže výzvu, a napíše do něj /remote-control + Enter.
zapnout_remote_control() {
  local panel="$1" start=$SECONDS hlaseno_prihlaseni=0 obsah limit=$CEKANI_MAX
  sleep 3
  while [ $((SECONDS - start)) -lt "$limit" ]; do
    agy_bezi || return 0          # agy skončil, chybu zaloguje uvnitr_tmux
    if remote_zapnuty "$panel"; then zaloguj_adresu "$panel"; return 0; fi

    obsah="$(obsah_panelu "$panel")"
    if grep -q "for shortcuts" <<< "$obsah" || { [ $((SECONDS - start)) -ge 45 ] && [ "$hlaseno_prihlaseni" -eq 0 ]; }; then
      log "agy je připravený, píšu do něj: $PRIKAZ"
      tmux send-keys -t "$panel" -l "$PRIKAZ"
      sleep 1
      tmux send-keys -t "$panel" Enter
      local i
      for i in $(seq 1 15); do
        sleep 2
        if remote_zapnuty "$panel"; then zaloguj_adresu "$panel"; return 0; fi
        # Kdyby první Enter jen potvrdil nápovědu příkazů, pošli ho ještě jednou.
        [ "$i" -eq 3 ] && tmux send-keys -t "$panel" Enter
      done
      log "CHYBA: po zadání $PRIKAZ se neobjevilo 'Remote control on'. Obrazovka agy:"
      vypis_panel_do_logu "$panel"
      notifikace "Remote Control se nezapnul" "agy v $NAZEV běží, ale $PRIKAZ se nepotvrdil. Podrobnosti: cat ~/agy-start.log" "warning" 4
      return 0
    fi

    if [ "$hlaseno_prihlaseni" -eq 0 ] && grep -qiE 'sign[ -]?in|log ?in|authenticat|authoriz|accounts\.google\.com|verification code' <<< "$obsah"; then
      hlaseno_prihlaseni=1
      limit=$CEKANI_PRIHLASENI
      log "CHYBA: agy čeká na přihlášení. Otevři terminál Codespace, spusť 'tmux attach -t agy' a přihlas se – $PRIKAZ se pak zapne sám. Obrazovka agy:"
      vypis_panel_do_logu "$panel"
      notifikace "agy čeká na přihlášení" "V $NAZEV otevři terminál, spusť: tmux attach -t agy a přihlas se. Remote Control se pak zapne sám." "warning" 5
    fi
    sleep 2
  done
  log "CHYBA: agy se do $limit s nepřipravil. Obrazovka agy:"
  vypis_panel_do_logu "$panel"
  notifikace "agy se nepřipravil" "agy v $NAZEV nenabídl výzvu ani po $((limit / 60)) minutách. Podrobnosti: cat ~/agy-start.log" "x" 4
}

# Tahle část běží uvnitř tmux, aby agy měl skutečný terminál.
uvnitr_tmux() {
  local panel="${TMUX_PANE:-$SESSION}"
  log "Spouštím agy v tmux session '$SESSION'."
  mkdir -p "$STAV_DIR" 2> /dev/null
  echo bezi > "$STAV_SOUBOR"
  zapnout_remote_control "$panel" &
  local hlidac=$!
  agy
  local kod=$?
  echo skoncil > "$STAV_SOUBOR"
  kill "$hlidac" 2> /dev/null
  if [ "$kod" -ne 0 ]; then
    log "CHYBA: agy skončil s kódem $kod (nejspíš není přihlášený). Obrazovka agy:"
    vypis_panel_do_logu "$panel"
    log "Řešení: v terminálu Codespace spusť 'agy', přihlas se, ukonči ho a pak spusť 'bash .devcontainer/start-agy.sh'."
    notifikace "agy se nespustil" "agy v $NAZEV skončil s chybou $kod (nejspíš není přihlášený). Podrobnosti: cat ~/agy-start.log" "x" 5
  else
    log "agy skončil (kód 0)."
  fi
  echo
  echo "agy skončil (kód $kod). Podrobnosti: ~/agy-start.log"
  echo "Znovu spustit: bash .devcontainer/start-agy.sh"
  # Session nechá otevřenou, aby šel výstup zobrazit přes 'tmux attach -t agy'.
  exec bash -l
}

spustit() {
  # Log nenechat neomezeně růst.
  if [ -f "$LOG" ] && [ "$(wc -l < "$LOG")" -gt 1000 ]; then
    tail -n 300 "$LOG" > "$LOG.tmp" 2>/dev/null && mv "$LOG.tmp" "$LOG"
  fi

  log "---- Start Codespace ----"
  [ -n "${NTFY_TOPIC:-}" ] && log "Notifikace zapnuté (ntfy)." || log "Notifikace vypnuté (chybí Codespaces secret NTFY_TOPIC)."

  if ! command -v tmux > /dev/null 2>&1; then
    log "CHYBA: tmux není nainstalovaný (instaluje ho postCreateCommand). Pomůže: sudo apt-get install -y tmux"
    notifikace "Antigravity se nespustil" "V $NAZEV chybí tmux. Pomůže: sudo apt-get install -y tmux" "x" 4
    return 0
  fi

  if ! command -v agy > /dev/null 2>&1; then
    log "CHYBA: příkaz 'agy' nenalezen. Antigravity CLI se instaluje v postCreateCommand; zkus 'source ~/.bashrc' nebo Rebuild Container."
    notifikace "Antigravity se nespustil" "V $NAZEV chybí příkaz agy. Zkus Rebuild Container." "x" 4
    return 0
  fi

  if tmux has-session -t "$SESSION" 2> /dev/null; then
    if agy_bezi; then
      if remote_zapnuty "$SESSION"; then
        log "agy už běží v tmux session '$SESSION' a Remote Control je zapnutý, nic nespouštím."
      else
        log "agy už běží v tmux session '$SESSION', zkouším v něm zapnout $PRIKAZ."
        zapnout_remote_control "$SESSION" > /dev/null 2>&1 &
        disown 2> /dev/null
      fi
      return 0
    fi
    # Session zůstala po skončeném agy, založíme ji znovu.
    tmux kill-session -t "$SESSION" 2> /dev/null
  fi

  if tmux new-session -d -s "$SESSION" -x 200 -y 50 -c "$WORKDIR" "bash '$SCRIPT' --uvnitr-tmux"; then
    log "OK: tmux session '$SESSION' založena, za chvíli se v ní zapne $PRIKAZ."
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

# Antigravity v cloudu

Tohle repo slouží jako počítač v cloudu (GitHub Codespaces), ve kterém běží Antigravity CLI (`agy`).
Ovládá se z iPadu přes prohlížeč, vlastní PC nemusí být zapnuté.

## Jak spustit (z iPadu)

1. Na téhle stránce klikni na zelené tlačítko **Code**, pak na záložku **Codespaces** a **Create codespace on main**.
2. Počkej, než se prostředí připraví. Antigravity CLI se nainstaluje samo (`.devcontainer/devcontainer.json`).
3. V terminálu dole napiš:

   ```bash
   source ~/.bashrc
   agy
   ```

4. Při prvním spuštění se přihlas přes odkaz, který `agy` vypíše (otevři ho v Safari a přihlas se Google účtem s Pro).
5. Pak už jen píšeš úkoly.

## Kde mít projekty

Každý projekt si naklonuj do složky `projekty/`, např.:

```bash
mkdir -p projekty && cd projekty
git clone https://github.com/UZIVATEL/NAZEV-REPA.git
cd NAZEV-REPA
agy
```

## Dobré vědět

- Codespace se po nějaké době nečinnosti sám uspí. Soubory zůstanou, jen ho znovu otevřeš.
- Zdarma je omezený počet hodin měsíčně. Když nepracuješ, zastav ho – nejpohodlněji v [ovládací aplikaci](#ovládací-aplikace), jinak **Code → Codespaces → … → Stop codespace**.
- Hotovou práci vždy pushni na GitHub (`git add . && git commit -m "zprava" && git push`).

## Ovládací aplikace

**Codebase Control** – jednoduchá webová stránka na zapínání a vypínání Codespace z iPadu (nebo mobilu):

**https://petrkrtek81-byte.github.io/Antigravity/**

Ukazuje seznam Codespaces s barevným stavem, tlačítka **Zapnout / Vypnout / Otevřít**, odkaz na Antigravity a box **„Zbývá zdarma tento měsíc“** (použité a zbývající core-hodiny ze 120 zdarma, přepočet na hodiny na 2-core stroji). Celá aplikace je jeden soubor [`docs/index.html`](docs/index.html) bez build kroku a bez externích knihoven; volá přímo GitHub API.

Tip: v Safari na iPadu dej **Sdílet → Přidat na plochu**, aplikace se pak otevírá jako samostatná ikona s vlastním logem.

### Zapnutí GitHub Pages (jednou)

1. Na GitHubu v tomhle repu: **Settings → Pages**.
2. **Source: Deploy from a branch**, **Branch: `main`**, složka **`/docs`** → **Save**.
3. Za 1–2 minuty běží aplikace na adrese výše.

GitHub Pages zdarma funguje jen pro **veřejné repo** – proto musí repo zůstat veřejné.

### Token pro aplikaci

Aplikace potřebuje GitHub token. Zadáš ho jednou přímo v aplikaci; uloží se **jen v prohlížeči** (localStorage) a tlačítkem **„Odhlásit / smazat token“** ho zase smažeš. Podrobný návod s odkazy, které formulář předvyplní, je přímo v aplikaci.

**Fine-grained token (doporučeno):** GitHub → Settings → Developer settings → Personal access tokens → **Fine-grained tokens → Generate new token**

- Repository access: *Only select repositories* → `Antigravity`
- Repository permissions: **Codespaces** – Read and write, **Codespaces lifecycle admin** – Read and write
- Account permissions: **Plan** – Read-only (kvůli zbývajícím hodinám)

**Classic token (jednodušší, širší oprávnění):** GitHub → Settings → Developer settings → Personal access tokens → **Tokens (classic) → Generate new token (classic)** se scopes **`codespace`** (seznam, zapnutí, vypnutí) a **`user`** (čtení spotřeby).

| Funkce | Fine-grained token | Classic token |
| --- | --- | --- |
| Seznam Codespaces (`GET /user/codespaces`) | Codespaces: Read | `codespace` |
| Zapnout / Vypnout (`POST …/start`, `…/stop`) | Codespaces lifecycle admin: Read and write | `codespace` |
| Zbývající hodiny (`GET /users/{login}/settings/billing/usage`) | Plan: Read | `user` |

> **Pozor:** do repa nikdy nedávej žádný token ani heslo – je veřejné a vidí ho každý. Token patří jen do pole v aplikaci.

### Antigravity se po zapnutí připojí samo

Po každém startu Codespace se automaticky spustí `agy` v tmux session `agy` a skript do něj sám napíše **`/remote-control`** + Enter (stejně, jako bys to napsal ručně). Zařizuje to `postStartCommand` v [`.devcontainer/devcontainer.json`](.devcontainer/devcontainer.json) a skript [`.devcontainer/start-agy.sh`](.devcontainer/start-agy.sh). Stačí tedy v aplikaci klepnout na **Zapnout**, počkat na stav **Běží**, zhruba minutu počkat a na [antigravity.google.com](https://antigravity.google.com) klepnout na **obnovit** – stroj se tam objeví sám.

- **Přihlášení do agy je jen jednou.** Zůstává uložené v Codespace i po Vypnout / Zapnout. Znovu se přihlašuješ jen po smazání Codespace nebo po *Rebuild Container*.
- Poprvé (nebo když přijde notifikace „agy čeká na přihlášení“): v terminálu Codespace spusť `tmux attach -t agy`, přihlas se a `/remote-control` se pak zapne sám. Odpojení od tmux: **Ctrl+B**, pak **D**.
- Když se stroj neobjeví, podívej se do logu: `cat ~/agy-start.log`. Je tam i adresa Remote Control.
- Pokud `agy` není přihlášený, start Codespace se kvůli tomu nezastaví – chyba se jen zapíše do logu (a pošle se notifikace).
- Při každém startu si Codespace sám stáhne novou verzi repa (`git pull --ff-only`), takže opravy skriptu se projeví bez ručního zásahu. Změny v `devcontainer.json` ale potřebují **Rebuild Container** nebo nový Codespace.

### Notifikace na iPad (volitelné)

Codespace umí poslat push notifikaci, až bude Antigravity online (klepnutím se rovnou otevře), nebo když se něco pokazí (např. agy čeká na přihlášení). Používá bezplatnou službu [ntfy](https://ntfy.sh) bez registrace.

1. Na iPad nainstaluj z App Store aplikaci **ntfy** a povol jí notifikace.
2. V ntfy klepni na **+** a zadej název kanálu (topic) – vymysli si dlouhý a náhodný, např. `agy-` + 12 náhodných písmen a číslic (vzor z návodu nepoužívej doslova). Kdo zná název, vidí tvoje notifikace, proto ho nikam nezveřejňuj.
3. Na GitHubu: **Settings → Codespaces → Codespaces secrets → New secret**: Name **`NTFY_TOPIC`**, Value = tvůj název kanálu, Repository access: **Antigravity** → **Add secret**.
4. Codespace vypni a zapni (secret se načte při startu). Do minuty přijde notifikace „Antigravity je online“.

Název kanálu patří jen do Codespaces secretu, **nikdy ne do souborů v repu**.

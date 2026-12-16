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
- Zdarma je omezený počet hodin měsíčně. Když nepracuješ, zastav ho: **Code → Codespaces → … → Stop codespace**.
- Hotovou práci vždy pushni na GitHub (`git add . && git commit -m "zprava" && git push`).

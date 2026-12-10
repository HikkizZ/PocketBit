# Orbital Bastion

Tower defense roguelike 2D para Android, offline, hecho con Godot 4.7.2.

## Comandos

`godot` es el ejecutable de consola de Godot 4.7.2.

```powershell
godot --headless --path . --import
```

```powershell
godot --headless --path . -s tests/run_tests.gd
```

```powershell
godot --path .
```

El primer `--import` de un clon nuevo avisa que faltan los archivos `.translation`;
los genera en ese mismo paso.

## Cómo se juega

Los enemigos caen hacia el bastión. El defensor dispara solo; mantén el dedo para
apuntar. Cada baja da experiencia y cada nivel ofrece 1 de 3 cartas. Toca una torreta
para cambiar su objetivo. Se gana aguantando hasta el final del reloj.

## Simulador de balance

```powershell
godot --headless --path . -s sim/run_balance.gd -- --runs 200
```

Un bot juega `--runs` partidas por estrategia usando todos los núcleos y deja
`report.json` y archivos CSV en `sim/reports/` (`--out` cambia la carpeta). El bot no
apunta, así que una persona rinde algo mejor. `--stages stage_01,stage_02` elige las
fases; cada una se juega con las mejoras que tendría un jugador al llegar a ella. No edites `data/` mientras corre: cada
partida vuelve a leer los archivos.

## Estructura

| Carpeta | Contenido |
|---|---|
| `assets/` | Gráficos y sonidos CC0 (ver `CREDITS.md`) |
| `data/` | Enemigos, torretas, cartas, base, fases, textos y qué arte usa cada cosa |
| `core/` | Lógica del juego, sin nodos ni dibujo |
| `game/` | Vista del tablero y sonido |
| `ui/` | Controles |
| `sim/` | Bot y reporte de balance |
| `tests/` | Pruebas y su ejecutor |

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

## Estructura

| Carpeta | Contenido |
|---|---|
| `data/` | Enemigos, torretas, oleadas, mapas y textos |
| `core/` | Lógica del juego, sin nodos ni dibujo |
| `game/` | Vista del tablero |
| `ui/` | Controles |
| `tests/` | Pruebas y su ejecutor |

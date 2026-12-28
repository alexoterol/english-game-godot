# English Game

Ramón, ecuatoriano, llega a Estados Unidos sin saber inglés. Quiere ser matemático
y tiene 30 días para pasar el examen de la universidad. Su compañero de casa habla
español (B2) y le enseña con palabras simples. Los diálogos en
inglés aparecen cifrados y se van descifrando según lo que el jugador aprende.

Controles: `WASD` o flechas para caminar, `E` interactuar/continuar, `Tab` cuaderno,
clic en una palabra dorada para deducirla.

## Cómo se aprende una palabra

| Vía | Cuándo | Costo |
|---|---|---|
| Explicación | un personaje la enseña (`teach`) | 40 % |
| Deducción | se entiende ≥ 60 % de la frase y se acierta el significado entre tres; se lee desde la próxima conversación | 70 % |
| Sueño | ya se oyó y está conectada a una palabra sabida; usa la energía sobrante | 100 % |
| Exposición | se oye en suficientes frases distintas que se entienden | gratis |

La familiaridad abarata el costo (hasta la mitad) y va dejando ver letras.

## Arte

Pixel art a 288×162 ampliado ×4 (personajes de 16×24). `tools/make_pixel_art.py`
genera `art/pixel/`; también se puede retocar cada PNG en LibreSprite, pero volver a
ejecutar el script los sobrescribe. Fuentes: VT323 para el
texto y Pixelify Sans para las letras cifradas (licencias OFL en `art/fonts/`).

## Añadir historia

- `data/lexicon/starter_lexicon.json`: palabras. Dos significados de una misma
  palabra son dos entradas (`welcome`, `welcome_reply`).
- `data/dialogues/*.json`: diálogos. Formato en `ui/dialogue_box/dialogue_box.gd`,
  etiquetas de texto en `systems/dialogue_parser.gd`.
- `data/npcs.json`: qué diálogo toca según día, palabras sabidas, misiones o flags
  (condiciones en `autoloads/game_state.gd`).
- `data/objects.json`, `data/quests/quests.json`: objetos y misiones.

Después de editar, `test_content` avisa de palabras inglesas que faltan en el
léxico, saltos rotos y respuestas sin salida:

    godot --headless --path . --import
    godot --headless --path . --scene res://tests/test_content.tscn
    godot --headless --path . --scene res://tests/test_lexicon.tscn
    godot --headless --path . --scene res://tests/test_dialogue_box.tscn

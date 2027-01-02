# Модель паука

Слой формы (мышцы, кости) и кожа поверх него. Нужны bpy 4.5, scikit-image, scipy, pillow.

Поза сшивания нужна и игре: src/shared/SpiderBind.luau.

1. `lune run assets/spider/pose.luau` - позы палок из игры.
2. `python make.py` - форма и кожа.
3. `python game.py` и `python game.py hard` - упрощение, текстуры, кости: `skin.glb`, `bones.glb`.

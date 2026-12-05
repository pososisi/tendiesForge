# TendiesForge

Конструктор `.tendies` обоев для iPhone прямо с телефона: выбираешь видео,
двумя независимыми ползунками задаёшь (1) кусок, который крутится лупом на
лок-скрине, и (2) кусок, который проигрывается один раз сразу после
разблокировки. На выходе — готовый `.tendies` файл через share sheet.

## Как это устроено

- `Models/WallpaperProject.swift` — состояние одного проекта (видео, обе
  временные границы, разрешение/fps экспорта).
- `Engine/TendiesExporter.swift` — вытаскивает кадры через
  `AVAssetImageGenerator`, раскладывает их в структуру
  `descriptors/<UUID>/version/1/{bg,fg}.ca`, зовёт `CAMLBuilder` и
  `PlistBuilder`, зипует.
- `Engine/CAMLBuilder.swift` — пишет CAML (`CAKeyframeAnimation`,
  `calculationMode="discrete"`): `bg.ca` крутится `repeatCount="inf"`,
  `fg.ca` — `repeatCount="1"` (это и есть эффект "другой момент после
  анлока").
- `Views/*` — SwiftUI, тёмная тема, два трек-слайдера как в нативном
  триммере Фото.

Структура и формат файлов взяты из открытых проектов, которые уже так
делают (`mp4To.Tendies`, `Tendies Studio`, `Poster-Lab`, документация
`Nugget`). Это описанный community-формат PosterBoard-кэша, а не эксплойт.

**Важный честный момент:** эффект "другой момент после анлока" через два
слоя (`bg`/`fg`, второй разово поверх первого) — это трюк, собранный по
аналогии с тем, что делают открытые инструменты, а не задокументированная
Apple фича. На части версий iOS 17–27 бета `fg`-слой может не триггериться
ровно в момент анлока (PosterBoard сам решает, когда его показывать) —
тестируй на своём билде и будь готов поправить теги в `CAMLBuilder.swift`.
Установка собранного `.tendies` (через Nugget / Pocket Poster / аналоги)
в этот репозиторий не входит.

## Сборка локально

1. Открой Xcode → File → New → Project → iOS App → назови `TendiesForge`,
   SwiftUI, бандл-ID `com.tendiesforge.app`.
2. Перетащи содержимое папки `TendiesForge/` (Models, Views, Engine,
   Resources) в проект, замени автосгенерированный `ContentView.swift` и
   `TendiesForgeApp.swift`.
3. Подключи зависимость `ZIPFoundation`:
   File → Add Package Dependencies → `https://github.com/weichsel/ZIPFoundation`.
4. Подставь свой Apple developer сертификат для подписи (тот самый, что
   у тебя уже есть) и запускай на телефоне.

## GitHub + Codemagic

```bash
git init
git add .
git commit -m "init: tendies forge"
git branch -M main
git remote add origin https://github.com/<ты>/tendies-forge.git
git push -u origin main
```

Дальше на [codemagic.io](https://codemagic.io): Add application → выбери
репозиторий → он подхватит `codemagic.yaml` из корня. В Code signing
подключи свой Apple Developer сертификат (через Automatic signing или
руками загрузи `.p12` + provisioning profile) — именно его codemagic
использует для подписи `.ipa`.

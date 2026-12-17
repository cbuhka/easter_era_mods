# Eastern Era: Skyward Hearth — console mods (UE4SS)

Tested on game version **1.3.8** with **UE4SS v4.0.0** (experimental build).
Everything is controlled by commands in the game console (`~`). No hotkeys.

[Русский](#русский) · [English](#english)

---

## Русский

### Установка
1. Скачайте UE4SS v4.0.0 (`zDEV-UE4SS_v4.0.0.zip`): https://github.com/UE4SS-RE/RE-UE4SS/releases
2. Распакуйте в `<папка игры>\EasternEra\Binaries\Win64\` (рядом с exe игры должны оказаться `dwmapi.dll` и папка `ue4ss`).
3. Скопируйте папку `ue4ss` из этого репозитория туда же (объединить папки).
4. Совет: в `ue4ss\Mods\mods.txt` поставьте `Keybinds : 0`.
5. Запустите игру, загрузите сохранение, откройте консоль `~`.

> Команды с числом **прибавляют** его (`rep 4500` при 460 = 4960). Точное значение ставят только варианты с `set`.
> Не ставьте огромные значения (сотни тысяч и больше) — игра может падать.

### ImmortalSect — бессмертие
| Команда | Что делает |
|---|---|
| `immortal on` / `off` / `status` | свои ученики не умирают (и в спарринге, и на соревнованиях) |

### SectResources — предметы
| Команда | Что делает |
|---|---|
| `items` | список предметов секты с количеством |
| `give <ID или часть названия> [кол-во=20]` | ресурсы — в рюкзак ученика, книги и снаряжение — на почту или на свою торговую площадку, если она есть. Пример: `give 10106 800` (медная руда) |

ID всех предметов — в `ue4ss\Mods\SectResources\item_catalog.txt` (тип 1 — ресурс, 4 — снаряжение, 6 — книга). Этого файла нет ни в игре, ни в UE4SS: он собран из таблиц данных игры версии 1.3.8 и идёт только в этом репозитории. Без него `give` работает только по точному ID. После обновления игры ID могут измениться.

### QiMod — развитие персонажа
| Команда | Что делает |
|---|---|
| `qimax <кол-во>` / `qimax off` | держать максимум щита ци не ниже значения (рекомендуется ≤ 20 000) |
| `qifill [N]` | заполнить Qi Source Awakening (по умолчанию 999, порог 1000) |
| `qiinfo list` / `all` / `<номер или имя>` | показатели персонажа (пишутся в UE4SS.log) |
| `fastbreak [x]` / `fastbreak off` | ускорить прорыв в x раз |
| `artauto on` / `off` | автопрокачка активной внутренней техники: +1 уровень за медитацию, до потолка книги |
| `artstep [номер или имя]` | один шаг прокачки (порог уровня − 1) |
| `artfill <N> [#номер или имя]` | опыт техники вручную |
| `artdiag <номер>` | диагностика таблицы уровней книги |

Прорыв (Breakthrough) делается вручную в окне Foundation — именно он даёт таланты (Realm 2/4/7/10/13/16).
Надёжная схема: прокачка → сохранение → перезапуск игры → `artauto` не включать.

### StatsMod — навыки (замена трейнера)
| Команда | Что делает |
|---|---|
| `skills` | уровни 10 навыков у всех своих персонажей |
| `skills <уровень> [#номер или имя]` | поднять навыки до уровня (не выше ~22) |

> **В процессе (не работает):** `needs` / `needs on` — потребности (усталость, сытость и т.п.) в игре не держатся. Команда пока есть в моде, но рассчитывать на неё нельзя.

### XpMod — множители опыта (в процессе, не проверено)
| Команда | Что делает |
|---|---|
| `xp [#номер или имя]` | показать множители опыта (навыки, оружие, внутренние техники, общий) |
| `xp <N> [#номер или имя]` | поднять все множители опыта до N |
| `xp on <N>` / `xp off` | держать их не ниже N (раз в 5 с) |
| `xp reset` | вернуть значения до изменений (в пределах текущего запуска игры) |

Сначала посмотрите `xp`, чтобы понять масштаб значений.

### BooksMod — книги боевых искусств по рангу
| Команда | Что делает |
|---|---|
| `books <S\|A\|B\|C> [кол-во=1] [internal\|moves]` | отправить на почту (или на свою торговую площадку, если она есть) все книги ранга (по кол-ву каждой); `internal` — только внутренние техники, `moves` — только приёмы |

| `booksdel <S\|A\|B\|C\|ID книги> <кол-во> [internal\|moves]` | убрать из секты по кол-ву каждой книги ранга (или одной книги по ID) |

Пример: `books S 1` — по одной всех 66 книг ранга S. Нужен `SectResources\item_catalog.txt`.

### WorkMod — рабочие статы (центральный столбец трейнера)
| Команда | Что делает |
|---|---|
| `work [#номер или имя]` | показать скорости, бонусы и шансы работ |
| `work <N> [#номер или имя]` | поднять все рабочие статы до N (скорости в %, напр. 999 = 999%); бонусы выхода не выше 999 |
| `work on <N>` / `work off` | держать статы не ниже N (раз в 5 с) |
| `work reset` | вернуть значения, бывшие до изменений (в пределах текущего запуска игры) |

Стройка, добыча, готовка, разделка, ремесло, ферма, лечение, хирургия, эликсиры, варка, плавка, исследования, чтение, животные, искусство, ремонт, разборка, переговоры, торг, общение. Токсичность готовки не трогается.

### CoinMod — деньги, город, секта
| Команда | Что делает |
|---|---|
| `coin [N \| set N]` | казна ваших городов (из неё платятся стройки) |
| `prosper <N>` | добавить процветание городу |
| `cityup` | поднять уровень города (или показать, чего не хватает) |
| `slots [N]` | места под постройки в городе |
| `fcoin [N \| set N]` | монеты игрока (деньги фракции) |
| `rep <N>` | добавить репутацию секты (нужна для повышения уровня секты) |
| `pcoin [N \| set N]` | личные деньги персонажей (в интерфейсе не видны) |

### Удаление
Удалите папки модов из `ue4ss\Mods` (или `dwmapi.dll`, чтобы отключить UE4SS целиком). Делайте резервные копии сохранений.

### Лицензия
MIT, «как есть» (AS IS) — см. [LICENSE.txt](LICENSE.txt). Автор не несёт ответственности ни за что, включая пожар в помещении, где стоит ПК с этим модом.

---

## English

### Install
1. Download UE4SS v4.0.0 (`zDEV-UE4SS_v4.0.0.zip`): https://github.com/UE4SS-RE/RE-UE4SS/releases
2. Extract into `<game>\EasternEra\Binaries\Win64\` (`dwmapi.dll` and the `ue4ss` folder next to the game exe).
3. Copy this repository's `ue4ss` folder there (merge folders).
4. Tip: set `Keybinds : 0` in `ue4ss\Mods\mods.txt`.
5. Start the game, load a save, open the console with `~`.

> Commands with a number **add** it (`rep 4500` at 460 = 4960). Only the `set` variants set an exact value.
> Avoid huge values (hundreds of thousands and more) — the game may crash.

### Commands
- **ImmortalSect:** `immortal on|off|status` — own disciples cannot die (sparring and tournaments included).
- **SectResources:** `items`; `give <ID|part of name> [count=20]` — resources go to a backpack, books/equipment to the post (or to your own trading area, if you have one). IDs: `SectResources\item_catalog.txt` — not part of the game or UE4SS; it was extracted from the game's data tables (v1.3.8) and ships only with this repository. Without it `give` works with exact IDs only. IDs may change after a game update.
- **QiMod:** `qimax <n>|off`, `qifill [n]`, `qiinfo list|all|<n|name>`, `fastbreak [x]|off`, `artauto on|off`, `artstep [n|name]`, `artfill <N> [#n|name]`, `artdiag <n>`. Breakthroughs (talents) are done manually in the Foundation window.
- **StatsMod:** `skills [level] [#n|name]` (10 life skills, keep ≤ ~22). *In progress (not working yet):* `needs [on|off]` — needs (rest, fullness, etc.) are not kept in game.
- **XpMod** *(in progress, untested)*: `xp [#n|name]` (show experience gain bonuses), `xp <N> [#n|name]`, `xp on <N>|off`, `xp reset`.
- **BooksMod:** `books <S|A|B|C> [count=1] [internal|moves]` — every martial art book of that tier to the post (or your own trading area); `booksdel <S|A|B|C|book ID> <count> [internal|moves]` removes copies (needs `SectResources\item_catalog.txt`).
- **WorkMod:** `work [#n|name]` (show), `work <N> [#n|name]` (raise work speeds/bonuses/success rates to N; speeds are percent, 999 = 999%; bonus output capped at 999), `work on <N>|off`, `work reset`.
- **CoinMod:** `coin [N|set N]` (town treasury, pays for buildings), `prosper <N>`, `cityup`, `slots [N]`, `fcoin [N|set N]` (player coins), `rep <N>` (sect reputation), `pcoin [N|set N]` (personal money).

### License
MIT, provided "AS IS" — see [LICENSE.txt](LICENSE.txt). The author is not responsible for anything, including a fire in the room where the PC running this mod is located.

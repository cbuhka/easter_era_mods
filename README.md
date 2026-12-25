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

### ImmortalSect — бессмертие
| Команда | Что делает |
|---|---|
| `immortal on` / `off` / `status` | свои ученики не умирают (и в спарринге, и на соревнованиях) |

### SectResources — предметы
| Команда | Что делает |
|---|---|
| `items` | список предметов секты с количеством |
| `give <ID или часть названия> [кол-во=20] [имя ученика]` | всё приходит на почту или на свою торговую площадку, если она есть; с именем ученика ресурсы кладутся ему в рюкзак |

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

### StatsMod — навыки и потребности
| Команда | Что делает |
|---|---|
| `skills` | уровни 10 навыков у всех своих персонажей |
| `skills <уровень> [#номер или имя]` | поднять навыки до уровня (не выше ~22) |
| `needs` | заполнить потребности один раз (сытость, отдых, расслабление, озарение, счастье) |
| `needs on` / `needs off` | держать их полными (раз в 5 с) — ученики работают круглосуточно, не отвлекаясь на сон и еду. Включайте до того, как ученики легли спать: кто уже спит, тот досыпает |

> Навыки (`skills`) поднимаются только у учеников, которые есть сейчас. **При каждом новом ученике** выполните `skills <уровень>` ещё раз (или держите в окне отмеченным SKILLS — он повторяется сам раз в 10 с). То же для `qifill` и разового `work <N>`; режимы `needs on`, `work on`, `qimax` новых учеников подхватывают сами.

### NoSpend — без расхода ресурсов
| Команда | Что делает |
|---|---|
| `nospend on` / `off` | стройка и крафт не списывают ресурсы (в окне: NO SPEND). Строитель по-прежнему берёт кучу со склада и несёт к стройке, но материалы не тратятся — куча остаётся лежать рядом с постройкой, общее количество не меняется. Как Unlimited Item Use у Cheat Happens |
| `nospend status` | что включено, сколько трат перехвачено |
| `nospend post on` / `off` | запасной режим: потраченное раз в 5 с возвращается через почту (или на свою торговую площадку), без повторов; новые ресурсы и выросшие количества подхватываются сами |

### NewGameMod — настройки начала новой игры
Порядок: нажать **New Game** → открыть консоль и ввести `newgame max` → выйти в главное меню → снова **New Game**. Экран создания считывает очки при открытии, поэтому нужен повторный вход.
| Команда | Что делает |
|---|---|
| `newgame` | показать текущие значения |
| `newgame max` | очки ресурсов 9999, очки сценария 9999, очки навыков 500, стартовая команда 15, черт 5 |
| `newgame <ключ> <n> ...` | задать вручную: `res` (ресурсы), `script` (сценарий), `skill` (навыки героя), `team` (команда), `traits` (черты); напр. `newgame res 5000 skill 40` |

Значения держатся только до закрытия игры.

### BooksMod — книги по типу и рангу
| Команда | Что делает |
|---|---|
| `books <тип> <ранги> [кол-во=1]` | отправить на почту (или на свою торговую площадку) все книги этого типа и рангов |
| `booksdel <тип> <ранги> <кол-во>` | убрать из секты по кол-ву каждой такой книги |
| `booksdel <ID книги> <кол-во>` | убрать одну книгу |

Типы: `internal` (внутренние техники), `moves` (приёмы), `passive` (пассивки), `light` (лёгкость шага), `skill` (книги навыков), `all` (все). Ранг: `s`, `a`, `b` или `c`; количество — последним числом (по умолчанию 1). Можно указать и несколько рангов сразу: `books moves s a`.

| Пример | Книг |
|---|---|
| `books internal s` / `a` / `b` / `c` | 16 / 12 / 8 / 9 |
| `books moves s` / `a` / `b` / `c` | 50 / 22 / 23 / 4 |
| `books passive a` / `b` / `c` | 1 / 1 / 3 |
| `books light a` | 4 |
| `books skill b` | 52 |
| `books internal s 2` | 16 книг по 2 штуки |

Больше одной книги каждого вида не нужно — используется всё равно одна. Старый вариант `books S [кол-во] [internal|moves]` тоже работает. Список книг берётся из `SectResources\item_catalog.txt` — он уже лежит в этом репозитории.

### WorkMod — рабочие статы: скорости, бонусы и шансы работ
| Команда | Что делает |
|---|---|
| `work [#номер или имя]` | показать скорости, бонусы и шансы работ |
| `work <N> [#номер или имя]` | поднять все рабочие статы до N (скорости в %, напр. 999 = 999%); бонусы выхода не выше 999 |
| `work on [N]` / `work off` | держать статы не ниже N, без числа — 9999 (раз в 2 с: игра постоянно пересчитывает скорости обратно) |
| `work reset` | вернуть значения, бывшие до изменений (в пределах текущего запуска игры) |

Стройка, добыча, готовка, разделка, ремесло, ферма, лечение, хирургия, эликсиры, варка, плавка, исследования, чтение, животные, искусство, ремонт, разборка, переговоры, торг, общение. Токсичность готовки не трогается.

> При очень быстрой стройке ученик может оказаться внутри только что построенной стены. Вытащить его: кнопка **Respawn** в окне персонажа (штатная функция игры).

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
| `popul [N \| set N]` | население ваших городов (без числа — показать текущее и максимум) |
| `order [N \| set N]` | безопасность (Security) ваших городов, 0–100 |
| `members [N]` | лимит учеников секты (без числа — показать); после загрузки сохранения ввести снова |

> Команды с числом **прибавляют** его (`rep 4500` при 460 = 4960). Точное значение ставят только варианты с `set`.
> Не ставьте огромные значения (сотни тысяч и больше) — игра может падать.

### Окно (GUI) — EasternEraMods.exe
Окно в стиле DOS-терминала со всеми основными командами (флажки, поля, кнопки, выдача предметов из списка, книги, лог).
1. Положите `gui\EasternEraMods.exe` в `<папка игры>\EasternEra\Binaries\Win64\` (рядом с exe игры) или в корень папки игры (рядом с `EasternEra.exe`). Нужен мод `GuiBridge` (входит в папку `ue4ss`).
2. **Сначала запустите игру, потом окно.** Игру запускайте через Steam или `EasternEra.exe` в корне папки игры, **не** напрямую `EasternEra\Binaries\Win64\EasternEra-Win64-Shipping.exe` — при прямом запуске окно не подключается (`connection lost`). Строка состояния: `GAME: OFF` → `GAME: ON // BRIDGE: NO` → `GAME: CONNECTED`; кнопки работают только при CONNECTED.
3. **NEWGAME MAX** держите отмеченным постоянно: окно применит его ещё в главном меню, и при нажатии New Game очки и лимит союзников уже будут новыми. Экран создания считывает значения при открытии — если флажок отмечен уже на нём, вернитесь в главное меню (Previous) и снова нажмите New Game.
4. При загрузке (смена карты, загрузка сохранения) окно на время теряет связь (`GAME: ON // BRIDGE: NO`) — это нормально, связь возвращается сама. Все опции при этом выключаются — это сделано специально, чтобы моды не работали во время загрузки и игра не падала.
5. Галка = режим реально включён. Перед каждой сменой карты (выход в меню, загрузка сохранения) мост выключает все режимы, и окно снимает галки (кроме NEWGAME MAX) — моды не работают во время загрузки. После загрузки включайте нужное заново. При закрытии окна все режимы в игре тоже выключаются. Настройки и положение окна — в реестре (`HKCU\Software\EasternEraModsGUI`), файлов окно не создаёт.
6. **Переходы с экраном загрузки внутри игры (в город, на поле боя, обратно на карту мира — например, `Return to World` после захвата города) окно само не замечает.** Перед таким переходом закройте окно — при закрытии все режимы выключаются; после загрузки откройте его снова. С включёнными режимами игра на таком переходе может упасть.
7. Обмен с игрой — `ue4ss\Mods\GuiBridge\cmd.txt` и `out.txt` (не больше 10 строк). Консоль `~` работает как раньше.
Требования: **.NET Framework 4.8** — уже встроен в Windows 10/11 (на Windows 7/8.1 установить с сайта Microsoft). Для запуска больше ничего не нужно, готовый `gui\EasternEraMods.exe` лежит в репозитории.
Пересобрать (только если меняете исходник; Visual Studio и .NET SDK не нужны, компилятор есть в Windows): `C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe /target:winexe /win32icon:EasternEraMods.ico /out:EasternEraMods.exe EasternEraMods.cs`.

### Удаление
Удалите папки модов из `ue4ss\Mods` (или `dwmapi.dll`, чтобы отключить UE4SS целиком). Делайте резервные копии сохранений.


### Ответственность
Всё «как есть». Автор не несёт ответственности ни за что, включая пожар в помещении, где стоит ПК с этим модом.

---

## English

### Install
1. Download UE4SS v4.0.0 (`zDEV-UE4SS_v4.0.0.zip`): https://github.com/UE4SS-RE/RE-UE4SS/releases
2. Extract into `<game>\EasternEra\Binaries\Win64\` (`dwmapi.dll` and the `ue4ss` folder next to the game exe).
3. Copy this repository's `ue4ss` folder there (merge folders).
4. Tip: set `Keybinds : 0` in `ue4ss\Mods\mods.txt`.
5. Start the game, load a save, open the console with `~`.

### Commands
- **ImmortalSect:** `immortal on|off|status` — own disciples cannot die (sparring and tournaments included).
- **SectResources:** `items`; `give <ID|part of name> [count=20] [disciple]` — everything arrives at the post (or your own trading area, if you have one); with a disciple name, resources go to that disciple's backpack. IDs: `SectResources\item_catalog.txt` — not part of the game or UE4SS; it was extracted from the game's data tables (v1.3.8) and ships only with this repository. Without it `give` works with exact IDs only. IDs may change after a game update.
- **QiMod:** `qimax <n>|off`, `qifill [n]`, `qiinfo list|all|<n|name>`, `fastbreak [x]|off`, `artauto on|off`, `artstep [n|name]`, `artfill <N> [#n|name]`, `artdiag <n>`. Breakthroughs (talents) are done manually in the Foundation window.
- **StatsMod:** `skills [level] [#n|name]` (10 life skills, keep ≤ ~22), `needs` (fill needs once), `needs on|off` (keep them full every 5 s — disciples work around the clock; turn it on before they go to sleep, those already asleep finish sleeping). Note: Skills are raised only for current disciples — run `skills <level>` again for every new disciple, or keep SKILLS ticked in the window; the same for `qifill` and a one-off `work <N>`; `needs on`, `work on`, `qimax` pick new disciples up by themselves.
- **NoSpend:** `nospend on|off` — building and crafting do not consume resources (NO SPEND in the window). Builders still carry the pile from storage to the site, but nothing is used up — the pile stays next to the building and the total stays the same; like Unlimited Item Use in Cheat Happens. `nospend status`. Fallback: `nospend post on|off` — what was spent comes back by post every 5 s.
- **NewGameMod:** order: press **New Game** → `newgame max` in the console → back to the main menu → **New Game** again (the creation screen reads the points when it opens) — `newgame` (show), `newgame max` (resource 9999, script 9999, skill points 500, team 15, traits 5), `newgame <res|script|skill|team|traits> <n> ...`.
- **BooksMod:** `books <internal|moves|passive|light|skill|all> <s a b c> [count=1]` — every book of that type and tiers to the post (or your own trading area), e.g. `books internal s`, `books moves a 2`, `books skill b`; `booksdel <type> <tiers> <count>` or `booksdel <book ID> <count>` removes copies. One copy per book is enough. Uses `SectResources\item_catalog.txt` (ships with this repository).
- **WorkMod:** `work [#n|name]` (show), `work <N> [#n|name]` (raise work speeds/bonuses/success rates to N; speeds are percent, 999 = 999%; bonus output capped at 999), `work on [N=9999]|off` (refreshed every 2 s — the game keeps recalculating speeds), `work reset`. With very fast construction a disciple can end up inside a new wall — use the game's **Respawn** button in the character window.
- **CoinMod:** `coin [N|set N]` (town treasury, pays for buildings), `prosper <N>`, `cityup`, `slots [N]`, `fcoin [N|set N]` (player coins), `rep <N>` (sect reputation), `pcoin [N|set N]` (personal money), `popul [N|set N]` (population of your towns; without a number shows current and max), `order [N|set N]` (Security of your towns, 0–100), `members [N]` (sect disciple limit; enter again after loading a save). Commands with a number **add** it (`rep 4500` at 460 = 4960). Only the `set` variants set an exact value. Avoid huge values (hundreds of thousands and more) — the game may crash.

### GUI
`gui\EasternEraMods.exe` — a DOS-terminal style window with the main commands. Put it next to the game exe (`EasternEra\Binaries\Win64`) or into the game root folder, keep the `GuiBridge` mod enabled. **Start the game first, then the window.** Launch the game through Steam or `EasternEra.exe` in the game root folder, **not** `EasternEra\Binaries\Win64\EasternEra-Win64-Shipping.exe` directly — started that way the window does not connect (`connection lost`); buttons work when the status line says `GAME: CONNECTED`. While a map loads the window loses the connection for a while (`GAME: ON // BRIDGE: NO`) — that is normal, it comes back by itself. All options are switched off then on purpose, so no mod runs during loading and the game does not crash. A tick means the mode is really on. Before every map change the bridge switches all modes off and the window clears the ticks (except NEWGAME MAX); switch what you need on again after loading. Closing the window also switches all modes off in the game. **Loading-screen transitions inside the game (into a city, onto a battlefield, back to the world map — e.g. `Return to World` after taking a city) are not detected by the window:** close the window before such a transition (closing switches all modes off) and open it again after loading; with modes on the game can crash there. Keep **NEWGAME MAX** ticked all the time: it is applied in the main menu, before you press New Game (the creation screen reads the values when it opens; if you tick it there, go back to the main menu and press New Game again). Settings live in the registry (`HKCU\Software\EasternEraModsGUI`), no files are created. Requires **.NET Framework 4.8** — built into Windows 10/11 (install it from Microsoft on Windows 7/8.1); nothing else is needed, the ready `gui\EasternEraMods.exe` is in the repository. Rebuild (only if you change the source; no Visual Studio or .NET SDK needed, the compiler ships with Windows): `C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe /target:winexe /win32icon:EasternEraMods.ico /out:EasternEraMods.exe EasternEraMods.cs`.

### Disclaimer
Everything is provided "as is". The author is not responsible for anything, including a fire in the room where the PC running this mod is located.

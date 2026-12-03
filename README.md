# pi_home

Домашние помощники на [pi](https://pi.dev) и DeepSeek — для разных людей, **в одном репозитории**.
Общий код лежит в `core/`, у каждого человека небольшой профиль в `profiles/`. Всё в одной ветке `main`,
веток «на человека» нет.

```
core/
  extensions/   web (поиск и чтение страниц, запасной Bing), files, ask, guard, sync, pi_home_update
  skills/       memory, review, toolmaking
  template/     заготовка рабочей папки ~/agent_home
profiles/
  oleg/         Mac, базовый помощник: + навык elektro
  dima/         Mac, таблицы: + навык tables (pandas, Excel)
  igor/         Windows, 3D: web + inspect_model (tools3d), zip-установщик
  roman/        Windows 7/10/11 и сервер: музыкальный наставник (Ableton, мост, свои расширения, update.ps1)
scripts/        check_profiles.sh, check_migration.sh, build_igor_zip.sh, probe_tools.ts
install.sh      установка на Mac: bash install.sh [oleg|dima]
```

Профиль — это свой `package.json` (`profiles/<имя>/package.json`) со ссылками на `../../core/...` и на свои
расширения и навыки. Общее правится один раз в `core/` и попадает ко всем.

## Установка

| Кто | Система | Команда |
|---|---|---|
| Олег | Mac | `bash -c "$(curl -fsSL https://raw.githubusercontent.com/rthw/pi_home/main/install.sh)"` (без аргумента = профиль `oleg`) |
| Дима | Mac | `bash -c "$(curl -fsSL https://raw.githubusercontent.com/rthw/pi_home/main/install.sh)" pi_home dima` — или старая команда с `rthw/pi_dima/main/install.sh`, она делает то же |
| Игорь | Windows 10 | zip из `scripts/build_igor_zip.sh` (плоская раскладка, как раньше) → `install.ps1`; запуск — `Igor3D.cmd` |
| Роман | Windows 7/10/11 | `$env:MM_KEY='<ключ>'; irm https://raw.githubusercontent.com/rthw/pi_home/<roman-vX.Y.Z>/profiles/roman/install.ps1 \| iex` (ссылку со свежим тегом печатает `profiles/roman/tools/invite.sh`) |

`install.sh` ставит pi, GitHub CLI, просит войти в GitHub, создаёт приватный `agent_home` (на втором компьютере
забирает его), ставит пакет профиля и команду `agent`. Повторный запуск — обновление, записи и ключ не трогаются.
Дальше один раз: `agent` → `/login` → DeepSeek → ключ (установщик спросит ключ сам).

Как профиль попадает в pi: `oleg` — корневой пакет репозитория (`pi install git:github.com/rthw/pi_home`),
остальные — подпапка. pi ставит git-пакет только из корня, поэтому `install.sh` держит клон
в `~/.local/share/pi_home/repo` и ставит `profiles/<имя>` по локальному пути. Свежесть клона раз в сутки проверяет
`core/extensions/pi_home_update.ts`.

## Как обновлять

- **oleg**: `pi update` (или повторить команду установки).
- **dima**: повторить команду установки; клон сам обновляется раз в сутки, новый код — со следующего запуска.
- **igor**: собрать свежий zip (`scripts/build_igor_zip.sh`) и запустить `install.ps1`.
- **roman**: ярлык «Обновить агента» / тул `mentor_update` — берёт последний тег `roman-vX.Y.Z`
  (`Get-LatestStableTag`; прежние `vX.Y.Z` тоже понимает). Выпуск: `profiles/roman/tools/release.sh X.Y.Z --yes`.

## Теги

`roman-vX.Y.Z` — версии профиля roman; первая — `roman-v0.2.0`. Старые `v0.1.x` остались только в music_mentor (в pi_home не переносились: раскладка другая, `update` понимает оба вида).
Остальные профили живут на `main` без тегов.

## Старые репозитории

- `rthw/pi_dima` — **переехал** в профиль `dima`. Последний коммит: `install.sh` запускает установщик pi_home,
  расширение `migrate_to_pi_home` само перепривязывает пакет pi на `profiles/dima`.
- `rthw/music_mentor` — **переехал** в профиль `roman`. Последний тег `v0.1.6` — переходный: его `update.ps1`
  перепривязывает `origin` приложения на `rthw/pi_home` и дальше обновляет оттуда. Новых версий там не будет.
- Ветка `igor-3d` в этом репозитории — старая раскладка Игоря, больше не развивается.

История pi_dima и music_mentor сохранена в `git log` этого репозитория.

## Проверки

```sh
scripts/check_profiles.sh                 # pi в чистом HOME на каждом профиле: свои тулы и навыки
scripts/check_migration.sh                # старые установки pi_dima и music_mentor → pi_home
cd profiles/roman && node --test tests/*.test.ts   # тесты roman (206, включая installer и win7_installer с docker)
```

## Что умеет базовый помощник (oleg, dima)

Спрашивать, искать в интернете, вести записи, разбирать папки с файлами. Записи синхронизируются через GitHub.
Примеры: «Найди, какие документы нужны для замены прав в 2026, со ссылками», «Запомни: давление утром 130/85»,
«Разбери папку Загрузки: дубли и мусор — в Корзину». Внутри pi: `/model`, `/sync`, `/reload`, `/new`.

## Безопасность — честно

Агент не заперт в папке: он может выполнить команду где угодно. Защита — подтверждение опасных действий
(`core/extensions/guard.ts`) и удаление только в Корзину. **Включите Time Machine** и не держите важное в единственном
экземпляре. Фото и видео в `agent_home` на GitHub не уходят (`.gitignore`). Ключи DeepSeek в репозитории не хранятся.

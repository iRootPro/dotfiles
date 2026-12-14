# Pi coding agent setup

Личный reproducible слой для [pi.dev](https://pi.dev). В репозитории хранится только non-secret часть конфигурации.

## Что хранится

- `pi/agent/settings.template.json` — шаблон `~/.pi/agent/settings.json` с проверенными pinned пакетами.
- `pi/agent/AGENTS.md` — глобальные инструкции для Pi-сессий.
- `pi/agent/extensions/` — локальные расширения Pi.
- `pi/agent/extensions/workmux-status.ts` — передаёт Workmux статусы задачи (`working`, `waiting`, `done`).
- `pi/agent/skills/` — личные skills без секретов.
- `pi/agent/skills/LICENSE-mattpocock.txt` — лицензия четырёх адаптированных skills `pi-*`.
- `pi/agent/prompts/` — prompt templates (`/wr`, `/review-diff`, `/research-note`, `/telegram-draft`, `/browser-qa`).
- `pi/agent/intercom/config.json` — safe config для `pi-intercom`.
- `pi/agent/themes/dotfiles-light.json` — светлая тема.
- `scripts/pi-sync.sh` — backup/restore non-secret Pi config.

## Что не хранить в git

- `~/.pi/agent/auth.json`
- `~/.pi/agent/sessions/`
- `~/.pi/agent/npm/` и `~/.pi/agent/git/`
- `~/.pi/youtube_credentials/`
- `~/.pi/web-search.json`, если там API keys или browser-cookie настройки
- OAuth/API tokens, cookies, provider keys
- временные subagent artifacts и exported sessions с чувствительным контекстом

## Установка / восстановление

Этот набор рассчитан на **Pi 1.3.0** и **Node.js 24+**. На новой машине
сначала установи Pi:

```bash
npm install -g --ignore-scripts @earendil-works/pi-coding-agent@1.3.0
pi --version
```

```bash
# Из корня dotfiles
./scripts/pi-sync.sh --dry-run restore
./scripts/pi-sync.sh restore
```

Скрипт:

1. создаёт нужные директории в `~/.pi/agent`;
2. объединяет extensions, skills, prompts, themes, глобальный `AGENTS.md` и выбранные конфиги;
3. если `~/.pi/agent/settings.json` отсутствует — создаёт его из template;
4. исключает auth, sessions, package caches, логи и credentials.

Файлы с совпадающими путями могут обновиться. Файлы, которые есть только
в каталоге назначения, сохраняются в обоих направлениях.

Restore не устанавливает npm-пакеты. После него установи
[закреплённые версии ниже](#текущий-пакетный-стек) и проверь `pi list`.
Для работающей установки это не обязательное обновление.

```bash
pi list
pi --version
```

## Backup текущей non-secret конфигурации

```bash
./scripts/pi-sync.sh --dry-run backup
./scripts/pi-sync.sh backup
```

Копирует non-secret Pi assets из `~/.pi/agent` в `pi/agent/`. Секреты, package caches и sessions не копируются.
Исключения проверяют имена путей. Перед коммитом проверь содержимое изменений,
особенно локальные настройки разрешений и сгенерированные файлы расширений.

## Текущий пакетный стек

Версии в `settings.template.json` закреплены для прямых зависимостей.
Транзитивные пакеты npm при этом не фиксируются. Рабочий `settings.json`
может использовать другой набор.

| Пакет | Версия | Зачем |
|---|---|---|
| `@plannotator/pi-extension` | `0.28.17` | визуальный review планов и кода |
| `pi-subagents` | `0.80.0` | роли, параллельные и асинхронные задачи |
| `@devkade/pi-plan` | `0.2.2` | read-only `/plan` |
| `@sentiolabs/pi-frontend-design` | `0.1.1` | frontend/UI; требует Node.js 24+ |
| `pi-web-access` | `0.39.0` | поиск и чтение веб-страниц и медиа |
| `pi-codex-image-gen` | `0.2.0` | генерация изображений через Codex login |
| `pi-chrome-dev-tools` | `0.1.0` | Chrome с persistent profile и AX tools |
| `pi-playwright` | `0.1.2` | браузерные проверки |
| `pi-intercom` | `0.17.0` | связь Pi-сессий |
| `pi-skill-palette` | `2.2.0` | выбор skills |
| `@gotgenes/pi-permission-system` | `40.2.0` | политика allow/ask/deny |
| `@juicesharp/rpiv-ask-user-question` | `2.13.5` | структурные вопросы |
| `@juicesharp/rpiv-btw` | `2.13.5` | побочные вопросы через `/btw` |
| `pi-markdown-preview` | `0.21.4` | предпросмотр и экспорт Markdown |
| `pi-youtube-tools` | `0.1.13` | поиск, метаданные и транскрипты YouTube |
| `pi-lens` | `4.4.3` | LSP и диагностика |
| `@upstash/context7-pi` | `0.1.2` | документация библиотек |
| `@juicesharp/rpiv-todo` | `2.13.5` | список задач |
| `pi-hud` | `0.9.5` | статус проекта, контекста и агентов |

На новой машине после restore установи пакеты следующим блоком. `save_exact`
нужен, чтобы npm не сохранял диапазоны `^version` вместо точных версий.

```bash
(
  set -e
  export npm_config_ignore_scripts=true
  export npm_config_save_exact=true
  pi install npm:@plannotator/pi-extension@0.28.17
  pi install npm:pi-subagents@0.80.0
  pi install npm:@devkade/pi-plan@0.2.2
  pi install npm:@sentiolabs/pi-frontend-design@0.1.1
  pi install npm:pi-web-access@0.39.0
  pi install npm:pi-codex-image-gen@0.2.0
  pi install npm:pi-chrome-dev-tools@0.1.0
  pi install npm:pi-playwright@0.1.2
  pi install npm:pi-intercom@0.17.0
  pi install npm:pi-skill-palette@2.2.0
  pi install npm:@gotgenes/pi-permission-system@40.2.0
  pi install npm:@juicesharp/rpiv-ask-user-question@2.13.5
  pi install npm:@juicesharp/rpiv-btw@2.13.5
  pi install npm:pi-markdown-preview@0.21.4
  pi install npm:pi-youtube-tools@0.1.13
  pi install npm:pi-lens@4.4.3
  pi install npm:@upstash/context7-pi@0.1.2
  pi install npm:@juicesharp/rpiv-todo@2.13.5
  pi install npm:pi-hud@0.9.5
)
```

## Обновления

Проверить последнюю версию:

```bash
pi --version
python3 - <<'PY'
import urllib.request
print(urllib.request.urlopen('https://pi.dev/api/latest-version', timeout=10).read().decode())
PY
```

Обновить Pi и rolling packages вручную:

```bash
pi update --self
pi update --extensions
pi list
```

Если хочешь reproducible config — обновляй версии в `settings.template.json` после проверки. Если хочешь rolling updates — оставляй live `settings.json` без `@version`.

## Рекомендуемый workflow

### Маленькие задачи

Обычная небольшая задача:

```text
Исправь баг X, проверь тестом, кратко покажи diff.
```

Или шаблон:

```text
/wr Исправь баг X
```

### Средние изменения

```text
/plan Добавь feature X
```

После approve:

```text
Реализуй approved plan. После реализации запусти reviewer subagent на diff.
```

### Большие / рискованные изменения

```text
Ask oracle to challenge this plan before we edit anything.
```

Потом:

```text
Have worker implement the approved plan. Then run parallel reviewers: correctness, tests, unnecessary complexity. Apply only fixes that make sense.
```

### Frontend

```text
/frontend-design Сделай страницу X
/browser-qa http://localhost:3000
```

### Research / не код

```text
/research-note <topic>
/telegram-draft <topic>
```

## Локальные команды и шаблоны

- `/gitinfo` — toggle/refresh Git status widget.
- `/plannotator` — plan review UI.
- `/plannotator-review` — browser code review UI.
- `/plannotator-annotate <file>` — annotate markdown/spec.
- `/plan` — read-only plan mode с approval handoff.
- `/frontend-design` — frontend design prompt/skill.
- `/skill` — skill palette.
- `/intercom` или `Alt+M` — отправить сообщение другой Pi-сессии.
- `/btw <question>` — side question без записи в основной transcript.
- `/preview`, `/preview --browser`, `/preview-pdf <file>` — Markdown/LaTeX/diff/code preview/export.
- `/wr` — finish current task end-to-end.
- `/review-diff` — review current diff.
- `/research-note` — research → Obsidian-ready note.
- `/telegram-draft` — draft Telegram post через personal workflow.
- `/browser-qa` — browser QA for URL/app.

## Browser/video dependencies

Для полного `pi-web-access` video/frame workflow и `pi-markdown-preview` нужны system tools:

```bash
brew install ffmpeg yt-dlp pandoc
```

Они включены в `Brewfile`. PDF export в `pi-markdown-preview` дополнительно требует LaTeX engine, например MacTeX, если нужен именно PDF.

## Safety заметки

- Pi packages/extensions имеют полный доступ к системе: ставить только trusted packages.
- В YOLO проверять `git status --short` перед широкими правками.
- `pi-permission-system` настроен в `pi/agent/extensions/pi-permission-system/config.json`: secrets и Pi auth/sessions закрыты, destructive bash commands спрашивают или блокируются, external directories спрашивают.
- Для опасных решений использовать `/plan`, `oracle` или reviewer subagents.
- Перед public video upload проверять metadata и privacy; default upload должен быть осознанным.
- `habit-monthly-report` ходит в production DB — подтверждать такие запросы явно.
- Периодически запускать `./cleanup.sh`: он показывает размер `~/.pi/agent/sessions`, но ничего не удаляет.

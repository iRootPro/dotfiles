# Pi coding agent setup

Личный reproducible слой для [pi.dev](https://pi.dev). В репозитории хранится только non-secret часть конфигурации.

## Что хранится

- `pi/agent/settings.template.json` — шаблон `~/.pi/agent/settings.json` с проверенными pinned пакетами.
- `pi/agent/AGENTS.md` — глобальные инструкции для Pi-сессий.
- `pi/agent/extensions/` — локальные расширения Pi.
- `pi/agent/skills/` — личные skills без секретов.
- `pi/agent/prompts/` — prompt templates (`/wr`, `/review-diff`, `/research-note`, `/telegram-draft`, `/browser-qa`).
- `pi/agent/intercom/config.json` — safe config для `pi-intercom`.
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

После восстановления:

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

## Текущий пакетный стек

Пакеты в `settings.template.json` pinned для воспроизводимости. Live `~/.pi/agent/settings.json` может быть rolling, если пакеты установлены без `@version`.

| Пакет | Зачем |
|---|---|
| `@plannotator/pi-extension` | визуальный plan review, code review, markdown annotation |
| `pi-subagents` | `scout`/`researcher`/`planner`/`worker`/`reviewer`/`oracle`, chains, parallel, async |
| `@devkade/pi-plan` | быстрый read-only `/plan` с approval handoff |
| `@sentiolabs/pi-frontend-design` | качественные frontend/UI задачи |
| `pi-web-access` | web search, fetch, GitHub clone, PDFs, YouTube/local video understanding |
| `pi-codex-image-gen` | raster image generation через Codex login |
| `pi-chrome-dev-tools` | живой Chrome с persistent profile и AX snapshot tools |
| `pi-playwright` | repeatable browser QA через Playwright skill |
| `pi-intercom` | 1:1 связь между Pi-сессиями и supervisor bridge для subagents |
| `pi-skill-palette` | явный выбор skills через `/skill` palette |
| `@gotgenes/pi-permission-system` | allow/ask/deny policy для tools, bash, paths, MCP и subagents |
| `@juicesharp/rpiv-ask-user-question` | структурные clarifying questions вместо свободного guessing |
| `@juicesharp/rpiv-btw` | side questions через `/btw` без загрязнения основной беседы |
| `pi-markdown-preview` | rendered preview/export для Markdown, LaTeX, diff и code файлов |

Установить вручную на новой машине, если не используешь template restore:

```bash
pi install npm:@plannotator/pi-extension@0.20.3
pi install npm:pi-subagents@0.28.0
pi install npm:@devkade/pi-plan@0.2.2
pi install npm:@sentiolabs/pi-frontend-design@0.1.1
pi install npm:pi-web-access@0.10.7
pi install npm:pi-codex-image-gen@0.1.10
pi install npm:pi-chrome-dev-tools@0.1.0
pi install npm:pi-playwright@0.1.1
pi install npm:pi-intercom@0.6.0
pi install npm:pi-skill-palette@1.1.0
pi install npm:@gotgenes/pi-permission-system@16.2.1
pi install npm:@juicesharp/rpiv-ask-user-question@1.20.0
pi install npm:@juicesharp/rpiv-btw@1.20.0
pi install npm:pi-markdown-preview@0.10.0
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

Обычный YOLO:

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

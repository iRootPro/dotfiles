# Hotkeys

Короткая шпаргалка по основным хоткеям. Если забываешь команду, открой
`Cmd+Shift+P` и ищи по словам `browser`, `window`, `session`, `doctor`.

## Daily

| Хоткей | Действие |
|--------|----------|
| `Alt+B` | Открыть qutebrowser справа или переключиться терминал ↔ браузер |
| `Cmd+/` | Searchable hotkey overlay |
| `Cmd+Shift+P` | Command palette |
| `Cmd+T` | Новое tmux-окно |
| `Cmd+W` | Smart close: pane → window → session |
| `Cmd+O` | Выбрать tmux/sesh-сессию; внутри: `Ctrl+N` сохранить текущий проект, `Ctrl+X` убрать local bookmark |
| `Cmd+P` | Выбрать tmux-окно |
| `Cmd+Shift+P`, search `move window` | Перенести текущее tmux-окно в другую сессию |
| `Cmd+Shift+N` | New agent wizard: выбрать агента и описать задачу |
| `Cmd+Shift+A` | Agent Center: dashboard workmux |
| `Cmd+Shift+G` | Перейти к агенту, который закончил или ждёт |
| `Cmd+S` | Сохранить в Neovim |

## Browser Sidecar

| Хоткей | Действие |
|--------|----------|
| `Alt+B` | Открыть/toggle qutebrowser sidecar |
| `Alt+Shift+]` | Дать больше места браузеру |
| `Alt+Shift+[` | Дать больше места терминалу |
| `Alt+Shift+Backslash` | Сбросить split терминал/браузер |
| `Alt+Shift+R` | Fallback для browser toggle |

Внутри qutebrowser:

| Хоткей | Действие |
|--------|----------|
| `o` | Открыть URL в текущей вкладке |
| `t` | Открыть URL в новой вкладке |
| `d` | Закрыть вкладку |
| `J` / `K` | Следующая / предыдущая вкладка |
| `H` / `L` | Назад / вперёд |
| `j` / `k` | Скролл вниз / вверх |
| `q` или `Ctrl+Q` | Закрыть браузер |

## Windows

| Хоткей | Действие |
|--------|----------|
| `Alt+H/J/K/L` | Фокус окна влево/вниз/вверх/вправо |
| `Alt+Shift+H/J/K/L` | Swap окна |
| `Alt+Shift+Ctrl+H/J/K/L` | Warp/move окна |
| `Alt+F` | Fullscreen zoom текущего окна |
| `Alt+T` | Toggle float и центрировать окно |
| `Alt+G` | Toggle padding/gaps |

## Tmux Via Kitty

| Хоткей | Действие |
|--------|----------|
| `Cmd+E` | Сплит снизу |
| `Cmd+Shift+E` | Сплит справа |
| `Cmd+H/J/L` | Фокус tmux-pane влево/вниз/вправо |
| `Cmd+1-9` | Перейти на tmux-окно |
| `Cmd+[` / `Cmd+]` | Предыдущее / следующее tmux-окно |
| `Cmd+Shift+[` / `Cmd+Shift+]` | Переместить tmux-окно |
| `Cmd+Shift+P`, search `move window` | Move current tmux window to another session |
| `prefix M` | Workmux dashboard: статус параллельных агентных задач |
| `prefix G` | Перейти к последнему завершившемуся/ожидающему агенту |

## Apps

| Хоткей | Действие |
|--------|----------|
| `Alt+Shift+Z` | Фокус Kitty |
| `Alt+Shift+B` | Фокус Arc |
| `Alt+Shift+T` | Фокус Telegram |
| `Alt+Shift+M` | Фокус Mail |
| `Alt+Shift+W` | Фокус WhatsApp |

## Recovery

| Команда | Когда использовать |
|---------|--------------------|
| `dotfiles-qutebrowser-sidecar` | Вернуть/переоткрыть browser sidecar |
| `dotfiles-qutebrowser-sidecar --reset` | Сбросить ширину browser split |
| `skhd --reload` | Перечитать hotkeys после правки `.skhdrc` |
| `dotfiles doctor --summary` | Быстро проверить конфиг |

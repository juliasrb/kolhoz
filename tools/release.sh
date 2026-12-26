#!/usr/bin/env bash
# Скрипт автоматического расчёта и создания очередного релизного тега (SemVer).
#
# Правило мажорных релизов:
# - PATCH и MINOR релизы могут создаваться автоматически (включая ИИ-агентов с --agent).
# - Если между тегами обнаружены BREAKING CHANGE (MAJOR), скрипт:
#     * в режиме --agent (или без интерактивного терминала) завершается с кодом 42
#       и требует сначала спросить автора проекта;
#     * в интерактивном терминале задаёт автору вопрос перед созданием мажорного тега.
#
# Использование:
#   ./tools/release.sh --dry-run                 # Показать расчёт следующего тега и превью changelog
#   ./tools/release.sh --agent [--push]          # Режим для ИИ-агента (разрешает minor/patch, блокирует major без подтверждения)
#   ./tools/release.sh [--push]                  # Интерактивный запуск для автора
#   ./tools/release.sh --agent --confirm-major [--push]  # Только после явного согласия автора на MAJOR-релиз
#   ./tools/release.sh --agent --as-minor [--push]       # Если автор решил выпустить изменения как MINOR вместо MAJOR

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
cd "$REPO_ROOT"

DRY_RUN=0
AGENT_MODE=0
CONFIRM_MAJOR=0
DOWNGRADE_MINOR=0
PUSH_REMOTE=0
UPDATE_CHANGELOG=1

while (( $# > 0 )); do
    case "$1" in
        --dry-run|--check)
            DRY_RUN=1
            shift
            ;;
        --agent)
            AGENT_MODE=1
            shift
            ;;
        --confirm-major)
            CONFIRM_MAJOR=1
            shift
            ;;
        --as-minor)
            DOWNGRADE_MINOR=1
            shift
            ;;
        --push)
            PUSH_REMOTE=1
            shift
            ;;
        --no-changelog-commit)
            UPDATE_CHANGELOG=0
            shift
            ;;
        -h|--help)
            sed -n '2,18p' "$0" | sed 's/^# \?//'
            exit 0
            ;;
        *)
            echo "✖ Неизвестный аргумент: $1 (используйте --help)" >&2
            exit 2
            ;;
    esac
done

LAST_TAG=""
while IFS= read -r candidate; do
    [[ -z "$candidate" ]] && continue
    if git merge-base --is-ancestor "$candidate" HEAD 2>/dev/null; then
        LAST_TAG="$candidate"
        break
    fi
done < <(git tag -l 'v[0-9]*.[0-9]*.[0-9]*' --sort=-v:refname)

if [[ -z "$LAST_TAG" ]]; then
    CUR_MAJOR=0
    CUR_MINOR=0
    CUR_PATCH=0
    RANGE="HEAD"
else
    VER_CLEAN="${LAST_TAG#v}"
    IFS='.' read -r CUR_MAJOR CUR_MINOR CUR_PATCH <<<"$VER_CLEAN"
    RANGE="${LAST_TAG}..HEAD"
fi

# Собираем коммиты с момента последнего тега
COMMIT_COUNT=0
BUMP="patch"
BREAKING_COMMITS=()

while IFS= read -r -d $'\x1e' record; do
    record="${record#$'\n'}"
    [[ -z "$record" ]] && continue

    sha="${record%%$'\x1f'*}"
    rest="${record#*$'\x1f'}"
    subject="${rest%%$'\x1f'*}"
    body="${rest#*$'\x1f'}"
    if [[ "$rest" == "$subject" ]]; then
        body=""
    fi

    if [[ "$subject" =~ ^Merge\  ]] || [[ "$subject" =~ ^chore\(release\):\  ]]; then
        continue
    fi

    COMMIT_COUNT=$((COMMIT_COUNT + 1))

    cc_re='^([a-z]+)(\(([^)]+)\))?(!)?:[[:space:]]+(.+)$'
    type=""
    bang=""
    if [[ "$subject" =~ $cc_re ]]; then
        type="${BASH_REMATCH[1]}"
        bang="${BASH_REMATCH[4]}"
    fi

    if [[ "$bang" == "!" ]] || grep -Eq '^BREAKING[ -]CHANGE:' <<<"$body"; then
        BUMP="major"
        BREAKING_COMMITS+=("${sha} ${subject}")
    elif [[ "$BUMP" != "major" ]]; then
        if [[ "$type" == "feat" ]]; then
            BUMP="minor"
        elif [[ -z "$LAST_TAG" && -z "$type" ]]; then
            # Для самого первого релиза, если в истории есть старые до-конвенционные фичи, стартуем с v0.1.0
            BUMP="minor"
        fi
    fi
done < <(git log "$RANGE" --format=$'%h\x1f%s\x1f%b\x1e')

if (( COMMIT_COUNT == 0 )); then
    echo "ℹ Нет новых коммитов после тега ${LAST_TAG:-<none>}. Новый релиз не требуется."
    exit 0
fi

EffectiveBump="$BUMP"
if [[ "$BUMP" == "major" && "$DOWNGRADE_MINOR" -eq 1 ]]; then
    EffectiveBump="minor"
fi

case "$EffectiveBump" in
    major)
        NEXT_MAJOR=$((CUR_MAJOR + 1))
        NEXT_MINOR=0
        NEXT_PATCH=0
        ;;
    minor)
        NEXT_MAJOR=$CUR_MAJOR
        NEXT_MINOR=$((CUR_MINOR + 1))
        NEXT_PATCH=0
        ;;
    patch)
        NEXT_MAJOR=$CUR_MAJOR
        NEXT_MINOR=$CUR_MINOR
        NEXT_PATCH=$((CUR_PATCH + 1))
        ;;
esac

NEXT_TAG="v${NEXT_MAJOR}.${NEXT_MINOR}.${NEXT_PATCH}"
ALT_MINOR_TAG="v${CUR_MAJOR}.$((CUR_MINOR + 1)).0"

echo "Текущий тег      : ${LAST_TAG:-нет (первый релиз)}"
echo "Новых коммитов   : ${COMMIT_COUNT}"
echo "Тип изменений    : ${BUMP^^}$( [[ "$EffectiveBump" != "$BUMP" ]] && printf ' -> %s (по решению автора)' "${EffectiveBump^^}" || true )"
echo "Следующий тег    : ${NEXT_TAG}"
echo ""

NOTES="$("${SCRIPT_DIR}/generate_changelog.sh" HEAD "${LAST_TAG}" --title "${NEXT_TAG}")"
echo "--- Превью Changelog ---"
echo "$NOTES"
echo "------------------------"

if (( DRY_RUN == 1 )); then
    if [[ "$BUMP" == "major" && "$CONFIRM_MAJOR" -eq 0 && "$DOWNGRADE_MINOR" -eq 0 ]]; then
        echo ""
        echo "⚠ ВНИМАНИЕ: Обнаружены критические изменения (MAJOR)."
        echo "  ИИ-агент обязан спросить автора перед созданием мажорного тега ${NEXT_TAG}."
    fi
    exit 0
fi

# Проверка чистоты рабочей директории перед созданием тега
if [[ -n "$(git status --porcelain)" ]]; then
    echo "✖ Ошибка: рабочая директория содержит незакоммиченные изменения. Сначала закоммитьте или уберите их." >&2
    exit 1
fi

if git rev-parse "$NEXT_TAG" >/dev/null 2>&1; then
    echo "✖ Ошибка: тег ${NEXT_TAG} уже существует." >&2
    exit 1
fi

# Защита на MAJOR-релиз
if [[ "$BUMP" == "major" && "$CONFIRM_MAJOR" -eq 0 && "$DOWNGRADE_MINOR" -eq 0 ]]; then
    echo "" >&2
    echo "⚠ Обнаружены критические изменения (BREAKING CHANGE), требующие MAJOR-релиза (${NEXT_TAG}):" >&2
    for bc in "${BREAKING_COMMITS[@]}"; do
        echo "  - ${bc}" >&2
    done
    echo "" >&2

    if (( AGENT_MODE == 1 )) || [[ ! -t 0 ]]; then
        cat >&2 <<EOF
✖ ТРЕБУЕТСЯ ПОДТВЕРЖДЕНИЕ АВТОРА (код 42):
  Автоматическое создание мажорного релиза (${NEXT_TAG}) агентом запрещено правилами проекта.
  Спросите автора проекта:
    1) Выпустить мажорный релиз ${NEXT_TAG} -> после согласия запустите с --confirm-major
    2) Выпустить как минорный релиз ${ALT_MINOR_TAG} -> после ответа запустите с --as-minor
    3) Отменить выпуск релиза.
EOF
        exit 42
    fi

    read -r -p "Сделать мажорный релиз ${NEXT_TAG}? [y = да (${NEXT_TAG}) / m = минорный (${ALT_MINOR_TAG}) / N = отмена]: " answer
    case "${answer}" in
        [yY]|[yY][eE][sS]|[дД]|[дД][аА])
            ;;
        [mM]|[мМ])
            NEXT_TAG="$ALT_MINOR_TAG"
            NOTES="$("${SCRIPT_DIR}/generate_changelog.sh" HEAD "${LAST_TAG}" --title "${NEXT_TAG}")"
            ;;
        *)
            echo "Отменено автором."
            exit 1
            ;;
    esac
fi

# Обновляем CHANGELOG.md перед постановкой тега, чтобы файл в репозитории соответствовал тегу
if (( UPDATE_CHANGELOG == 1 )); then
    TMP_CL="$(mktemp)"
    {
        printf '# Changelog\n\n'
        printf 'Все заметные изменения проекта **Kolhoz** документируются в этом файле.\n'
        printf 'Формат основан на [Conventional Commits](https://www.conventionalcommits.org/) и [Semantic Versioning](https://semver.org/).\n\n'
        printf '%s\n\n' "$NOTES"
        if [[ -n "$LAST_TAG" ]]; then
            # Добавляем историю предыдущих тегов
            mapfile -t prev_tags < <(git tag -l 'v[0-9]*.[0-9]*.[0-9]*' --sort=-v:refname)
            for (( i = 0; i < ${#prev_tags[@]}; i++ )); do
                cur_t="${prev_tags[$i]}"
                older_t=""
                if (( i + 1 < ${#prev_tags[@]} )); then
                    older_t="${prev_tags[$((i + 1))]}"
                fi
                "${SCRIPT_DIR}/generate_changelog.sh" "$cur_t" "$older_t" --title "$cur_t"
                printf '\n'
            done
        fi
    } > "$TMP_CL"
    mv "$TMP_CL" CHANGELOG.md
    git add CHANGELOG.md
    git commit -m "chore(release): ${NEXT_TAG}"
fi

git tag -a "$NEXT_TAG" -m "Release ${NEXT_TAG}"$'\n\n'"${NOTES}"
echo "✔ Создан релизный тег ${NEXT_TAG}"

if (( PUSH_REMOTE == 1 )); then
    CURRENT_BRANCH="$(git rev-parse --abbrev-ref HEAD)"
    git push origin "$CURRENT_BRANCH"
    git push origin "$NEXT_TAG"
    echo "✔ Ветка ${CURRENT_BRANCH} и тег ${NEXT_TAG} отправлены в origin (CI запустит сборку релиза)."
else
    echo "ℹ Для отправки тега и запуска сборки в CI выполните: git push --follow-tags"
fi

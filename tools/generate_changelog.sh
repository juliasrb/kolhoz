#!/usr/bin/env bash
# Генератор списка изменений (Changelog) по истории Conventional Commits.
#
# Использование:
#   ./tools/generate_changelog.sh [target_ref] [prev_tag] [--title vX.Y.Z]
#   ./tools/generate_changelog.sh --full [output_file]
#
# Примеры:
#   ./tools/generate_changelog.sh v0.1.0
#   ./tools/generate_changelog.sh HEAD v0.1.0 --title v0.2.0
#   ./tools/generate_changelog.sh --full CHANGELOG.md

set -euo pipefail

render_section() {
    local heading="$1"
    local content="$2"
    if [[ -n "$content" ]]; then
        printf '### %s\n\n%s\n' "$heading" "$content"
    fi
}

find_previous_tag() {
    local current_ref="$1"
    local exclude_tag="${2:-}"
    local tag
    while IFS= read -r tag; do
        [[ -z "$tag" ]] && continue
        [[ "$tag" == "$exclude_tag" ]] && continue
        if git merge-base --is-ancestor "$tag" "$current_ref" 2>/dev/null; then
            printf '%s\n' "$tag"
            return 0
        fi
    done < <(git tag -l 'v[0-9]*.[0-9]*.[0-9]*' --sort=-v:refname)
    return 0
}

generate_range_notes() {
    local target_ref="${1:-HEAD}"
    local prev_tag="${2:-}"
    local title_override="${3:-}"

    local display_tag="$title_override"
    if [[ -z "$display_tag" ]]; then
        display_tag="$target_ref"
    fi

    if [[ -z "$prev_tag" ]]; then
        prev_tag="$(find_previous_tag "$target_ref" "$display_tag")"
    fi

    local range="$target_ref"
    if [[ -n "$prev_tag" ]]; then
        range="${prev_tag}..${target_ref}"
    fi

    local ref_date
    ref_date="$(git log -1 --format='%cs' "$target_ref" 2>/dev/null || date +%Y-%m-%d)"

    local breaking=""
    local features=""
    local fixes=""
    local patches=""
    local perf=""
    local assets=""
    local other=""

    local record
    while IFS= read -r -d $'\x1e' record; do
        # Убираем ведущие/замыкающие переводы строк
        record="${record#$'\n'}"
        [[ -z "$record" ]] && continue

        local sha="${record%%$'\x1f'*}"
        local rest="${record#*$'\x1f'}"
        local subject="${rest%%$'\x1f'*}"
        local body="${rest#*$'\x1f'}"
        if [[ "$rest" == "$subject" ]]; then
            body=""
        fi

        # Пропускаем merge-коммиты и автоматические релизные коммиты changelog
        if [[ "$subject" =~ ^Merge\  ]] || [[ "$subject" =~ ^chore\(release\):\  ]]; then
            continue
        fi

        local type=""
        local scope=""
        local bang=""
        local desc="$subject"
        local cc_re='^([a-z]+)(\(([^)]+)\))?(!)?:[[:space:]]+(.+)$'

        if [[ "$subject" =~ $cc_re ]]; then
            type="${BASH_REMATCH[1]}"
            scope="${BASH_REMATCH[3]}"
            bang="${BASH_REMATCH[4]}"
            desc="${BASH_REMATCH[5]}"
        fi

        local line
        if [[ -n "$scope" ]]; then
            line="- **${scope}**: ${desc} (\`${sha}\`)"
        else
            line="- ${desc} (\`${sha}\`)"
        fi

        local is_breaking=0
        if [[ "$bang" == "!" ]] || grep -Eq '^BREAKING[ -]CHANGE:' <<<"$body"; then
            is_breaking=1
        fi

        if (( is_breaking == 1 )); then
            breaking+="${line}"$'\n'
            continue
        fi

        case "$type" in
            feat)
                features+="${line}"$'\n'
                ;;
            fix)
                fixes+="${line}"$'\n'
                ;;
            patch|balance)
                patches+="${line}"$'\n'
                ;;
            perf)
                perf+="${line}"$'\n'
                ;;
            assets)
                assets+="${line}"$'\n'
                ;;
            *)
                other+="${line}"$'\n'
                ;;
        esac
    done < <(git log "$range" --format=$'%h\x1f%s\x1f%b\x1e')

    printf '## %s (%s)\n\n' "$display_tag" "$ref_date"

    if [[ -z "${breaking}${features}${fixes}${patches}${perf}${assets}${other}" ]]; then
        printf '_Нет пользовательских изменений._\n\n'
        return 0
    fi

    render_section "💥 Критические изменения (Breaking Changes)" "$breaking"
    render_section "✨ Новые возможности (Features)" "$features"
    render_section "🐛 Исправления ошибок (Bug Fixes)" "$fixes"
    render_section "🔧 Патчи и баланс (Patches & Balance)" "$patches"
    render_section "⚡ Производительность (Performance)" "$perf"
    render_section "🎨 Ассеты и контент (Assets)" "$assets"
    render_section "♻️ Прочие изменения (Maintenance)" "$other"
}

generate_full_changelog() {
    local out_file="${1:-}"
    local tmp_out
    tmp_out="$(mktemp)"

    {
        printf '# Changelog\n\n'
        printf 'Все заметные изменения проекта **Kolhoz** документируются в этом файле.\n'
        printf 'Формат основан на [Conventional Commits](https://www.conventionalcommits.org/) и [Semantic Versioning](https://semver.org/).\n\n'

        mapfile -t tags < <(git tag -l 'v[0-9]*.[0-9]*.[0-9]*' --sort=-v:refname)

        if (( ${#tags[@]} == 0 )); then
            generate_range_notes "HEAD" "" "Unreleased"
        else
            local i
            for (( i = 0; i < ${#tags[@]}; i++ )); do
                local current_tag="${tags[$i]}"
                local prev_tag=""
                if (( i + 1 < ${#tags[@]} )); then
                    prev_tag="${tags[$((i + 1))]}"
                fi
                generate_range_notes "$current_tag" "$prev_tag" "$current_tag"
            done
        fi
    } > "$tmp_out"

    if [[ -n "$out_file" ]]; then
        mv "$tmp_out" "$out_file"
    else
        cat "$tmp_out"
        rm -f "$tmp_out"
    fi
}

if [[ "${1:-}" == "--full" ]]; then
    shift
    generate_full_changelog "${1:-}"
    exit 0
fi

TARGET_REF="HEAD"
PREV_TAG=""
TITLE_OVERRIDE=""

positional=()
while (( $# > 0 )); do
    case "$1" in
        --title)
            TITLE_OVERRIDE="${2:-}"
            shift 2
            ;;
        -h|--help)
            sed -n '2,12p' "$0" | sed 's/^# \?//'
            exit 0
            ;;
        *)
            positional+=("$1")
            shift
            ;;
    esac
done

if (( ${#positional[@]} >= 1 )); then
    TARGET_REF="${positional[0]}"
fi
if (( ${#positional[@]} >= 2 )); then
    PREV_TAG="${positional[1]}"
fi

generate_range_notes "$TARGET_REF" "$PREV_TAG" "$TITLE_OVERRIDE"

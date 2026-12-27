#!/bin/zsh --no-rcs

# Unified action processor for Amphetamine Dose Alfred Workflow
# Handles inputs from ams_filter.js
# Inspired by the action_process.zsh from Caffeine Dose workflow

# --- Alfred Preferences ---
readonly TIME_FORMAT=${alfred_time_format:-0} # "0" = 12-hour, "1" = 24-hour
readonly START_NOTIFICATION=${start_notification:-0}
readonly END_NOTIFICATION=${end_notification:-0}
readonly DISPLAY_SLEEP_ALLOW=${display_sleep_allow:-false}
readonly APP_SESSION=${alfred_workflow_cache:-$HOME/Library/Caches/amphetamine-dose}/app-session

# --- Time Calculation Functions ---

# Calculate end time by adding minutes to current time
calculate_end_time() {
    local minutes=$1
    if [[ "$TIME_FORMAT" == "0" ]]; then
        local time_output=$(date -v+"$minutes"M +"%l:%M %p")
        echo "${time_output# }" # 12-hour format
    else
        date -v+"$minutes"M +"%H:%M" # 24-hour format
    fi
}

# Extract and validate hour and minute from TIME:HH:MM format
parse_time_format() {
    local time_str=${1#TIME:}
    local hour=${time_str%%:*}
    local minute=${time_str#*:}

    if [[ ! "$time_str" =~ ^[0-9]+:[0-9]+$ || $hour -gt 23 || $minute -gt 59 ]]; then
        echo "Error: Invalid time format: $time_str" >&2
        exit 1
    fi
    echo "$hour $minute"
}

# Calculate minutes from now until target time (handles next-day wrap)
calculate_minutes_until_target() {
    local target_minutes=$(( $1 * 60 + $2 ))
    local current_minutes=$(( $(date +"%-H") * 60 + $(date +"%-M") ))
    local duration=$(( target_minutes - current_minutes ))

    [[ $duration -le 0 ]] && duration=$(( duration + 1440 ))
    echo "$duration"
}

# Format time for display based on user preference
format_display_time() {
    local hour=$1 minute=$2
    if [[ "$TIME_FORMAT" == "0" ]]; then
        local display_hour=$(( hour == 0 ? 12 : hour > 12 ? hour - 12 : hour ))
        local ampm=$([[ $hour -ge 12 ]] && echo "PM" || echo "AM")
        printf "%d:%02d %s" $display_hour $minute $ampm
    else
        printf "%02d:%02d" $hour $minute
    fi
}

# --- Amphetamine Interaction ---

# Generate and echo notification message for Alfred
output_message() {
    local time_text="$1"
    local approximate="$2"
    local allow_display_sleep="$3"

    [[ "$approximate" == "true" ]] && time_text="around $time_text"
    local suffix=$([[ "$allow_display_sleep" == "true" ]] && echo " (Display can sleep)" || echo "")

    if [[ "$START_NOTIFICATION" == "1" ]]; then
        echo "Keeping awake until ${time_text}${suffix}"
    fi
}

# Serialize workflow actions with the observer's final ownership check and end.
lock_session() {
    zmodload zsh/system && mkdir -p "${APP_SESSION:h}" &&
        : >> "$APP_SESSION.lock" && zsystem flock -f session_lock "$APP_SESSION.lock" || exit 1
}

cancel_app_session() {
    lock_session
    rm -f "$APP_SESSION" || exit 1
}

# Start a timed Amphetamine session
start_timed_session() {
    local total_minutes=$1
    local allow_display_sleep=$2

    if [[ ! "$total_minutes" =~ ^[0-9]+$ || "$total_minutes" -le 0 ]]; then
        echo "Error: Invalid duration: $total_minutes minutes" >&2
        exit 1
    fi

    cancel_app_session
    osascript -e "tell application \"Amphetamine\" to start new session with options {duration:$total_minutes, interval:minutes, displaySleepAllowed:$allow_display_sleep}"
}

# --- Main Processing Logic ---

# Handle TIME:HH:MM input format
handle_target_time() {
    local parsed hour minute
    parsed=$(parse_time_format "$1") || return 1
    read -r hour minute <<< "$parsed"
    local duration=$(calculate_minutes_until_target "$hour" "$minute")

    start_timed_session "$duration" "$DISPLAY_SLEEP_ALLOW"
    output_message "$(format_display_time "$hour" "$minute")" "false" "$DISPLAY_SLEEP_ALLOW"
}

# Handle numeric minute duration input
handle_duration() {
    start_timed_session "$1" "$DISPLAY_SLEEP_ALLOW"
    output_message "$(calculate_end_time "$1")" "true" "$DISPLAY_SLEEP_ALLOW"
}

# Handle indefinite session
handle_indefinite() {
    cancel_app_session
    osascript -e "tell application \"Amphetamine\" to start new session with options {displaySleepAllowed:$DISPLAY_SLEEP_ALLOW}"
    if [[ "$START_NOTIFICATION" == "1" ]]; then
        local suffix=$([[ "$DISPLAY_SLEEP_ALLOW" == "true" ]] && echo " (Display can sleep)" || echo "")
        echo "Keeping awake indefinitely${suffix}"
    fi
}

process_running() {
    local pid uid state started
    read -r pid uid state started <<< "$(LC_ALL=C /bin/ps -p "$1" -o pid=,uid=,state=,lstart=)"
    [[ "$pid" == "$1" && "$uid" == "$UID" && "$state" != Z* && "$started" == "$2" ]]
}

owns_session() {
    [[ -f "$APP_SESSION" && "$(<"$APP_SESSION")" == "$1" ]]
}

# Only 0 denotes an indefinite session; negative values include Triggers.
still_indefinite() {
    local remaining
    remaining=$(osascript -e 'if application "Amphetamine" is not running then return -3
        with timeout of 3 seconds
            tell application "Amphetamine" to return session time remaining
        end timeout') || return 1
    [[ "$remaining" == 0 ]]
}

watch_process() {
    local ticks=0 exited=false
    while owns_session "$3"; do
        if ! process_running "$1" "$2"; then
            exited=true
            break
        fi
        sleep 1
        # Amphetamine exposes no session ID. Drop ownership on a status change.
        (( ++ticks % 5 )) || still_indefinite || break
    done
    lock_session
    owns_session "$3" || return
    rm -f "$APP_SESSION"
    if [[ "$exited" == true ]] && still_indefinite; then
        osascript -e 'if application "Amphetamine" is running then
            with timeout of 3 seconds
                tell application "Amphetamine"
                    if (session time remaining) is 0 then end session
                end tell
            end timeout
        end if'
    fi
}

handle_app() {
    local pid=${1%%:*} started=${1#*:}
    lock_session
    if [[ ! "$pid" =~ ^[1-9][0-9]*$ ]] || ! process_running "$pid" "$started"; then
        echo "Error: Selected process is no longer running" >&2
        return 1
    fi

    local owner="$pid"$'\n'"$(/usr/bin/uuidgen)"
    print -r -- "$owner" > "$APP_SESSION" || return 1
    if ! osascript -e "tell application \"Amphetamine\" to start new session with options {duration:0, interval:0, displaySleepAllowed:$DISPLAY_SLEEP_ALLOW}"; then
        rm -f "$APP_SESSION"
        return 1
    fi
    zsystem flock -u $session_lock
    watch_process "$pid" "$started" "$owner" </dev/null >/dev/null 2>&1 &!
    output_message "process $pid exits" "false" "$DISPLAY_SLEEP_ALLOW"
}

# Handle deactivation
handle_deactivation() {
    cancel_app_session
    if osascript -e 'tell application "Amphetamine" to return session is active' >/dev/null 2>&1; then
        osascript -e 'tell application "Amphetamine" to end session'
        if [[ "$END_NOTIFICATION" == "1" ]]; then
            echo "Amphetamine deactivated"
        fi
    fi
}

main() {
    local INPUT="$1"

    [[ -z "$INPUT" || "$INPUT" == "0" ]] && exit 0 # Exit silently for invalid/empty input

    case "$INPUT" in
        APP:*)
            handle_app "${INPUT#APP:}"
            ;;
        indefinite)
            handle_indefinite
            ;;
        deactivate)
            handle_deactivation
            ;;
        TIME:*)
            handle_target_time "$INPUT"
            ;;
        [1-9]*)
            [[ "$INPUT" =~ ^[0-9]+$ ]] && handle_duration "$INPUT" || {
                echo "Error: Invalid input format: $INPUT" >&2
                exit 1
            }
            ;;
        *)
            echo "Error: Invalid input format: $INPUT" >&2
            exit 1
            ;;
    esac
}

main "$@"

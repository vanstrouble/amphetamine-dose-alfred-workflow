#!/bin/zsh --no-rcs
set -eu

cd "${0:A:h:h}"
export alfred_workflow_cache=$(mktemp -d)
cache=$alfred_workflow_cache
trap 'rm -rf "$cache"' EXIT
# Never fall back to the real /usr/bin/osascript, even on early test failure.
export PATH="$cache:/bin"
export start_notification=1 end_notification=0 display_sleep_allow=true
unset FAKE_REMAINING
/usr/bin/mkfifo "$cache/events"
exec {events}<>"$cache/events"

# Only the Amphetamine boundary is simulated; the action watches real processes.
cat > "$cache/osascript" <<'ZSH'
#!/bin/zsh --no-rcs
cd "$alfred_workflow_cache" || exit 1
case "$*" in
    *'start new session'*) print -r -- "$*" > events ;;
    *'end session'*) print end > events ;;
    *'session is active'*) print true ;;
    *'session time remaining'*)
        if [[ -n $FAKE_REMAINING ]]; then
            print "replaced $FAKE_REMAINING" > events
            [[ $FAKE_REMAINING != error ]] || exit 1
        fi
        print "${FAKE_REMAINING:-0}" ;;
    *) exit 1 ;;
esac
ZSH
chmod +x "$cache/osascript"

action() { /bin/zsh -f src/action_process.zsh "$@"; }
selection() {
    local started
    read -r started <<< "$(LC_ALL=C /bin/ps -p "$1" -o lstart=)"
    print -r -- "APP:$1:$started"
}
expect_event() {
    local event
    read -r -t 4 -u $events event && [[ $event == ${~1} ]] || {
        print -u2 "Expected $1, got ${event:-no event}"
        exit 1
    }
}

sleep 8 &
pid=$!
selected=$(selection $pid)
message=$(action "$selected")
[[ $message == *"$pid"*'Display can sleep'* ]]
expect_event '*duration:0*interval:0*displaySleepAllowed:true*'
if action TIME:11 2>/dev/null; then
    print -u2 'An invalid time replaced the active session'
    exit 1
fi
kill $pid
wait $pid || :
expect_event end
print 'ok: starts immediately and ends when the selected process exits'

for invalid in "$selected" "APP:$$:not a timestamp" 'APP:-1:invalid' 'APP:0:' 'TIME:99:90'; do
    if action "$invalid" 2>/dev/null; then
        print -u2 "Accepted invalid selection: $invalid"
        exit 1
    fi
done
print 'ok: rejects dead, reused and malformed process selections'

export start_notification=0 display_sleep_allow=false
sleep 8 &
old=$!
action "$(selection $old)"
expect_event '*duration:0*'
sleep 8 &
new=$!
action "$(selection $new)"
expect_event '*duration:0*'
kill $old
wait $old || :
if read -r -t 1.5 -u $events event; then
    print -u2 "First process interfered with its successor: $event"
    exit 1
fi
kill $new
wait $new || :
expect_event end
print 'ok: only the most recently selected process can end the session'

for replacement in indefinite 15 TIME:11:15 deactivate; do
    sleep 8 &
    pid=$!
    [[ -z $(action "$(selection $pid)") ]]
    expect_event '*duration:0*displaySleepAllowed:false*'
    action "$replacement"
    if [[ "$replacement" == deactivate ]]; then
        expect_event end
    else
        expect_event '*start new session*'
    fi
    kill $pid
    wait $pid || :
done

# An external change must also win, even though Alfred didn't start it.
for remaining in -3 -2 -1 60 error; do
    sleep 8 &
    pid=$!
    FAKE_REMAINING=$remaining action "$(selection $pid)"
    expect_event '*duration:0*'
    kill $pid
    wait $pid || :
    expect_event "replaced $remaining"
done
print 'ok: inactive, conditional, trigger, timed and unknown sessions are left alone'
if read -r -t 0.25 -u $events event; then
    print -u2 "Stale observer interfered with replacement: $event"
    exit 1
fi
print 'ok: later workflow actions cancel process ownership'

#!/bin/zsh --no-rcs
set -eu
cd "${0:A:h:h}"
export alfred_time_format=0 display_sleep_allow=false
cache=$(mktemp -d)
trap '[[ -z ${target:-} ]] || kill $target 2>/dev/null || :; rm -rf "$cache"' EXIT
ln -s /bin/sleep "$cache/Dose Picker $$"
"$cache/Dose Picker $$" 30 &
target=$!

filter() { /usr/bin/osascript -l JavaScript src/ams_filter.js "$1"; }
start=$(LC_ALL=C /bin/ps -p "$target" -o lstart= | sed 's/^ *//;s/ *$//')
results=$(filter "app Se pIcKer $$")
/usr/bin/osascript -l JavaScript - "$target" "$start" "$results" <<'JS'
function run([pid, start, results]) {
    const {items} = JSON.parse(results);
    const [item] = items;
    if (items.length !== 1 || !item.valid || !item.title.includes('Dose Picker') || !item.subtitle.includes(pid))
        throw Error('Expected one matching background process with its PID');
    if (item.arg !== `APP:${pid}:${start}` || item.mods.cmd.arg !== item.arg || item.mods.cmd.variables.display_sleep_allow !== 'true')
        throw Error('Both actions must target the selected process and preserve display sleep');
}
JS
apps=$(filter 'app ')
/usr/bin/osascript -l JavaScript - "$target" "$apps" <<'JS'
function run([pid, apps]) {
    const {items} = JSON.parse(apps);
    if (items.some(item => item.arg.startsWith(`APP:${pid}:`)))
        throw Error('Bare app should not list a background process');
    if (!items.some(item => item.valid && item.arg.startsWith('APP:')))
        throw Error('Expected running apps in a logged-in desktop session');
    if (new Set(items.map(item => item.arg)).size !== items.length)
        throw Error('The same running app appeared more than once');
}
JS
unset alfred_time_format display_sleep_allow alfred_workflow_cache
empty=$(filter "app no-such-dose-picker-$$")
timed=$(filter '1 30')
indefinite=$(filter i)
/usr/bin/osascript -l JavaScript - "$empty" "$timed" "$indefinite" <<'JS'
function run([empty, timed, indefinite]) {
    const [item] = JSON.parse(empty).items;
    if (!item || item.valid !== false || item.mods)
        throw Error('An unmatched query must give a non-actionable result');
    if (JSON.parse(timed).items[0].arg !== '90' || JSON.parse(indefinite).items[0].mods.cmd.arg !== 'indefinite')
        throw Error('Existing duration and indefinite actions must still work');
}
JS

# Isolate the external Amphetamine read; never change a live session.
indefinite_status() {
    {
        print 'function run(argv) { return (function(Application) {'
        sed '1d' src/ams_filter.js
        print 'return run(argv); })(() => ({ running: () => true, sessionTimeRemaining: () => 0, displaySleepAllowed: () => true })); }'
    } | /usr/bin/osascript -l JavaScript - s
}
ordinary=$(indefinite_status)
export alfred_workflow_cache=$cache
print -l "$target" 'private data' > "$cache/app-session"
owned=$(indefinite_status)
/usr/bin/osascript -l JavaScript - "$target" "$ordinary" "$owned" <<'JS'
function run([pid, ordinary, owned]) {
    const [item] = JSON.parse(owned).items;
    if (!JSON.parse(ordinary).items[0].title.includes('indefinitely'))
        throw Error('An ordinary indefinite session should not show an app condition');
    if (!item.title.includes(pid) || item.title.includes('indefinitely') || !item.subtitle.includes('Display can sleep'))
        throw Error('An owned session should show the target PID and display state');
}
JS
print 'Picker checks passed'

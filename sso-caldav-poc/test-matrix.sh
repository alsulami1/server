#!/usr/bin/env bash
# Runs the CalDAV-over-Bearer test matrix against a configured instance.
# Prereqs: Nextcloud on :8080, mock issuer on :9000, user_oidc provider
#   'keycloak' registered with clientId=nextcloud-client, checkBearer=1,
#   uniqueUid=0, mappingUid=sub, and a Nextcloud user 'alice'.
set -u
BASE=${BASE:-http://127.0.0.1:8080}
MINT="php $(dirname "$0")/mock-oidc/mint.php"
CAL="$BASE/remote.php/dav/calendars/alice"

pass(){ printf '  \033[32mPASS\033[0m %s\n' "$1"; }
fail(){ printf '  \033[31mFAIL\033[0m %s\n' "$1"; }
code(){ # code <expected> <args...>
  local exp=$1; shift
  local got; got=$(curl -s -o /dev/null -w '%{http_code}' "$@")
  [ "$got" = "$exp" ] && pass "HTTP $got  $*" || fail "HTTP $got (want $exp)  $*"
}

GOOD=$($MINT alice nextcloud-client 3600)
WRONG=$($MINT alice roundcube-client 3600)
EXPIRED=$($MINT alice nextcloud-client -120)

echo "1) baseline Basic auth";            code 207 -u alice:'Alice12345!' -X PROPFIND -H 'Depth: 1' "$CAL/"
echo "2) random bearer rejected";         code 401 -H "Authorization: Bearer nope" -X PROPFIND -H 'Depth: 0' "$CAL/"
echo "3) OCS who-am-i via JWT";           code 200 -H "Authorization: Bearer $GOOD" -H 'OCS-APIRequest: true' "$BASE/ocs/v2.php/cloud/user?format=json"
echo "4) CalDAV PROPFIND via JWT";        code 207 -H "Authorization: Bearer $GOOD" -X PROPFIND -H 'Depth: 1' "$CAL/"
echo "5) wrong audience rejected";        code 401 -H "Authorization: Bearer $WRONG" -X PROPFIND -H 'Depth: 0' "$CAL/"
echo "6) expired token rejected";         code 401 -H "Authorization: Bearer $EXPIRED" -X PROPFIND -H 'Depth: 0' "$CAL/"
EVUID="sso-$(date +%s)-$$"   # unique per run so a re-create never collides in the trashbin
printf 'BEGIN:VCALENDAR\r\nVERSION:2.0\r\nPRODID:-//poc//EN\r\nBEGIN:VEVENT\r\nUID:%s\r\nDTSTAMP:20260614T060000Z\r\nDTSTART:20260620T090000Z\r\nDTEND:20260620T100000Z\r\nSUMMARY:Booked via Keycloak bearer token\r\nEND:VEVENT\r\nEND:VCALENDAR\r\n' "$EVUID" >/tmp/poc-event.ics
echo "7) write event via JWT";            code 201 -H "Authorization: Bearer $GOOD" -X PUT -H 'Content-Type: text/calendar' --data-binary @/tmp/poc-event.ics "$CAL/personal/$EVUID.ics"
echo "8) read event via JWT";             code 200 -H "Authorization: Bearer $GOOD" "$CAL/personal/$EVUID.ics"

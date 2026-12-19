# A value quoted for a curl config file (`curl -K`). Inside double quotes
# curl reads \\ \" \n \r \t \v as escapes, so a password holding a quote, a
# backslash or a line break stays one value instead of ending the line early
# or starting another option. Sourced by package-signed.sh; tests/curlcfg.js
# checks it against a real curl.
#
# One character at a time: ${s//pat/rep} treats backslashes differently in
# bash 3.2 (macOS) and 5.2 (quote removal in the replacement), so it isn't
# used here.
curl_cfg_quote() {
  local s="$1" out="" c i
  for ((i = 0; i < ${#s}; i++)); do
    c="${s:i:1}"
    case "$c" in
      '\') out="$out\\\\" ;;
      '"') out="$out\\\"" ;;
      $'\n') out="$out\\n" ;;
      $'\r') out="$out\\r" ;;
      $'\t') out="$out\\t" ;;
      $'\v') out="$out\\v" ;;
      *) out="$out$c" ;;
    esac
  done
  printf '"%s"' "$out"
}
